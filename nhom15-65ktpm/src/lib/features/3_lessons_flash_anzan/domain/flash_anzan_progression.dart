import 'package:equatable/equatable.dart';

/// Kết quả sau mỗi lượt trả lời trong chế độ Flash Anzan (10 cấp độ, chỉ tăng).
class FlashAnzanStepResult extends Equatable {
  final int previousLevel;
  final int newLevel;
  final int currentXp;
  final int requiredXp;
  final int flashSpeedMs;
  final int termCount;
  final bool didLevelUp;
  final bool isMaxLevel;
  final String feedbackMessage;

  const FlashAnzanStepResult({
    required this.previousLevel,
    required this.newLevel,
    required this.currentXp,
    required this.requiredXp,
    required this.flashSpeedMs,
    required this.termCount,
    required this.didLevelUp,
    required this.isMaxLevel,
    required this.feedbackMessage,
  });

  double get xpProgress {
    if (isMaxLevel) return 1.0;
    if (requiredXp <= 0) return 1.0;
    return (currentXp / requiredXp).clamp(0.0, 1.0);
  }

  @override
  List<Object?> get props => [
        previousLevel,
        newLevel,
        currentXp,
        requiredXp,
        flashSpeedMs,
        termCount,
        didLevelUp,
        isMaxLevel,
        feedbackMessage,
      ];
}

/// Quản lý luồng 10 cấp độ cho Flash Anzan:
/// - Chỉ tăng level, KHÔNG bao giờ hạ level khi bé trả lời sai.
/// - Thanh XP tính theo số câu trả lời ĐÚNG tích lũy ở level hiện tại.
/// - Càng lên level cao càng cần trả lời đúng nhiều câu hơn (`level + 2`).
class FlashAnzanProgression {
  static const int minLevel = 1;
  static const int maxLevel = 10;

  static const List<int> _speedByLevel = [
    2500, // Level 1
    2300, // Level 2
    2100, // Level 3
    1900, // Level 4
    1700, // Level 5
    1550, // Level 6
    1400, // Level 7
    1250, // Level 8
    1100, // Level 9
    1000, // Level 10
  ];

  int _level;
  int _xp;

  FlashAnzanProgression({
    int initialLevel = minLevel,
    int initialXp = 0,
  })  : _level = initialLevel.clamp(minLevel, maxLevel),
        _xp = initialXp < 0 ? 0 : initialXp {
    if (_level >= maxLevel) {
      _xp = requiredXpForLevel(maxLevel);
    } else {
      final cap = requiredXpForLevel(_level);
      if (_xp >= cap) _xp = cap - 1;
    }
  }

  int get currentLevel => _level;
  int get currentXp => _xp;
  int get requiredXp => requiredXpForLevel(_level);
  bool get isMaxLevel => _level >= maxLevel;
  int get flashSpeedMs => speedForLevel(_level);
  int get termCount => termCountForLevel(_level);

  double get xpProgress =>
      isMaxLevel ? 1.0 : (_xp / requiredXp).clamp(0.0, 1.0);

  /// Số câu đúng cần đạt để lên cấp tiếp theo:
  /// Lv 1 -> 2: 3 câu, Lv 2 -> 3: 4 câu, ..., Lv 9 -> 10: 11 câu.
  static int requiredXpForLevel(int level) {
    final safeLevel = level.clamp(minLevel, maxLevel);
    return safeLevel + 2;
  }

  /// Tốc độ chớp số (ms) tương ứng với từng cấp độ (2500ms -> 1000ms).
  static int speedForLevel(int level) {
    final safeLevel = level.clamp(minLevel, maxLevel);
    return _speedByLevel[safeLevel - 1];
  }

  /// Số lượng số chớp mỗi câu tăng dần theo cấp độ.
  static int termCountForLevel(int level) {
    final safeLevel = level.clamp(minLevel, maxLevel);
    if (safeLevel <= 2) return 2;
    if (safeLevel <= 5) return 3;
    if (safeLevel <= 8) return 4;
    return 5;
  }

  /// Ghi nhận 1 lượt trả lời của bé và trả về trạng thái cập nhật.
  FlashAnzanStepResult recordAnswer({required bool isCorrect}) {
    final previousLevel = _level;

    if (!isCorrect) {
      return FlashAnzanStepResult(
        previousLevel: previousLevel,
        newLevel: _level,
        currentXp: _xp,
        requiredXp: requiredXp,
        flashSpeedMs: flashSpeedMs,
        termCount: termCount,
        didLevelUp: false,
        isMaxLevel: isMaxLevel,
        feedbackMessage: isMaxLevel
            ? 'Không sao đâu! Bé đang ở Cấp $maxLevel tối đa rồi, thử lại nhé!'
            : 'Không sao đâu! Cần thêm ${requiredXp - _xp} câu đúng nữa để lên Cấp ${_level + 1} nhé!',
      );
    }

    if (isMaxLevel) {
      _xp = requiredXp;
      return FlashAnzanStepResult(
        previousLevel: previousLevel,
        newLevel: _level,
        currentXp: _xp,
        requiredXp: requiredXp,
        flashSpeedMs: flashSpeedMs,
        termCount: termCount,
        didLevelUp: false,
        isMaxLevel: true,
        feedbackMessage:
            'Siêu đẳng! Bé đã chinh phục Cấp $maxLevel tối đa (1000ms)! 🏆',
      );
    }

    _xp += 1;
    final needed = requiredXpForLevel(_level);

    if (_xp >= needed) {
      _level += 1;
      _xp = _level >= maxLevel ? requiredXpForLevel(maxLevel) : 0;

      final nextNote = _level >= maxLevel
          ? 'Xuất sắc! Bé đã đạt Cấp $maxLevel tối đa với tốc độ ${flashSpeedMs}ms! 🏆'
          : 'Tuyệt vời! Bé lên Cấp $_level ($termCount số • ${flashSpeedMs}ms)! Cần ${requiredXpForLevel(_level)} câu đúng để lên Cấp ${_level + 1}!';

      return FlashAnzanStepResult(
        previousLevel: previousLevel,
        newLevel: _level,
        currentXp: _xp,
        requiredXp: requiredXp,
        flashSpeedMs: flashSpeedMs,
        termCount: termCount,
        didLevelUp: true,
        isMaxLevel: isMaxLevel,
        feedbackMessage: nextNote,
      );
    }

    final remaining = needed - _xp;
    return FlashAnzanStepResult(
      previousLevel: previousLevel,
      newLevel: _level,
      currentXp: _xp,
      requiredXp: needed,
      flashSpeedMs: flashSpeedMs,
      termCount: termCount,
      didLevelUp: false,
      isMaxLevel: false,
      feedbackMessage:
          'Đúng rồi! Còn $remaining câu đúng nữa là bé lên Cấp ${_level + 1} nhé! 🌟',
    );
  }
}
