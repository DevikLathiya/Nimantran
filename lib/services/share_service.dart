import 'dart:io';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';

class ShareService {
  static const _whatsAppChannel = MethodChannel('com.nimantran.app/whatsapp');
  static Future<void> callNumber(String mobile) async {
    final digits = Guest.normalizeMobile(mobile);
    final uri = Uri(scheme: 'tel', path: digits);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      throw Exception('Could not open dialer for $digits');
    }
  }

  static Future<void> openWhatsAppChat({
    required String mobile,
    required String message,
  }) async {
    final digits = Guest.normalizeMobile(mobile);
    final fullPhone = digits.length == 10 ? '91$digits' : digits;
    final encoded = Uri.encodeComponent(message);
    final uri = Uri.parse('https://wa.me/$fullPhone?text=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      throw Exception('Could not open WhatsApp for $digits');
    }
  }

  static Future<void> shareToWhatsApp({
    required String mobile,
    required List<String> filePaths,
    required String message,
  }) async {
    final digits = Guest.normalizeMobile(mobile);
    final fullPhone = digits.length == 10 ? '91$digits' : digits;

    if (Platform.isAndroid) {
      final opened = await _whatsAppChannel.invokeMethod<bool>(
        'shareToWhatsApp',
        {
          'filePaths': filePaths,
          'message': message,
          'mobile': fullPhone,
        },
      );
      if (opened == true) return;
      throw Exception('WhatsApp is not installed on this device.');
    }

    if (filePaths.isNotEmpty) {
      await shareFiles(filePaths: filePaths, message: message);
    } else {
      await openWhatsAppChat(mobile: mobile, message: message);
    }
  }

  static Future<void> shareFiles({
    required List<String> filePaths,
    required String message,
  }) async {
    final files = filePaths.map((path) => XFile(path)).toList();
    await SharePlus.instance.share(
      ShareParams(
        files: files,
        text: message,
      ),
    );
  }

  static Future<void> shareExcelFile(File file, String label) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: label,
      ),
    );
  }
}
