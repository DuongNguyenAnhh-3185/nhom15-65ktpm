import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';

class AudioService {
  static const String successSoundAssetPath =
      'assets/audio/sfx/applause.wav';
  static const String incorrectSoundAssetPath =
      'assets/audio/sfx/gentle_wah.wav';
  static const String edgeTtsVoice = 'vi-VN-HoaiMyNeural';

  static const Map<String, String> _exactPhraseAssets = {
    'Hoan hô bé! Bé làm hoàn toàn chính xác! Bé giỏi quá!':
        'assets/audio/voice_prompts/praise_0.mp3',
    'Tuyệt vời quá! Bé tính rất nhanh và chuẩn xác!':
        'assets/audio/voice_prompts/praise_1.mp3',
    'Xuất sắc! Bé nhớ bài và dùng ngón tay rất siêu!':
        'assets/audio/voice_prompts/praise_2.mp3',
    'Xuất sắc! Bé nhớ bài và dùng ngón tay rất giỏi!':
        'assets/audio/voice_prompts/praise_2.mp3',
    'Chúc mừng bé! Bé đã tính đúng rồi nhé!':
        'assets/audio/voice_prompts/praise_3.mp3',
    'Bé đừng buồn nhé! Cùng xem hướng dẫn để làm lại cho đúng nào!':
        'assets/audio/voice_prompts/encourage_default.mp3',
    'Sẵn sàng chớp số nào!': 'assets/audio/voice_prompts/flash_ready.mp3',
    'Bắt đầu!': 'assets/audio/voice_prompts/flash_start.mp3',
    'Kết quả bằng bao nhiêu nhỉ?': 'assets/audio/voice_prompts/flash_ask.mp3',
    'Không sao đâu bé nhé, cùng xem gợi ý nào!':
        'assets/audio/voice_prompts/hint_generic.mp3',
    'Chào bé! Hôm nay mình cùng chơi toán nhé!':
        'assets/audio/voice_prompts/greet_default.mp3',
  };

  static final Map<String, String> _tokenAssets = _buildTokenAssets();

