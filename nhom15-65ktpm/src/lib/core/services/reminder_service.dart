import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'reminder_notification_service.dart';
import '../../features/2_gamification_parent/domain/streak_calculator.dart';
import '../../shared/entities/child_profile.dart';

enum ReminderPrompt { learning, encouragement }

class ReminderSettings {
  final bool enabled;
  final int hour;
  final int minute;

  const ReminderSettings({
    this.enabled = false,
    this.hour = 19,
    this.minute = 0,
  });

  String get timeFormatted {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get statusText {
    if (!enabled) return 'Đã tắt nhắc nhở';
    return 'Đang hoạt động: $timeFormatted hằng ngày';
  }
}

class ReminderService {
  static const String _keyEnabled = 'daily_reminder_enabled';
  static const String _keyHour = 'daily_reminder_hour';
  static const String _keyMinute = 'daily_reminder_minute';
  static const String _legacyOwnerKey = 'soroban_legacy_data_owner_uid';

  static String _scopedKey(String key, String userId) => '${key}_$userId';

  static String? get _currentUserId {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      return null;
    }
  }

  /// Lấy cấu hình theo tài khoản. Tài khoản mới mặc định tắt, giờ là 19:00.
  static Future<ReminderSettings> getSettings() async {
    final prefs = await SharedPreferences.getInstance();

    final userId = _currentUserId;
    if (userId == null) return _readSettings(prefs);

    final enabledKey = _scopedKey(_keyEnabled, userId);
    final hourKey = _scopedKey(_keyHour, userId);
    final minuteKey = _scopedKey(_keyMinute, userId);
    final hasScopedSettings = prefs.containsKey(enabledKey) ||
        prefs.containsKey(hourKey) ||
        prefs.containsKey(minuteKey);
    if (hasScopedSettings) {
      return _readSettings(
        prefs,
        enabledKey: enabledKey,
        hourKey: hourKey,
        minuteKey: minuteKey,
      );
    }

    // Giữ cài đặt cũ cho đúng tài khoản đã sở hữu dữ liệu local trước đây.
    final hasLegacySettings = prefs.containsKey(_keyEnabled) ||
        prefs.containsKey(_keyHour) ||
        prefs.containsKey(_keyMinute);
    final legacyOwner = prefs.getString(_legacyOwnerKey);
    if ((legacyOwner == userId || legacyOwner == null) && hasLegacySettings) {
      final settings = _readSettings(prefs);
      await _writeSettings(
        prefs,
        settings,
        enabledKey: enabledKey,
        hourKey: hourKey,
        minuteKey: minuteKey,
      );
      return settings;
    }

    return const ReminderSettings(enabled: false, hour: 19, minute: 0);
  }

  static ReminderSettings _readSettings(
    SharedPreferences prefs, {
    String enabledKey = _keyEnabled,
    String hourKey = _keyHour,
    String minuteKey = _keyMinute,
  }) {
    final enabled = prefs.getBool(enabledKey) ?? false;
    final hour = prefs.getInt(hourKey) ?? 19;
    final minute = prefs.getInt(minuteKey) ?? 0;
    return ReminderSettings(enabled: enabled, hour: hour, minute: minute);
  }

  /// Lưu cấu hình lịch nhắc nhở
  static Future<bool> saveSettings({
    required bool enabled,
    int hour = 19,
    int minute = 0,
  }) async {
    if (enabled && !await ReminderNotificationService.requestPermission()) {
      return false;
    }
    final prefs = await SharedPreferences.getInstance();
    final userId = _currentUserId;
    await _writeSettings(
      prefs,
      ReminderSettings(enabled: enabled, hour: hour, minute: minute),
      enabledKey:
          userId == null ? _keyEnabled : _scopedKey(_keyEnabled, userId),
      hourKey: userId == null ? _keyHour : _scopedKey(_keyHour, userId),
      minuteKey:
          userId == null ? _keyMinute : _scopedKey(_keyMinute, userId),
    );
    if (enabled) {
      await ReminderNotificationService.schedule(hour: hour, minute: minute);
    } else {
      await ReminderNotificationService.cancel();
    }
    return true;
  }

  /// Ghi mặc định riêng cho tài khoản vừa đăng ký, không kế thừa tài khoản cũ.
  static Future<void> initializeForNewAccount(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await _writeSettings(
      prefs,
      const ReminderSettings(enabled: false, hour: 19, minute: 0),
      enabledKey: _scopedKey(_keyEnabled, userId),
      hourKey: _scopedKey(_keyHour, userId),
      minuteKey: _scopedKey(_keyMinute, userId),
    );
  }

  static Future<void> _writeSettings(
    SharedPreferences prefs,
    ReminderSettings settings, {
    required String enabledKey,
    required String hourKey,
    required String minuteKey,
  }) async {
    await prefs.setBool(enabledKey, settings.enabled);
    await prefs.setInt(hourKey, settings.hour);
    await prefs.setInt(minuteKey, settings.minute);
  }

  /// Hiển thị lời nhắc trong một giờ trước giờ học đến đúng giờ hẹn.
  /// Sau giờ hẹn, hiển thị lời động viên đến khi bắt đầu khung nhắc ngày kế tiếp.
  static ReminderPrompt? promptForHome({
    required ReminderSettings settings,
    required ChildProfile profile,
    DateTime? now,
  }) {
    if (!settings.enabled) return null;

    final currentTime = now ?? DateTime.now();
    if (StreakCalculator.isCompletedToday(
      profile.lastCompletedDate,
      currentTime,
    )) {
      return null;
    }

    final todaySchedule = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
      settings.hour,
      settings.minute,
    );
    final reminderStarts = todaySchedule.subtract(const Duration(hours: 1));
    if (!currentTime.isBefore(reminderStarts) &&
        !currentTime.isAfter(todaySchedule)) {
      return ReminderPrompt.learning;
    }

    final tomorrowSchedule = todaySchedule.add(const Duration(days: 1));
    final tomorrowReminderStarts =
        tomorrowSchedule.subtract(const Duration(hours: 1));
    if (currentTime.isAfter(todaySchedule) &&
        currentTime.isBefore(tomorrowReminderStarts)) {
      return ReminderPrompt.encouragement;
    }

    return null;
  }

  /// Kiểm tra có hiển thị banner nhắc nhở in-app không:
  /// Giữ lại điều kiện đến/sau giờ hẹn cho các nơi gọi cũ.
  static bool shouldShowInAppReminder({
    required ReminderSettings settings,
    required ChildProfile profile,
    DateTime? now,
  }) {
    if (!settings.enabled) return false;

    final currentTime = now ?? DateTime.now();

    // Chưa đến giờ nhắc
    if (currentTime.hour < settings.hour) return false;
    if (currentTime.hour == settings.hour && currentTime.minute < settings.minute) {
      return false;
    }

    // Đã học hôm nay rồi -> không cần nhắc nữa
    if (StreakCalculator.isCompletedToday(profile.lastCompletedDate, currentTime)) {
      return false;
    }

    return true;
  }
}
