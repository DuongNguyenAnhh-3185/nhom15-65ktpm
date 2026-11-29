import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soroban_kids_app/core/services/audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('feedback sound assets are bundled at the configured paths', () async {
    final applause = await rootBundle.load(AudioService.successSoundAssetPath);
    final gentleWah =
        await rootBundle.load(AudioService.incorrectSoundAssetPath);

    expect(applause.lengthInBytes, greaterThan(0));
    expect(gentleWah.lengthInBytes, greaterThan(0));
  });

  test('selectBestVietnameseVoice prioritizes natural Vietnamese voices', () {
    final selected = AudioService.selectBestVietnameseVoice([
      {'name': 'Microsoft An - Vietnamese (Vietnam)', 'locale': 'vi-VN'},
      {'name': 'Google US English', 'locale': 'en-US'},
      {'name': 'Google Tiếng Việt', 'locale': 'vi-VN'},
      {
        'name': 'Microsoft HoaiMy Online (Natural) - Vietnamese (Vietnam)',
        'locale': 'vi-VN',
      },
    ]);

    expect(selected?['name'],
        'Microsoft HoaiMy Online (Natural) - Vietnamese (Vietnam)');
    expect(selected?['locale'], 'vi-VN');
  });

  test('selectBestVietnameseVoice falls back to Google or gft voice on mobile',
      () {
    final selected = AudioService.selectBestVietnameseVoice([
      {'name': 'vi-vn-x-vid-local', 'locale': 'vi-VN'},
      {'name': 'vi-vn-x-gft-network', 'locale': 'vi-VN'},
    ]);

    expect(selected?['name'], 'vi-vn-x-gft-network');
  });

  test('selectBestVietnameseVoice blocks male voices Microsoft An and NamMinh',
      () {
    final selected = AudioService.selectBestVietnameseVoice([
      {'name': 'Microsoft An - Vietnamese (Vietnam)', 'locale': 'vi-VN'},
      {'name': 'Microsoft NamMinh Online (Natural)', 'locale': 'vi-VN'},
    ]);

    expect(selected, isNull);
  });

  test('bundled HoaiMyNeural voice prompts resolve and load from rootBundle',
      () async {
    expect(AudioService.edgeTtsVoice, 'vi-VN-HoaiMyNeural');
    expect(
      AudioService.resolveBundledVoiceAssets('Sẵn sàng chớp số nào!'),
      ['assets/audio/voice_prompts/flash_ready.mp3'],
    );
    expect(
      AudioService.resolveBundledVoiceAssets('25'),
      ['assets/audio/voice_prompts/num_25.mp3'],
    );
    expect(
      AudioService.resolveBundledVoiceAssets('3 + 2 = ?'),
      [
        'assets/audio/voice_prompts/num_3.mp3',
        'assets/audio/voice_prompts/op_cong.mp3',
        'assets/audio/voice_prompts/num_2.mp3',
        'assets/audio/voice_prompts/op_bang.mp3',
        'assets/audio/voice_prompts/op_bao_nhieu.mp3',
      ],
    );
    expect(
      AudioService.resolveBundledVoiceAssets('4 trừ 2 bằng bao nhiêu?'),
      [
        'assets/audio/voice_prompts/num_4.mp3',
        'assets/audio/voice_prompts/op_tru.mp3',
        'assets/audio/voice_prompts/num_2.mp3',
        'assets/audio/voice_prompts/op_bang.mp3',
        'assets/audio/voice_prompts/op_bao_nhieu.mp3',
      ],
    );
    expect(
      AudioService.resolveBundledVoiceAssets(
          'Tay phải: 3 ngón trỏ + giữa + áp út (3), bằng 3'),
      [
        'assets/audio/voice_prompts/hand_right.mp3',
        'assets/audio/voice_prompts/num_3.mp3',
        'assets/audio/voice_prompts/finger_ngon_tro.mp3',
        'assets/audio/voice_prompts/op_cong.mp3',
        'assets/audio/voice_prompts/finger_giua.mp3',
        'assets/audio/voice_prompts/op_cong.mp3',
        'assets/audio/voice_prompts/finger_ap_ut.mp3',
        'assets/audio/voice_prompts/num_3.mp3',
        'assets/audio/voice_prompts/op_bang.mp3',
        'assets/audio/voice_prompts/num_3.mp3',
      ],
    );
    expect(
      AudioService.resolveBundledVoiceAssets(
          'Chào bé! Tuyệt vời! 7 ngày liên tiếp rồi! 🎉'),
      [
        'assets/audio/voice_prompts/greet_chao_be.mp3',
        'assets/audio/voice_prompts/phrase_tuyet_voi.mp3',
        'assets/audio/voice_prompts/num_7.mp3',
        'assets/audio/voice_prompts/phrase_ngay_lien_tiep_roi.mp3',
      ],
    );
    expect(
      AudioService.resolveBundledVoiceAssets('Gợi ý: Phép tính là 3, 2, -1'),
      [
        'assets/audio/voice_prompts/phrase_goi_y_phep_tinh.mp3',
        'assets/audio/voice_prompts/num_3.mp3',
        'assets/audio/voice_prompts/num_2.mp3',
        'assets/audio/voice_prompts/op_tru.mp3',
        'assets/audio/voice_prompts/num_1.mp3',
      ],
    );

    final sample =
        await rootBundle.load('assets/audio/voice_prompts/flash_ready.mp3');
    final numSample =
        await rootBundle.load('assets/audio/voice_prompts/num_25.mp3');
    final fingerSample =
        await rootBundle.load('assets/audio/voice_prompts/finger_ngon_tro.mp3');
    expect(sample.lengthInBytes, greaterThan(0));
    expect(numSample.lengthInBytes, greaterThan(0));
    expect(fingerSample.lengthInBytes, greaterThan(0));
  });

  test('every app speech flow resolves to existing non-empty MP3 assets',
      () async {
    final samples = <String>[
      // Home screen greetings
      'Chào bé! Hôm nay mình cùng chơi toán nhé!',
      'Chào bé! Giỏi lắm! 5 ngày liên tiếp!',
      'Chào bé! Tuyệt vời! 12 ngày liên tiếp rồi!',
      // Home screen finger descriptions (0..9 + 2-hand)
      'Tay phải nắm tay, bằng 0',
      'Tay phải: 1 ngón trỏ (1), bằng 1',
      'Tay phải: 2 ngón trỏ + giữa (2), bằng 2',
      'Tay phải: 3 ngón trỏ + giữa + áp út (3), bằng 3',
      'Tay phải: 4 ngón dài (4), bằng 4',
      'Tay phải: Ngón cái (5), bằng 5',
      'Tay phải: Ngón cái (5) + 1 ngón trỏ (1) = 6, bằng 6',
      'Tay phải: Ngón cái (5) + 2 ngón (2) = 7, bằng 7',
      'Tay phải: Ngón cái (5) + 3 ngón (3) = 8, bằng 8',
      'Tay phải: Cả 5 ngón xòe = 9, bằng 9',
      'Tay trái 2 chục, tay phải 5 đơn vị. Tổng là 25',
      // Lesson play screen prompts & hints
      '4 trừ 2 bằng bao nhiêu? Bắt đầu từ 4 rồi gập bớt 2 nhé!',
      '3 cộng 5 bằng bao nhiêu? Bắt đầu từ 3 rồi xòe thêm 5 nhé!',
      'Bé hãy thêm 10 trước, rồi bớt lại 1 nhé!',
      'Bé hãy bớt 10 trước, rồi thêm lại 1 nhé!',
      'Đừng lo bé nhé! 4 - 2. Bé hãy quan sát ngón tay nè!',
      // Flash Anzan prompts, steps, praises & encouragement
      'Sẵn sàng chớp số nào!',
      'Bắt đầu!',
      '5',
      'cộng 3',
      'trừ 2',
      'Kết quả bằng bao nhiêu nhỉ?',
      'Hoan hô bé! Bé làm hoàn toàn chính xác! Bé giỏi quá!',
      'Tuyệt vời quá! Bé tính rất nhanh và chuẩn xác!',
      'Xuất sắc! Bé nhớ bài và dùng ngón tay rất siêu!',
      'Chúc mừng bé! Bé đã tính đúng rồi nhé!',
      'Bé đừng buồn nhé! Cùng nghe hướng dẫn nào: Đáp án chính xác là 6 bé nhé!',
      'Bé đừng buồn nhé! Cùng xem hướng dẫn để làm lại cho đúng nào!',
      'Gợi ý: Phép tính là 4, -2, 3',
      // Voice mic hint
      'Không sao đâu bé nhé, cùng xem gợi ý nào!',
    ];

    final checkedAssets = <String>{};
    for (final text in samples) {
      final assets = AudioService.resolveBundledVoiceAssets(text);
      expect(assets, isNotEmpty, reason: 'No bundled assets for: "$text"');
      for (final asset in assets) {
        if (checkedAssets.add(asset)) {
          final data = await rootBundle.load(asset);
          expect(data.lengthInBytes, greaterThan(0),
              reason: 'Empty asset: $asset');
        }
      }
    }
  });
}