  static Map<String, String> _buildTokenAssets() {
    final map = <String, String>{
      'bé đừng buồn nhé cùng nghe hướng dẫn nào':
          'assets/audio/voice_prompts/encourage_prefix.mp3',
      'bé hãy quan sát ngón tay nè':
          'assets/audio/voice_prompts/phrase_quan_sat.mp3',
      'đáp án chính xác là': 'assets/audio/voice_prompts/phrase_dap_an_la.mp3',
      'ngày liên tiếp rồi':
          'assets/audio/voice_prompts/phrase_ngay_lien_tiep_roi.mp3',
      'gợi ý phép tính là':
          'assets/audio/voice_prompts/phrase_goi_y_phep_tinh.mp3',
      'ngày liên tiếp': 'assets/audio/voice_prompts/phrase_ngay_lien_tiep.mp3',
      'đừng lo bé nhé': 'assets/audio/voice_prompts/phrase_dung_lo.mp3',
      'tay phải nắm tay': 'assets/audio/voice_prompts/hand_right_fist.mp3',
      'rồi xòe thêm': 'assets/audio/voice_prompts/phrase_xoe_them.mp3',
      'rồi gập bớt': 'assets/audio/voice_prompts/phrase_gap_bot.mp3',
      'rồi thêm lại': 'assets/audio/voice_prompts/hint_roi_them_lai.mp3',
      'rồi bớt lại': 'assets/audio/voice_prompts/hint_roi_bot_lai.mp3',
      'bé hãy thêm': 'assets/audio/voice_prompts/hint_be_hay_them.mp3',
      'bé hãy bớt': 'assets/audio/voice_prompts/hint_be_hay_bot.mp3',
      'bắt đầu từ': 'assets/audio/voice_prompts/phrase_bat_dau_tu.mp3',
      'trước': 'assets/audio/voice_prompts/hint_truoc.mp3',
      'bao nhiêu': 'assets/audio/voice_prompts/op_bao_nhieu.mp3',
      'tuyệt vời': 'assets/audio/voice_prompts/phrase_tuyet_voi.mp3',
      'giỏi lắm': 'assets/audio/voice_prompts/phrase_gioi_lam.mp3',
      'chào bé': 'assets/audio/voice_prompts/greet_chao_be.mp3',
      'tay trái': 'assets/audio/voice_prompts/hand_left.mp3',
      'tay phải': 'assets/audio/voice_prompts/hand_right.mp3',
      'nắm tay': 'assets/audio/voice_prompts/finger_nam_tay.mp3',
      'ngón trỏ': 'assets/audio/voice_prompts/finger_ngon_tro.mp3',
      'ngón dài': 'assets/audio/voice_prompts/finger_ngon_dai.mp3',
      'ngón cái': 'assets/audio/voice_prompts/finger_ngon_cai.mp3',
      'áp út': 'assets/audio/voice_prompts/finger_ap_ut.mp3',
      'đơn vị': 'assets/audio/voice_prompts/unit_don_vi.mp3',
      'tổng là': 'assets/audio/voice_prompts/phrase_tong_la.mp3',
      'bé nhé': 'assets/audio/voice_prompts/phrase_be_nhe.mp3',
      'giữa': 'assets/audio/voice_prompts/finger_giua.mp3',
      'ngón': 'assets/audio/voice_prompts/finger_ngon.mp3',
      'chục': 'assets/audio/voice_prompts/unit_chuc.mp3',
      'cả': 'assets/audio/voice_prompts/finger_ca.mp3',
      'xòe': 'assets/audio/voice_prompts/finger_xoe.mp3',
      'nhé': 'assets/audio/voice_prompts/phrase_nhe.mp3',
      'cộng': 'assets/audio/voice_prompts/op_cong.mp3',
      'trừ': 'assets/audio/voice_prompts/op_tru.mp3',
      'bằng': 'assets/audio/voice_prompts/op_bang.mp3',
    };
    for (var i = 0; i <= 99; i++) {
      map[numberToVietnameseWords(i)] = 'assets/audio/voice_prompts/num_$i.mp3';
    }
    return map;
  }

  final FlutterTts _flutterTts = FlutterTts();
  final AudioPlayer _voicePlayer = AudioPlayer();
  final AudioPlayer _successPlayer = AudioPlayer();
  final AudioPlayer _incorrectPlayer = AudioPlayer();
  late final Future<void> _feedbackAssetsReady;
  int _feedbackGeneration = 0;
  int _speechGeneration = 0;
  bool _isTtsInitialized = false;
  bool _hasFemaleVietnameseVoice = false;
  Future<void>? _initialization;

  AudioService() {
    _initTts();
    _feedbackAssetsReady = _prepareFeedbackAssets();
  }

  Future<void> _initTts() {
    if (_isTtsInitialized) return Future.value();

    return _initialization ??= _configureTts().whenComplete(() {
      _initialization = null;
    });
  }

  static double get defaultSpeechRate => kIsWeb ? 0.92 : 0.45;
  static const double defaultPitch = 1.28;

  /// Tìm danh sách asset giọng `edge-tts` (`vi-VN-HoaiMyNeural`) tương ứng với [text].
  /// Trả về rỗng nếu câu chứa nội dung động không có sẵn trong bộ asset.
  static List<String> resolveBundledVoiceAssets(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];

    final exactAsset = _exactPhraseAssets[trimmed];
    if (exactAsset != null) return [exactAsset];

