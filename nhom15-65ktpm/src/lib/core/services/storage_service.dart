import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/entities/attempt_log.dart';
import '../../shared/entities/child_profile.dart';

class StorageService {
  StorageService({SupabaseClient? supabaseClient})
      : _explicitClient = supabaseClient;

  static const String _keyProfile = 'soroban_child_profile';
  static const String _keyLogs = 'soroban_attempt_logs';
  static const String _legacyOwnerKey = 'soroban_legacy_data_owner_uid';

  final SupabaseClient? _explicitClient;
  String? _lastCloudSyncError;

  String? get lastCloudSyncError => _lastCloudSyncError;

  SupabaseClient? get _client {
    if (_explicitClient != null) return _explicitClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  String? get _currentUid => _client?.auth.currentUser?.id;

  String _scopedKey(String key, String uid) => '${key}_$uid';

  Future<String> _resolveLocalKey(
    SharedPreferences prefs,
    String key,
    String? uid,
  ) async {
    if (uid == null) return key;

    final scopedKey = _scopedKey(key, uid);
    if (prefs.containsKey(scopedKey)) return scopedKey;

    final legacyOwner = prefs.getString(_legacyOwnerKey);
    final hasLegacyData =
        prefs.containsKey(_keyProfile) || prefs.containsKey(_keyLogs);
    if (legacyOwner == uid || (legacyOwner == null && hasLegacyData)) {
      if (legacyOwner == null) {
        await prefs.setString(_legacyOwnerKey, uid);
      }
      return key;
    }

    return scopedKey;
  }

  Future<ChildProfile> getChildProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final client = _client;
    final uid = _currentUid;
    final localKey = await _resolveLocalKey(prefs, _keyProfile, uid);

    if (client != null && uid != null) {
      try {
        final row = await client
            .from('child_profiles')
            .select()
            .eq('user_id', uid)
            .maybeSingle();

        if (row != null) {
          final profile = _profileFromRow(row, uid);
          await prefs.setString(
            _scopedKey(_keyProfile, uid),
            jsonEncode(profile.toMap()),
          );
          _lastCloudSyncError = null;
          return profile;
        }
      } catch (error) {
        _recordCloudError(error);
        return _readLocalProfile(prefs, localKey, uid);
      }
    }

    final profile = _readLocalProfile(prefs, localKey, uid);
    if (client != null && uid != null) {
      final metadataName =
          client.auth.currentUser?.userMetadata?['full_name'] as String?;
      final initialName = (profile.name == 'Bé Yêu' &&
              metadataName != null &&
              metadataName.trim().isNotEmpty)
          ? metadataName.trim()
          : profile.name;
      final scopedProfile = profile.copyWith(id: uid, name: initialName);

      await prefs.setString(
        _scopedKey(_keyProfile, uid),
        jsonEncode(scopedProfile.toMap()),
      );
      try {
        await client
            .from('child_profiles')
            .upsert(_profileToRow(uid, scopedProfile), onConflict: 'user_id');
        _lastCloudSyncError = null;
      } catch (error) {
        _recordCloudError(error);
      }
      return scopedProfile;
    }
    return profile;
  }

  ChildProfile _readLocalProfile(
    SharedPreferences prefs,
    String key,
    String? uid,
  ) {
    final jsonString = prefs.getString(key);
    if (jsonString != null) {
      try {
        final decoded = jsonDecode(jsonString);
        if (decoded is Map<String, dynamic>) {
          final profile = ChildProfile.fromMap(decoded);
          return uid == null ? profile : profile.copyWith(id: uid);
        }
      } on FormatException {
        // Ignore malformed persisted JSON and fall back to default profile.
      }
    }

    return ChildProfile(
      id: uid ?? 'child_default',
      name: 'Bé Yêu',
      age: 5,
      streakCount: 0,
      longestStreak: 0,
      lastActiveDate: '',
      unlockedBadgeIds: const [],
      currentLevel: 1,
    );
  }

