import 'dart:async';
import 'package:flutter/services.dart';

/// Copies a credential and wipes it from the clipboard a minute later.
class SecureClipboard {
  static const clearAfter = Duration(seconds: 60);
  static Timer? _timer;

  static Future<void> copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    _timer?.cancel();
    _timer = Timer(clearAfter, () async {
      // Android hides the clipboard from background apps, so an unreadable
      // clipboard is cleared too rather than risk leaving a password in it.
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current == null || current.text == value) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    });
  }
}