    final normalized = normalizeToVietnamese(trimmed)
        .toLowerCase()
        .replaceAll(RegExp(r'[.,!?:;()🎉🔥]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (normalized.isEmpty) return const [];

    final words = normalized.split(' ');
    final assets = <String>[];
    var index = 0;
    while (index < words.length) {
      String? matchedAsset;
      var matchedLen = 0;
      for (var len = 9; len >= 1; len--) {
        if (index + len > words.length) continue;
        final phrase = words.sublist(index, index + len).join(' ');
        final asset = _tokenAssets[phrase];
        if (asset != null) {
          matchedAsset = asset;
          matchedLen = len;
          break;
        }
      }
      if (matchedAsset == null) {
        return const [];
      }
      assets.add(matchedAsset);
      index += matchedLen;
    }
    return assets;
  }

  Future<void> _configureTts() async {
    try {
      await _flutterTts.setLanguage('vi-VN');
      await _flutterTts.setSpeechRate(defaultSpeechRate);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(defaultPitch);

      // Trình duyệt có thể tải danh sách giọng nói trễ khi ứng dụng vừa mở.
      final vietnameseVoice = await _findVietnameseVoice();
      if (vietnameseVoice != null) {
        _hasFemaleVietnameseVoice = true;
        await _flutterTts.setVoice(vietnameseVoice);
        await _flutterTts.setLanguage(vietnameseVoice['locale']!);
      } else {
        _hasFemaleVietnameseVoice = false;
      }

      _isTtsInitialized = true;
    } catch (_) {
      _isTtsInitialized = false;
    }
  }

  /// Chọn giọng tiếng Việt tự nhiên và truyền cảm nhất theo thứ tự ưu tiên:
  /// Microsoft HoaiMy (Natural) > Google Tiếng Việt > Neural/Natural > gft (Android) > vi-VN khác.
  static Map<String, String>? selectBestVietnameseVoice(List<dynamic> voices) {
    Map<String, String>? bestVoice;
    var bestScore = -999;

    for (final voice in voices) {
      if (voice is! Map) continue;
      final locale = (voice['locale'] ?? '').toString();
      final name = (voice['name'] ?? '').toString();
      final normalizedLocale = locale.replaceAll('_', '-').toLowerCase();
      if (normalizedLocale != 'vi' && !normalizedLocale.startsWith('vi-')) {
        continue;
      }

      final lowerName = name.toLowerCase();
      // Chặn triệt để các giọng nam mặc định (Microsoft An, NamMinh).
      if (RegExp(r'\bmicrosoft\s+an\b').hasMatch(lowerName) ||
          lowerName.contains('namminh')) {
        continue;
      }

      var score = normalizedLocale == 'vi-vn' ? 20 : 10;

      if (lowerName.contains('hoaimy')) score += 100;
      if (lowerName.contains('google')) score += 90;
      if (lowerName.contains('natural') || lowerName.contains('neural')) {
        score += 80;
      }
      if (lowerName.contains('online')) score += 30;
      if (lowerName.contains('gft') ||
          lowerName.contains('female') ||
          lowerName.contains('nu')) {
        score += 60;
      }
      if (lowerName.contains('compact')) score -= 20;

      if (score > bestScore) {
        bestScore = score;
        bestVoice = {'name': name, 'locale': locale};
      }
    }
    return bestVoice;
  }

  Future<Map<String, String>?> _findVietnameseVoice() async {
    const maxAttempts = 8;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final voices = await _flutterTts.getVoices;
        if (voices is List) {
          final best = selectBestVietnameseVoice(voices);
          if (best != null) return best;
        }
      } catch (_) {}

      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    return null;
  }

  /// Chuyển đổi số nguyên (0 đến 99) thành chữ tiếng Việt chuẩn xác
  static String numberToVietnameseWords(int n) {
    if (n < 0) return 'âm ${numberToVietnameseWords(-n)}';
    if (n == 0) return 'không';
    const digits = [
      'không',
      'một',
      'hai',
      'ba',
      'bốn',
      'năm',
      'sáu',
      'bảy',
      'tám',
      'chín'
    ];
    if (n < 10) return digits[n];
    if (n == 10) return 'mười';
    if (n < 20) {
      final unit = n % 10;
      if (unit == 5) return 'mười lăm';
      return 'mười ${digits[unit]}';
    }
    final tens = n ~/ 10;
    final unit = n % 10;
    final tensStr = '${digits[tens]} mươi';
    if (unit == 0) return tensStr;
    if (unit == 1) return '${digits[tens]} mươi mốt';
    if (unit == 4) return '${digits[tens]} mươi tư';
    if (unit == 5) return '${digits[tens]} mươi lăm';
    return '$tensStr ${digits[unit]}';
  }