  Future<void> saveChildProfile(ChildProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    final client = _client;
    final uid = _currentUid;
    final localKey = await _resolveLocalKey(prefs, _keyProfile, uid);
    final scopedProfile = uid == null ? profile : profile.copyWith(id: uid);

    await prefs.setString(localKey, jsonEncode(scopedProfile.toMap()));
    if (client == null || uid == null) return;

    await prefs.setString(
      _scopedKey(_keyProfile, uid),
      jsonEncode(scopedProfile.toMap()),
    );
    try {
      await client
          .from('child_profiles')
          .upsert(_profileToRow(uid, scopedProfile), onConflict: 'user_id');
      _lastCloudSyncError = null;
    } catch (error) {
      _recordCloudError(error);
    }
  }

  Future<void> saveAttemptLog(AttemptLog log) async {
    final prefs = await SharedPreferences.getInstance();
    final client = _client;
    final uid = _currentUid;
    final localKey = await _resolveLocalKey(prefs, _keyLogs, uid);
    final logs = await getRecentLogs();
    logs.removeWhere((existing) => _attemptKey(existing) == _attemptKey(log));
    logs.insert(0, log);
    if (logs.length > 50) logs.removeRange(50, logs.length);
    await prefs.setString(
      localKey,
      jsonEncode(logs.map((entry) => entry.toMap()).toList()),
    );

    if (client == null || uid == null) return;

    await prefs.setString(
      _scopedKey(_keyLogs, uid),
      jsonEncode(logs.map((entry) => entry.toMap()).toList()),
    );
    try {
      await _writeAttemptLogs(client, uid, [log]);
      _lastCloudSyncError = null;
    } catch (error) {
      _recordCloudError(error);
    }
  }

  Future<List<AttemptLog>> getRecentLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final client = _client;
    final uid = _currentUid;
    final localKey = await _resolveLocalKey(prefs, _keyLogs, uid);
    final localLogs = _readLocalLogs(prefs, localKey);
    if (client == null || uid == null) return localLogs;

    try {
      final rows = await client
          .from('attempt_logs')
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: false)
          .limit(50);

      final remoteLogs = rows.map(_attemptFromRow).toList();
      final remoteKeys = remoteLogs.map(_attemptKey).toSet();
      final pendingLogs = localLogs
          .where((log) => !remoteKeys.contains(_attemptKey(log)))
          .toList();
      if (pendingLogs.isNotEmpty) {
        await _writeAttemptLogs(client, uid, pendingLogs);
      }

