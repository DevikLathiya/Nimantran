import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../theme/app_theme.dart';

class AppToast {
  static void show(
    String message, {
    bool isError = false,
    bool isSuccess = false,
  }) {
    try {
      Fluttertoast.cancel();
      Fluttertoast.showToast(
        msg: message,
        toastLength: isError ? Toast.LENGTH_LONG : Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: isError
            ? const Color(0xFFC62828)
            : isSuccess
                ? AppTheme.successGreen
                : AppTheme.textPrimary,
        textColor: Colors.white,
        fontSize: 14,
      );
    } catch (_) {
      // Ignore if native toast plugin isn't linked yet during hot reload.
    }
  }
}
