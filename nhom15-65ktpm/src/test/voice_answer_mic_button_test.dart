import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soroban_kids_app/features/4_ai_voice_tutor/presentation/widgets/voice_answer_mic_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugin.csdcorp.com/speech_to_text');

  Future<void> mockSpeechChannel({
    required bool available,
    void Function(Map<dynamic, dynamic> args)? onListen,
  }) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'initialize':
          return available;
        case 'listen':
          if (onListen != null && call.arguments is Map) {
            onListen(call.arguments as Map<dynamic, dynamic>);
          }
          return true;
        case 'stop':
        case 'cancel':
          return true;
        default:
          return null;
      }
    });
  }

  Future<void> emitRecognition(String words, {required bool finalResult}) async {
    final payload = jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': 0.95},
      ],
      'resultType': finalResult ? 2 : 0,
    });
    final data = const StandardMethodCodec().encodeMethodCall(
      MethodCall('textRecognition', payload),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(channel.name, data, (_) {});
  }

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Widget buildSubject({
    required void Function(int number, String rawSpeech) onAnswerDetected,
    void Function(String reason)? onHintRequested,
    void Function(String status)? onStatusChanged,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: VoiceAnswerMicButton(
            onAnswerDetected: onAnswerDetected,
            onHintRequested: onHintRequested,
            onStatusChanged: onStatusChanged,
          ),
        ),
      ),
    );
  }

  testWidgets('mở hộp thoại mô phỏng khi mic không khả dụng và không lặp chip',
      (WidgetTester tester) async {
    await mockSpeechChannel(available: false);
    await tester.pumpWidget(buildSubject(onAnswerDetected: (_, __) {}));

    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nói đáp án (Mô phỏng AI)'), findsOneWidget);
    expect(find.text('mười lăm ạ'), findsOneWidget);
    expect(find.text('hăm mốt'), findsOneWidget);
    expect(find.text('hai nhăm'), findsOneWidget);
    expect(find.text('con không biết'), findsOneWidget);
  });

  testWidgets('chọn chip phương ngữ "hăm mốt" trả về đáp án 21',
      (WidgetTester tester) async {
    await mockSpeechChannel(available: false);
    int? detectedValue;
    String? detectedRaw;

    await tester.pumpWidget(
      buildSubject(
        onAnswerDetected: (value, raw) {
          detectedValue = value;
          detectedRaw = raw;
        },
      ),
    );

    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('hăm mốt'));
    await tester.pump();
    await tester.tap(find.text('Xác nhận'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(detectedValue, 21);
    expect(detectedRaw, 'hăm mốt');
    expect(tester.takeException(), isNull);
  });

  testWidgets('câu từ chối "con không biết" kích hoạt gợi ý, không chấm sai',
      (WidgetTester tester) async {
    await mockSpeechChannel(available: false);
    int? detectedValue;
    String? hintReason;

    await tester.pumpWidget(
      buildSubject(
        onAnswerDetected: (value, _) => detectedValue = value,
        onHintRequested: (reason) => hintReason = reason,
      ),
    );

    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('con không biết'));
    await tester.pump();
    await tester.tap(find.text('Xác nhận'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));

    expect(detectedValue, isNull);
    expect(hintReason, 'con không biết');
    expect(tester.takeException(), isNull);
  });

  testWidgets('số ngoài phạm vi 0–99 ("105") bị từ chối và hiện thông báo',
      (WidgetTester tester) async {
    await mockSpeechChannel(available: false);
    int? detectedValue;

    await tester.pumpWidget(
      buildSubject(onAnswerDetected: (value, _) => detectedValue = value),
    );

    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextField), '105');
    await tester.tap(find.text('Xác nhận'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(detectedValue, isNull);
    expect(
      find.text('Không tìm thấy số 0-99 trong câu: "105"'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'mic thật dùng locale vi-VN và không chốt sớm khi partial result',
      (WidgetTester tester) async {
    String? capturedLocale;
    int? detectedValue;
    String? detectedRaw;
    await mockSpeechChannel(
      available: true,
      onListen: (args) {
        capturedLocale = args['localeId'] as String?;
      },
    );

    await tester.pumpWidget(
      buildSubject(
        onAnswerDetected: (value, raw) {
          detectedValue = value;
          detectedRaw = raw;
        },
      ),
    );

    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(capturedLocale, 'vi-VN');

    // Partial "hai" không được chốt sớm thành 2.
    await emitRecognition('hai', finalResult: false);
    await tester.pump();
    expect(detectedValue, isNull);

    // Final "hai mươi lăm" chốt đúng 25.
    await emitRecognition('hai mươi lăm', finalResult: true);
    await tester.pump();
    expect(detectedValue, 25);
    expect(detectedRaw, 'hai mươi lăm');

    // Lần nghe thứ 2: partial "con không" không được chốt sớm thành 0!
    detectedValue = null;
    String? hintReason;
    await tester.pumpWidget(
      buildSubject(
        onAnswerDetected: (value, _) => detectedValue = value,
        onHintRequested: (reason) => hintReason = reason,
      ),
    );
    await tester.tap(find.byIcon(Icons.mic_none_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await emitRecognition('con không', finalResult: false);
    await tester.pump();
    expect(detectedValue, isNull);

    await emitRecognition('con không biết', finalResult: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2600));
    expect(detectedValue, isNull);
    expect(hintReason, 'con không biết');
    expect(tester.takeException(), isNull);
  });
}
