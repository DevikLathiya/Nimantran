import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

class CardService {
  static const int maxCloudinaryBytes = 10 * 1024 * 1024; // 10 MB

  static Future<Directory> _eventCardsDir(String eventId) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'cards', eventId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Extracts a direct download URL from a shared Google Drive link.
  static String? toGoogleDriveDirectUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    // Already a direct uc?export=download URL
    if (trimmed.contains('drive.google.com/uc')) {
      return trimmed;
    }

    final fileIdMatch = RegExp(r'/d/([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    if (fileIdMatch != null) {
      return 'https://drive.google.com/uc?export=download&id=${fileIdMatch.group(1)}';
    }

    final idParamMatch = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    if (idParamMatch != null) {
      return 'https://drive.google.com/uc?export=download&id=${idParamMatch.group(1)}';
    }

    return trimmed;
  }

  /// Copies a picked file from the device into the app's private /cards/{eventId}/ folder.
  static Future<CardAsset> pickOfflineCard({
    required String eventId,
    required CardAsset current,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (files.isEmpty || files.single.path == null) {
      return current;
    }

    final picked = File(files.single.path!);
    final ext = p.extension(picked.path).toLowerCase();
    final dir = await _eventCardsDir(eventId);
    final target = File(p.join(dir.path, '${current.slot.fileKey}$ext'));
    await picked.copy(target.path);

    return current.copyWith(
      localPath: target.path,
      fileName: files.single.name,
      version: current.version + 1,
    );
  }

  /// Uploads a card file (<= 10 MB) to Cloudinary using an unsigned upload preset
  /// and also saves a local copy in /cards/{eventId}/.
  static Future<CardAsset> uploadToCloudinary({
    required String eventId,
    required CardAsset current,
    required String cloudName,
    required String uploadPreset,
  }) async {
    if (cloudName.trim().isEmpty || uploadPreset.trim().isEmpty) {
      throw Exception(
        'Please set your Cloudinary Cloud Name and Upload Preset in More > Cloud Settings first.',
      );
    }

    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (files.isEmpty || files.single.path == null) {
      return current;
    }

    final picked = File(files.single.path!);
    final bytes = await picked.length();
    if (bytes > maxCloudinaryBytes) {
      throw Exception(
        'File is ${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB (over 10 MB Cloudinary free limit). '
        'Use a Google Drive Link or Pick Offline instead.',
      );
    }

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/${cloudName.trim()}/auto/upload',
    );
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = uploadPreset.trim()
      ..fields['folder'] = 'nimantran/$eventId'
      ..files.add(await http.MultipartFile.fromPath('file', picked.path));

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Cloudinary upload failed (${response.statusCode}).');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final secureUrl = data['secure_url'] as String?;
    if (secureUrl == null || secureUrl.isEmpty) {
      throw Exception('Cloudinary response did not include a file URL.');
    }

    // Cache locally too
    final ext = p.extension(picked.path).toLowerCase();
    final dir = await _eventCardsDir(eventId);
    final target = File(p.join(dir.path, '${current.slot.fileKey}$ext'));
    await picked.copy(target.path);

    return current.copyWith(
      cloudinaryUrl: secureUrl,
      localPath: target.path,
      fileName: files.single.name,
      version: current.version + 1,
    );
  }

  /// Smart fallback resolution order:
  /// 1. Local cache on phone
  /// 2. Cloudinary URL (if set)
  /// 3. Google Drive direct link (if set)
  /// Returns the updated CardAsset with localPath populated, or throws with a clear message.
  static Future<CardAsset> ensureLocalFile({
    required String eventId,
    required CardAsset asset,
  }) async {
    if (asset.localPath != null && asset.localPath!.isNotEmpty) {
      final f = File(asset.localPath!);
      if (await f.exists()) return asset;
    }

    final candidates = <({String label, String url})>[];
    if (asset.cloudinaryUrl != null && asset.cloudinaryUrl!.trim().isNotEmpty) {
      candidates.add((label: 'Cloudinary', url: asset.cloudinaryUrl!.trim()));
    }
    if (asset.driveUrl != null && asset.driveUrl!.trim().isNotEmpty) {
      final direct = toGoogleDriveDirectUrl(asset.driveUrl!);
      if (direct != null) {
        candidates.add((label: 'Google Drive', url: direct));
      }
    }

    if (candidates.isEmpty) {
      throw Exception(
        '${asset.slot.label} is not set yet. Upload it, paste a Google Drive link, or pick offline.',
      );
    }

    final errors = <String>[];
    for (final candidate in candidates) {
      try {
        final res = await http
            .get(Uri.parse(candidate.url))
            .timeout(const Duration(seconds: 30));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final contentType = res.headers['content-type'] ?? '';
          // Google Drive returns HTML when permissions aren't public or virus scan blocks it.
          if (candidate.label == 'Google Drive' && contentType.contains('text/html')) {
            errors.add('Google Drive link is not public or needs confirmation.');
            continue;
          }

          final ext = _guessExtension(contentType, asset.fileName);
          final dir = await _eventCardsDir(eventId);
          final target = File(p.join(dir.path, '${asset.slot.fileKey}$ext'));
          await target.writeAsBytes(res.bodyBytes);

          return asset.copyWith(
            localPath: target.path,
            fileName: asset.fileName ?? '${asset.slot.fileKey}$ext',
          );
        } else {
          errors.add('${candidate.label} returned HTTP ${res.statusCode}');
        }
      } catch (e) {
        errors.add('${candidate.label} failed: $e');
      }
    }

    throw Exception(
      'Could not download ${asset.slot.label} (${errors.join(' | ')}). '
      'Tap "Pick Offline" to select it directly from your phone.',
    );
  }

  static String _guessExtension(String contentType, String? fileName) {
    if (fileName != null && fileName.contains('.')) {
      return p.extension(fileName).toLowerCase();
    }
    if (contentType.contains('pdf')) return '.pdf';
    if (contentType.contains('png')) return '.png';
    return '.jpg';
  }
}