  /// Chuẩn hóa toàn bộ câu đọc thành tiếng Việt hoàn toàn:
  /// - Chuyển dấu phép tính +, -, =, ? sang chữ tiếng Việt ("cộng", "trừ", "bằng", "bao nhiêu")
  /// - Chuyển mọi con số 0-99 thành chữ tiếng Việt để tránh bị đọc bằng tiếng Anh
  static String normalizeToVietnamese(String text) {
    var result = text;
    // Chuyển các phép toán và ký tự đặc biệt (tránh lặp "bao nhiêu" khi câu đã có "bao nhiêu?")
    result = result.replaceAll('+', ' cộng ');
    result = result.replaceAll('-', ' trừ ');
    result = result.replaceAll('=', ' bằng ');
    result = result.replaceAll(
      RegExp(r'bao nhiêu\s*\?', caseSensitive: false),
      'bao nhiêu ',
    );
    result = result.replaceAll('?', ' bao nhiêu ');

    // Chuẩn hóa khoảng trắng trước khi trích xuất số
    result = result.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Chuyển các số độc lập trong chuỗi sang chữ tiếng Việt
    result = result.replaceAllMapped(RegExp(r'\b\d+\b'), (match) {
      final val = int.tryParse(match.group(0)!);
      if (val != null && val >= 0 && val <= 99) {
        return numberToVietnameseWords(val);
      }
      return match.group(0)!;
    });

    return result.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Phát âm văn bản đã được chuẩn hóa 100% tiếng Việt
  Future<void> speak(String text) => speakWithRate(text, defaultSpeechRate);

  /// Phát âm văn bản với tốc độ tùy chỉnh (ví dụ nhịp nhanh ở Flash Anzan).
  /// Ưu tiên phát bộ file giọng nữ `vi-VN-HoaiMyNeural` (`edge-tts`) đóng gói sẵn
  /// trong `assets/audio/voice_prompts/` (chạy ổn định trên cả Web Chrome/Edge và Mobile),
  /// fallback sang `flutter_tts` cho các câu động (ví dụ lời chào theo tên bé).
  Future<void> speakWithRate(String text, double speechRate) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final generation = ++_speechGeneration;
    await _stopVoicePlayback();
    if (generation != _speechGeneration) return;

    final bundledAssets = resolveBundledVoiceAssets(trimmed);
    if (bundledAssets.isNotEmpty) {
      final playbackSpeed = (speechRate / defaultSpeechRate).clamp(0.75, 1.45);
      final needsSpeedChange = (playbackSpeed - 1.0).abs() > 0.05;
      try {
        if (bundledAssets.length == 1) {
          await _voicePlayer.setAsset(bundledAssets.first);
          await _voicePlayer.seek(Duration.zero);
          if (needsSpeedChange) {
            try {
              await _voicePlayer.setSpeed(playbackSpeed);
            } catch (_) {}
          }
          if (generation != _speechGeneration) return;
          unawaited(_voicePlayer.play());
          return;
        }
        for (final asset in bundledAssets) {
          if (generation != _speechGeneration) return;
          await _voicePlayer.stop();
          if (generation != _speechGeneration) return;
          await _voicePlayer.setAsset(asset);
          await _voicePlayer.seek(Duration.zero);
          if (needsSpeedChange) {
            try {
              await _voicePlayer.setSpeed(playbackSpeed);
            } catch (_) {}
          }
          if (generation != _speechGeneration) return;
          final completedFuture = _voicePlayer.processingStateStream
              .firstWhere(
                (state) =>
                    state == ProcessingState.completed ||
                    state == ProcessingState.idle,
              )
              .timeout(
                const Duration(seconds: 6),
                onTimeout: () => ProcessingState.completed,
              );
          unawaited(_voicePlayer.play());
          await completedFuture;
        }
        await _voicePlayer.stop();
        return;
      } catch (e, st) {
        debugPrint('AudioService _voicePlayer error: $e\n$st');
      }
    }

    if (generation != _speechGeneration) return;
    final normalized = normalizeToVietnamese(trimmed);
    if (normalized.isEmpty) return;
    if (!_isTtsInitialized) {
      await _initTts();
    }
    if (generation != _speechGeneration) return;
    if (kIsWeb && !_hasFemaleVietnameseVoice) {
      debugPrint(
        'AudioService skipped FlutterTts fallback on Web (no female vi-VN voice): $normalized',
      );
      return;
    }
    try {
      await _flutterTts.setSpeechRate(speechRate);
      await _flutterTts.speak(normalized);
    } catch (e) {
      debugPrint('AudioService _flutterTts error: $e');
    }
  }

