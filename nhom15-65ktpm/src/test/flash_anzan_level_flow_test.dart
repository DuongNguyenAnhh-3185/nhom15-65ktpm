import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:soroban_kids_app/core/services/storage_service.dart';
import 'package:soroban_kids_app/features/3_lessons_flash_anzan/domain/flash_anzan_progression.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Flash Anzan 10-level progression: monotonic level-up only, increasing XP per level & persistence',
    () async {
      final storage = StorageService();
      var profile = await storage.getChildProfile();
      expect(profile.flashAnzanLevel, 1);
      expect(profile.flashAnzanXp, 0);
      expect(profile.flashSpeedMs, 2500);

      final progression = FlashAnzanProgression(
        initialLevel: profile.flashAnzanLevel,
        initialXp: profile.flashAnzanXp,
      );

      // 1. Trả lời sai ở Level 1 -> KHÔNG hạ cấp, XP vẫn giữ nguyên 0
      var step = progression.recordAnswer(isCorrect: false);
      expect(step.newLevel, 1);
      expect(step.currentXp, 0);
      expect(step.didLevelUp, isFalse);

      // 2. Level 1 -> 2 cần 3 câu đúng (và sai giữa chừng không làm mất XP)
      expect(progression.requiredXp, 3);
      expect(progression.termCount, 2);
      step = progression.recordAnswer(isCorrect: true);
      expect(step.currentXp, 1);
      step = progression.recordAnswer(isCorrect: false);
      expect(step.currentXp, 1); // XP không bị trừ, không tụt cấp
      step = progression.recordAnswer(isCorrect: true);
      expect(step.currentXp, 2);
      step = progression.recordAnswer(isCorrect: true);
      expect(step.didLevelUp, isTrue);
      expect(step.previousLevel, 1);
      expect(step.newLevel, 2);
      expect(step.currentXp, 0);
      expect(step.requiredXp, 4); // Level 2 -> 3 cần 4 câu đúng
      expect(step.flashSpeedMs, 2300);

      await storage.saveChildProfile(
        profile.copyWith(
          flashAnzanLevel: step.newLevel,
          flashAnzanXp: step.currentXp,
          flashSpeedMs: step.flashSpeedMs,
        ),
      );
      final reloaded = await storage.getChildProfile();
      expect(reloaded.flashAnzanLevel, 2);
      expect(reloaded.flashAnzanXp, 0);
      expect(reloaded.flashSpeedMs, 2300);

      // 3. Tiếp tục lên từ Level 2 -> Level 10: mỗi cấp tăng số câu yêu cầu (4, 5, ..., 11)
      for (int lv = 2; lv < 10; lv++) {
        final needed = FlashAnzanProgression.requiredXpForLevel(lv);
        expect(needed, lv + 2);
        for (int q = 0; q < needed; q++) {
          step = progression.recordAnswer(isCorrect: true);
        }
        expect(step.didLevelUp, isTrue);
        expect(step.newLevel, lv + 1);
      }

      // 4. Đạt Level 10 (tối đa): tốc độ 1000ms, 5 số chớp, không vượt quá 10 và không tụt khi sai
      expect(progression.currentLevel, 10);
      expect(progression.isMaxLevel, isTrue);
      expect(progression.flashSpeedMs, 1000);
      expect(progression.termCount, 5);

      step = progression.recordAnswer(isCorrect: false);
      expect(step.newLevel, 10);
      step = progression.recordAnswer(isCorrect: true);
      expect(step.newLevel, 10);
      expect(step.didLevelUp, isFalse);
    },
  );
}
