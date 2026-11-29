import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:soroban_kids_app/core/services/storage_service.dart';
import 'package:soroban_kids_app/features/4_ai_voice_tutor/domain/engine/adaptive_learning_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Flash Anzan level-up flow: Level 1 -> Level 2 -> Level 3 -> Speed Up (-200ms) & Persist',
    () async {
      final storage = StorageService();
      var profile = await storage.getChildProfile();
      expect(profile.flashAnzanLevel, 1);
      expect(profile.flashSpeedMs, 2500);

      final engine = AdaptiveLearningEngine(
        initialState: AdaptiveState(
          currentDifficulty: profile.flashAnzanLevel,
          flashDurationMs: profile.flashSpeedMs,
        ),
      );

      // 1. 4 câu đầu tiên: chưa đủ cửa sổ 5 câu -> giữ nguyên cấp 1
      for (int i = 0; i < 4; i++) {
        final d = engine.processAttempt(
          AttemptResult(
            isCorrect: true,
            responseTimeMs: 1200,
            mode: PracticeMode.flashAnzan,
            difficultyLevel: engine.state.currentDifficulty,
            flashDurationMs: engine.state.flashDurationMs,
          ),
        );
        expect(d.adaptationAction, AdaptationAction.maintain);
        expect(d.recommendedLevel, 1);
      }

      // 2. Câu thứ 5 đúng nhanh (< 2500ms, 100% >= 80%) -> Lên Cấp 2, giữ nhịp chậm 2500ms
      var decision = engine.processAttempt(
        AttemptResult(
          isCorrect: true,
          responseTimeMs: 1200,
          mode: PracticeMode.flashAnzan,
          difficultyLevel: engine.state.currentDifficulty,
          flashDurationMs: engine.state.flashDurationMs,
        ),
      );
      expect(decision.adaptationAction, AdaptationAction.levelUp);
      var flashLevel = decision.recommendedLevel.clamp(1, 3).toInt();
      var flashSpeed = profile.flashSpeedMs.clamp(2000, 2500).toInt();
      expect(flashLevel, 2);
      expect(flashSpeed, 2500);

      engine.updateConfig(difficulty: flashLevel, flashDurationMs: flashSpeed);
      await storage.saveChildProfile(
        profile.copyWith(flashAnzanLevel: flashLevel, flashSpeedMs: flashSpeed),
      );

      // 3. Làm tiếp 5 câu đúng nhanh ở Cấp 2 -> Lên Cấp 3
      for (int i = 0; i < 5; i++) {
        decision = engine.processAttempt(
          AttemptResult(
            isCorrect: true,
            responseTimeMs: 1500,
            mode: PracticeMode.flashAnzan,
            difficultyLevel: engine.state.currentDifficulty,
            flashDurationMs: engine.state.flashDurationMs,
          ),
        );
      }
      expect(decision.adaptationAction, AdaptationAction.levelUp);
      flashLevel = decision.recommendedLevel.clamp(1, 3).toInt();
      expect(flashLevel, 3);

      // 4. Khi đã ở Cấp 3, làm tốt 5 câu -> Giữ Cấp 3, giảm tốc độ chớp -200ms (2500 -> 2300ms)
      engine.updateConfig(difficulty: flashLevel, flashDurationMs: flashSpeed);
      for (int i = 0; i < 5; i++) {
        decision = engine.processAttempt(
          AttemptResult(
            isCorrect: true,
            responseTimeMs: 1400,
            mode: PracticeMode.flashAnzan,
            difficultyLevel: engine.state.currentDifficulty,
            flashDurationMs: engine.state.flashDurationMs,
          ),
        );
      }
      expect(decision.adaptationAction, AdaptationAction.levelUp);
      flashSpeed = (flashSpeed - AdaptiveLearningEngine.speedStepMs)
          .clamp(1000, 2500)
          .toInt();
      expect(flashSpeed, 2300);

      await storage.saveChildProfile(
        profile.copyWith(flashAnzanLevel: flashLevel, flashSpeedMs: flashSpeed),
      );

      final reloaded = await storage.getChildProfile();
      expect(reloaded.flashAnzanLevel, 3);
      expect(reloaded.flashSpeedMs, 2300);
    },
  );
}