  Future<void> _stopVoicePlayback() async {
    await Future.wait<void>([
      _voicePlayer.stop().catchError((_) {}),
      _flutterTts.stop().catchError((_) {}),
    ]);
  }

  Future<void> playBeadClick() async {
    // Phản hồi rung nhẹ xúc giác ngay lập tức khi gảy ngón tay
    await HapticFeedback.lightImpact();
  }

  Future<void> _prepareFeedbackAssets() async {
    await Future.wait<void>([
      _loadSoundAsset(
        _successPlayer,
        successSoundAssetPath,
      ),
      _loadSoundAsset(
        _incorrectPlayer,
        incorrectSoundAssetPath,
      ),
    ]);
  }

  Future<void> _loadSoundAsset(AudioPlayer player, String assetPath) async {
    try {
      await player.setAsset(assetPath);
    } catch (_) {}
  }

  Future<bool> _playSoundEffect(AudioPlayer player) async {
    final generation = ++_feedbackGeneration;
    _speechGeneration++;
    try {
      // 1. Dừng và tua về 0 (pause & seek to 0) cho tất cả các audio instance để tránh chồng tiếng
      await Future.wait<void>([
        _successPlayer.stop(),
        _incorrectPlayer.stop(),
        _voicePlayer.stop(),
        _flutterTts.stop(),
      ]);
      await Future.wait<void>([
        _successPlayer.seek(Duration.zero),
        _incorrectPlayer.seek(Duration.zero),
      ]);

      await _feedbackAssetsReady;
      if (generation != _feedbackGeneration) return false;
      unawaited(player.play());
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> playCorrectAnswerSound() async {
    unawaited(HapticFeedback.mediumImpact());
    return _playSoundEffect(_successPlayer);
  }

  Future<void> playIncorrectAnswerSound() async {
    unawaited(HapticFeedback.selectionClick());
    await _playSoundEffect(_incorrectPlayer);
  }

  Future<void> stopFeedback() async {
    _feedbackGeneration++;
    _speechGeneration++;
    await Future.wait<void>([
      _successPlayer.stop(),
      _incorrectPlayer.stop(),
      _voicePlayer.stop(),
      _flutterTts.stop(),
    ]);
    await Future.wait<void>([
      _successPlayer.seek(Duration.zero),
      _incorrectPlayer.seek(Duration.zero),
    ]);
  }

  /// Lời khen ngợi sinh động khi bé làm chính xác
  Future<void> playSuccessFeedback([String? customPraise]) async {
    await stopFeedback();
    await HapticFeedback.mediumImpact();
    const praises = [
      'Hoan hô bé! Bé làm hoàn toàn chính xác! Bé giỏi quá!',
      'Tuyệt vời quá! Bé tính rất nhanh và chuẩn xác!',
      'Xuất sắc! Bé nhớ bài và dùng ngón tay rất siêu!',
      'Chúc mừng bé! Bé đã tính đúng rồi nhé!',
    ];
    final praise = customPraise ?? praises[Random().nextInt(praises.length)];
    await speak(praise);
  }

  /// Lời động viên và đọc hướng dẫn cụ thể khi bé làm sai
  Future<void> playEncouragementFeedback([String? explanation]) async {
    await stopFeedback();
    await HapticFeedback.selectionClick();
    if (explanation != null && explanation.trim().isNotEmpty) {
      await speak('Bé đừng buồn nhé! Cùng nghe hướng dẫn nào: $explanation');
    } else {
      await speak(
          'Bé đừng buồn nhé! Cùng xem hướng dẫn để làm lại cho đúng nào!');
    }
  }
}
