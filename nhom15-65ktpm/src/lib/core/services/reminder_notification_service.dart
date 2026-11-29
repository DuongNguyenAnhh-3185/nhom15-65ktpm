import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Android notification bridge. Other platforms keep using the in-app reminder.
class ReminderNotificationService {
  static const MethodChannel _channel = MethodChannel('soroban/reminders');

  static Future<bool> requestPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> schedule({required int hour, required int minute}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('schedule', {
        'hour': hour,
        'minute': minute,
      });
    } on MissingPluginException {
      // Android notifications are unavailable on this platform.
    }
  }

  static Future<void> cancel() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // Android notifications are unavailable on this platform.
    }
  }
}