      final logs = _mergeLogs(remoteLogs, localLogs);
      await prefs.setString(
        _scopedKey(_keyLogs, uid),
        jsonEncode(logs.map((entry) => entry.toMap()).toList()),
      );
      _lastCloudSyncError = null;
      return logs;
    } catch (error) {
      _recordCloudError(error);
      return localLogs;
    }
  }

  List<AttemptLog> _readLocalLogs(SharedPreferences prefs, String key) {
    final jsonString = prefs.getString(key);
    if (jsonString == null) return [];
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((entry) => AttemptLog.fromMap(
                  Map<String, dynamic>.from(entry),
                ))
            .toList();
      }
    } catch (_) {
      // Ignore a damaged local cache and continue with an empty history.
    }
    return [];
  }

  List<AttemptLog> _mergeLogs(
    List<AttemptLog> remoteLogs,
    List<AttemptLog> localLogs,
  ) {
    final byKey = <String, AttemptLog>{};
    for (final log in [...remoteLogs, ...localLogs]) {
      byKey.putIfAbsent(_attemptKey(log), () => log);
    }
    final merged = byKey.values.toList()
      ..sort((first, second) {
        final firstDate = DateTime.tryParse(first.timestamp);
        final secondDate = DateTime.tryParse(second.timestamp);
        if (firstDate == null || secondDate == null) return 0;
        return secondDate.compareTo(firstDate);
      });
    if (merged.length > 50) merged.removeRange(50, merged.length);
    return merged;
  }

  String _attemptKey(AttemptLog log) =>
      '${log.questionId}|${log.timestamp}|${log.userAnswer}|${log.answeredVia}';

  Map<String, dynamic> _profileToRow(String uid, ChildProfile profile) {
    return {
      'user_id': uid,
      'name': profile.name,
      'age': profile.age,
      'streak_count': profile.streakCount,
      'longest_streak': profile.longestStreak,
      'total_points': profile.totalPoints,
      'last_active_date': profile.lastActiveDate,
      'last_completed_date': profile.lastCompletedDate,
      'unlocked_badge_ids': profile.unlockedBadgeIds,
      'current_level': profile.currentLevel,
      'flash_anzan_level': profile.flashAnzanLevel,
      'flash_anzan_xp': profile.flashAnzanXp,
      'flash_speed_ms': profile.flashSpeedMs,
      'finger_guide_enabled': profile.fingerGuideEnabled,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  ChildProfile _profileFromRow(Map<String, dynamic> row, String uid) {
    return ChildProfile.fromMap({
      'id': uid,
      'name': row['name'],
      'age': row['age'],
      'streakCount': row['streak_count'],
      'longestStreak': row['longest_streak'],
      'totalPoints': row['total_points'],
      'lastActiveDate': row['last_active_date'],
      'lastCompletedDate': row['last_completed_date'],
      'unlockedBadgeIds': row['unlocked_badge_ids'],
      'currentLevel': row['current_level'],
      'flashAnzanLevel': row['flash_anzan_level'],
      'flashAnzanXp': row['flash_anzan_xp'],
      'flashSpeedMs': row['flash_speed_ms'],
      'fingerGuideEnabled': row['finger_guide_enabled'],
    });
  }

  Map<String, dynamic> _attemptToRow(String uid, AttemptLog log) {
    final parsedDate = DateTime.tryParse(log.timestamp);
    return {
      'user_id': uid,
      'attempt_key': _attemptKey(log),
      'question_id': log.questionId,
      'user_answer': log.userAnswer,
      'is_correct': log.isCorrect,
      'response_time_ms': log.responseTimeMs,
      'answered_via': log.answeredVia,
      'timestamp': log.timestamp,
      'difficulty_level': log.difficultyLevel,
      'flash_anzan_speed_ms': log.flashAnzanSpeedMs,
      'question_text': log.questionText,
      'created_at': (parsedDate ?? DateTime.now()).toUtc().toIso8601String(),
    };
  }

  AttemptLog _attemptFromRow(Map<String, dynamic> row) {
    return AttemptLog.fromMap({
      'questionId': row['question_id'],
      'userAnswer': row['user_answer'],
      'isCorrect': row['is_correct'],
      'responseTimeMs': row['response_time_ms'],
      'answeredVia': row['answered_via'],
      'timestamp': row['timestamp'],
      'difficultyLevel': row['difficulty_level'],
      'flashAnzanSpeedMs': row['flash_anzan_speed_ms'],
      'questionText': row['question_text'],
    });
  }

  Future<void> _writeAttemptLogs(
    SupabaseClient client,
    String uid,
    Iterable<AttemptLog> logs,
  ) async {
    final rows = logs.map((log) => _attemptToRow(uid, log)).toList();
    if (rows.isEmpty) return;
    await client
        .from('attempt_logs')
        .upsert(rows, onConflict: 'user_id,attempt_key');
  }

  void _recordCloudError(Object error) {
    if (error is PostgrestException) {
      _lastCloudSyncError = '${error.code ?? 'postgrest'}: ${error.message}';
    } else if (error is AuthException) {
      _lastCloudSyncError = 'auth: ${error.message}';
    } else {
      _lastCloudSyncError = error.toString();
    }
  }
}
