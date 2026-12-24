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

  /// Extracts the Google Drive file ID from common share links (`/d/<ID>` or `?id=<ID>`).
  static String? extractGoogleDriveFileId(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    final dMatch = RegExp(r'/d/([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    if (dMatch != null) return dMatch.group(1);
    final idMatch = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    if (idMatch != null) return idMatch.group(1);
    return null;
  }

  /// Returns a Google Drive thumbnail preview URL (works for both images & PDF page 1)
  /// when sharing is set to "Anyone with the link → Viewer".
  static String? toGoogleDriveThumbnailUrl(String rawUrl, {int width = 800}) {
    final id = extractGoogleDriveFileId(rawUrl);
    if (id == null) return null;
    return 'https://drive.google.com/thumbnail?id=$id&sz=w$width';
  }

  /// Extracts a direct download URL from a shared Google Drive link.
  static String? toGoogleDriveDirectUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    // Already a direct uc?export=download URL
    if (trimmed.contains('drive.google.com/uc')) {
      return trimmed;
    }

    // Google Drive direct download URL: include confirm=t to bypass virus-scan HTML page.
    final id = extractGoogleDriveFileId(trimmed);
    if (id != null) {
      return 'https://drive.usercontent.google.com/download?id=$id&export=download&confirm=t';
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
    final target = await _slotTargetFile(
      eventId,
      current.fileKey,
      files.single.name,
      ext,
    );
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
    final target = await _slotTargetFile(
      eventId,
      current.fileKey,
      files.single.name,
      ext,
    );
    await picked.copy(target.path);

    return current.copyWith(
      cloudinaryUrl: secureUrl,
      localPath: target.path,
      fileName: files.single.name,
      version: current.version + 1,
    );
  }

  /// Detects file extension from magic bytes (returns `.pdf`, `.png`, `.jpg`, `.webp`, or null).
  static String? detectExtensionFromBytes(List<int> bytes) {
    if (bytes.length < 4) return null;
    // PDF: %PDF
    if (bytes[0] == 0x25 && bytes[1] == 0x50 && bytes[2] == 0x44 && bytes[3] == 0x46) {
      return '.pdf';
    }
    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
      return '.png';
    }
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return '.jpg';
    }
    // WebP: RIFF....WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return '.webp';
    }
    return null;
  }

  /// Checks whether bytes look like an HTML page (e.g., Google Drive error/warning page).
  static bool looksLikeHtml(List<int> bytes) {
    final sample = bytes.take(64).toList();
    final text = String.fromCharCodes(sample).trimLeft().toLowerCase();
    return text.startsWith('<!doctype html') ||
        text.startsWith('<html') ||
        text.startsWith('<!--');
  }

  /// Detects real extension of a local file using magic bytes.
  static String? detectLocalExtension(String path) {
    try {
      final f = File(path);
      if (!f.existsSync()) return null;
      final raf = f.openSync(mode: FileMode.read);
      final bytes = raf.readSync(64);
      raf.closeSync();
      if (looksLikeHtml(bytes)) return 'html';
      return detectExtensionFromBytes(bytes);
    } catch (_) {
      return null;
    }
  }

  /// Smart fallback resolution order:
  /// 1. Local cache on phone (unless [forceDownload] is true or cached file is invalid HTML)
  /// 2. Cloudinary URL (if set)
  /// 3. Google Drive direct link (if set)
  /// Returns the updated CardAsset with localPath populated, or throws with a clear message.
  static Future<CardAsset> ensureLocalFile({
    required String eventId,
    required CardAsset asset,
    bool forceDownload = false,
  }) async {
    if (!forceDownload && asset.localPath != null && asset.localPath!.isNotEmpty) {
      final f = File(asset.localPath!);
      if (await f.exists() && detectLocalExtension(asset.localPath!) != 'html') {
        return asset;
      }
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
          final contentType = (res.headers['content-type'] ?? '').toLowerCase();
          final bytes = res.bodyBytes;
          // Reject HTML pages from Google Drive (not public / virus scan warning).
          if (contentType.contains('text/html') || looksLikeHtml(bytes)) {
            errors.add(
              '${candidate.label} returned a webpage instead of the file. '
              'Make sure Drive sharing is set to "Anyone with the link → Viewer".',
            );
            continue;
          }

          final detected = detectExtensionFromBytes(bytes);
          final ext = detected ?? _guessExtension(contentType, asset.fileName);

          // Update fileName extension if it didn't match the real file bytes.
          final newFileName = (asset.fileName != null &&
                  p.extension(asset.fileName!).toLowerCase() == ext)
              ? asset.fileName!
              : '${asset.fileKey}$ext';

          final target = await _slotTargetFile(
            eventId,
            asset.fileKey,
            newFileName,
            ext,
          );
          await target.writeAsBytes(bytes);

          return asset.copyWith(
            localPath: target.path,
            fileName: newFileName,
            version: asset.version + 1,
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
      'Tap "Offline" to select it directly from your phone.',
    );
  }

  static Future<File> _slotTargetFile(
    String eventId,
    String fileKey,
    String desiredName,
    String ext,
  ) async {
    final baseDir = await _eventCardsDir(eventId);
    final slotDir = Directory(p.join(baseDir.path, fileKey));
    if (await slotDir.exists()) {
      await for (final entity in slotDir.list()) {
        if (entity is File) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    } else {
      await slotDir.create(recursive: true);
    }

    final rawBase = p.basenameWithoutExtension(desiredName).trim();
    final safeBase =
        rawBase.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_').trim();
    final finalBase = safeBase.isEmpty ? fileKey : safeBase;
    return File(p.join(slotDir.path, '$finalBase$ext'));
  }

  static String _guessExtension(String contentType, String? fileName) {
    if (contentType.contains('pdf')) return '.pdf';
    if (contentType.contains('png')) return '.png';
    if (contentType.contains('webp')) return '.webp';
    if (contentType.contains('jpeg') || contentType.contains('jpg')) return '.jpg';
    if (fileName != null && fileName.contains('.')) {
      return p.extension(fileName).toLowerCase();
    }
    return '.jpg';
  }
}
