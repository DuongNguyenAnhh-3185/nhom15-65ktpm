import 'dart:async';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../injection_container.dart';
import '../../domain/usecases/vietnamese_number_extractor.dart';

enum VoiceMicState {
  idle,
  listening,
  processing,
  hintShown,
  unavailable,
  error,
}

class VoiceAnswerMicButton extends StatefulWidget {
  final Function(int number, String rawSpeech) onAnswerDetected;
  final Function(String speechOrReason)? onHintRequested;
  final Function(String statusMessage)? onStatusChanged;
  final Function(String errorMessage)? onError;

  const VoiceAnswerMicButton({
    super.key,
    required this.onAnswerDetected,
    this.onHintRequested,
    this.onStatusChanged,
    this.onError,
  });

  @override
  State<VoiceAnswerMicButton> createState() => _VoiceAnswerMicButtonState();
}

/// Alias cho VoiceAnswerMicButton theo đặc tả 7.7
typedef AiMicButton = VoiceAnswerMicButton;

class _VoiceAnswerMicButtonState extends State<VoiceAnswerMicButton>
    with SingleTickerProviderStateMixin {
  static const String _localeId = 'vi-VN';

  late stt.SpeechToText _speech;
  VoiceMicState _state = VoiceMicState.idle;
  String _recognizedWords = '';
  bool _hasHandledCurrentSession = false;
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    if (_state == VoiceMicState.listening && _speech.isListening) {
      unawaited(_speech.cancel());
    }
    if (_speech.errorListener == _onSpeechError) {
      _speech.errorListener = null;
    }
    if (_speech.statusListener == _onSpeechStatus) {
      _speech.statusListener = null;
    }
    _animController.dispose();
    super.dispose();
  }

  void _setState(VoiceMicState newState) {
    if (mounted) {
      setState(() => _state = newState);
    }
  }

  AudioService? _getAudioService() {
    try {
      if (sl.isRegistered<AudioService>()) {
        return sl<AudioService>();
      }
    } catch (_) {}
    return null;
  }

  void _onSpeechError(SpeechRecognitionError val) {
    if (!mounted) return;
    if (_hasHandledCurrentSession) return;
    _setState(VoiceMicState.error);
    widget.onStatusChanged?.call('Lỗi nhận diện giọng nói: ${val.errorMsg}');
    widget.onError?.call(val.errorMsg);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _state == VoiceMicState.error) {
        _setState(VoiceMicState.idle);
      }
    });
  }

  void _onSpeechStatus(String val) {
    if (!mounted) return;
    if (val == stt.SpeechToText.doneStatus) {
      if (_state == VoiceMicState.listening && !_hasHandledCurrentSession) {
        // Chờ ngắn để finalResult (nếu đến ngay sau status done) được ưu tiên.
        Future.delayed(const Duration(milliseconds: 250), () {
          if (!mounted ||
              _hasHandledCurrentSession ||
              _state != VoiceMicState.listening) {
            return;
          }
          if (_recognizedWords.trim().isNotEmpty) {
            _handleFinalTranscript(_recognizedWords);
          } else {
            _setState(VoiceMicState.idle);
            widget.onStatusChanged?.call('Chưa nghe rõ giọng bé, thử lại nhé!');
          }
        });
      }
    }
  }

  void _triggerHint(String rawSpeech) {
    _hasHandledCurrentSession = true;
    _setState(VoiceMicState.hintShown);

    // Tránh cắt tiếng lẫn nhau khi màn hình cha tự phát câu hướng dẫn chi tiết.
    if (widget.onHintRequested != null) {
      widget.onHintRequested!(rawSpeech);
    } else {
      _getAudioService()?.speak('Không sao đâu bé nhé, cùng xem gợi ý nào!');
    }

    widget.onStatusChanged
        ?.call('Đừng lo bé nhé! Xem gợi ý thị phạm nào! 💡');

    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted && _state == VoiceMicState.hintShown) {
        _setState(VoiceMicState.idle);
      }
    });
  }

  void _handleFinalTranscript(String rawSpeech) {
    if (_hasHandledCurrentSession) return;
    final trimmed = rawSpeech.trim();
    if (trimmed.isEmpty) {
      _hasHandledCurrentSession = true;
      _setState(VoiceMicState.idle);
      widget.onStatusChanged?.call('Chưa nghe rõ giọng bé, thử lại nhé!');
      return;
    }

    final extraction = VietnameseNumberExtractor.extract(trimmed);

    // 1. Nếu bé nói "con không biết", "chịu", "khó quá", "bỏ qua" -> Kích hoạt gợi ý
    if (extraction.isUnknown) {
      _triggerHint(trimmed);
      return;
    }

    // 2. Nếu trích xuất được số đáp án 0-99
    if (extraction.isNumber && extraction.value != null) {
      _hasHandledCurrentSession = true;
      _setState(VoiceMicState.processing);
      widget.onStatusChanged?.call('Đã nhận diện: ${extraction.value}');
      widget.onAnswerDetected(extraction.value!, trimmed);
      _setState(VoiceMicState.idle);
      return;
    }

    // 3. Không tìm thấy số hợp lệ trong phạm vi 0-99
    _hasHandledCurrentSession = true;
    _setState(VoiceMicState.idle);
    widget.onStatusChanged
        ?.call('Không tìm thấy số 0–99 trong câu: "$trimmed"');
  }

  Future<void> _toggleListening() async {
    if (_state == VoiceMicState.listening || _speech.isListening) {
      await _speech.stop();
      if (!mounted) return;
      if (!_hasHandledCurrentSession && _recognizedWords.trim().isNotEmpty) {
        _handleFinalTranscript(_recognizedWords);
      } else if (_state == VoiceMicState.listening) {
        _setState(VoiceMicState.idle);
        widget.onStatusChanged?.call('Đã dừng nghe.');
      }
      return;
    }

    bool available = false;
    try {
      available = await _speech.initialize(
        onError: _onSpeechError,
        onStatus: _onSpeechStatus,
      );
      if (available) {
        // SpeechToText là singleton: initialize() bỏ qua cập nhật listener khi đã init trước đó.
        _speech.errorListener = _onSpeechError;
        _speech.statusListener = _onSpeechStatus;
      }
    } catch (_) {
      available = false;
    }

    if (!mounted) return;

    if (!available) {
      // Fallback khi trình duyệt / máy ảo không có quyền hoặc không hỗ trợ Speech API
      _showVoiceSimulationDialog();
      return;
    }

    if (_speech.isListening) {
      await _speech.stop();
    }

    _hasHandledCurrentSession = false;
    _recognizedWords = '';
    _setState(VoiceMicState.listening);
    widget.onStatusChanged?.call('Đang lắng nghe bé nói...');

    try {
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          // Chuẩn BCP-47 'vi-VN' chạy đúng trên cả Web Chrome lẫn Android/iOS.
          localeId: _localeId,
          partialResults: true,
          cancelOnError: false,
          listenFor: const Duration(seconds: 10),
          pauseFor: const Duration(seconds: 3),
        ),
        onResult: (result) {
          if (!mounted) return;
          if (_state != VoiceMicState.listening || _hasHandledCurrentSession) {
            return;
          }
          _recognizedWords = result.recognizedWords;
          widget.onStatusChanged?.call('Bé vừa nói: "$_recognizedWords"');

          // Chỉ nhận câu từ chối ngay khi nghe rõ cụm không mơ hồ (tránh khớp sớm "con không" -> 0).
          final extraction =
              VietnameseNumberExtractor.extract(_recognizedWords);
          if (extraction.isUnknown) {
            unawaited(_speech.stop());
            _triggerHint(_recognizedWords);
            return;
          }

          // Chờ kết quả cuối (finalResult) để tránh chốt sớm khi bé đang đọc "hai mươi lăm" -> "hai".
          if (result.finalResult) {
            unawaited(_speech.stop());
            _handleFinalTranscript(_recognizedWords);
          }
        },
      );
    } catch (_) {
      if (!mounted) return;
      _setState(VoiceMicState.idle);
      _showVoiceSimulationDialog();
    }
  }

  /// Hộp thoại mô phỏng phát ngôn trực quan giúp test nhanh trên Desktop/Web/Android Emulator
  void _showVoiceSimulationDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return _VoiceSimulationDialog(
          onSubmit: (text) {
            final extraction = VietnameseNumberExtractor.extract(text);

            if (extraction.isUnknown) {
              _triggerHint(text);
            } else if (extraction.isNumber && extraction.value != null) {
              widget.onStatusChanged?.call('Đã nhận diện: ${extraction.value}');
              widget.onAnswerDetected(extraction.value!, text);
            } else {
              _setState(VoiceMicState.idle);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Không tìm thấy số 0-99 trong câu: "$text"'),
                    backgroundColor: AppColors.warning,
                  ),
                );
              }
            }
          },
        );
      },
    );
  }

  Color _getButtonColor() {
    switch (_state) {
      case VoiceMicState.listening:
        return AppColors.error;
      case VoiceMicState.processing:
        return AppColors.secondary;
      case VoiceMicState.hintShown:
        return AppColors.accentOrange;
      case VoiceMicState.unavailable:
        return Colors.blueGrey;
      case VoiceMicState.error:
        return Colors.red.shade700;
      case VoiceMicState.idle:
        return AppColors.primary;
    }
  }

  IconData _getIcon() {
    switch (_state) {
      case VoiceMicState.listening:
        return Icons.mic_rounded;
      case VoiceMicState.processing:
        return Icons.hourglass_top_rounded;
      case VoiceMicState.hintShown:
        return Icons.lightbulb;
      case VoiceMicState.unavailable:
        return Icons.mic_off_rounded;
      case VoiceMicState.error:
        return Icons.error_outline_rounded;
      case VoiceMicState.idle:
        return Icons.mic_none_rounded;
    }
  }

  String _getStatusText() {
    switch (_state) {
      case VoiceMicState.listening:
        return 'Đang nghe...';
      case VoiceMicState.hintShown:
        return '💡 Gợi ý!';
      case VoiceMicState.processing:
        return 'Đang xử lý...';
      case VoiceMicState.unavailable:
        return 'Chưa có quyền mic';
      case VoiceMicState.error:
        return 'Thử lại';
      case VoiceMicState.idle:
        return 'Bấm để nói';
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getButtonColor();
    final icon = _getIcon();

    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        final scale = _state == VoiceMicState.listening
            ? 1.0 + (_animController.value * 0.14)
            : 1.0;

        return Transform.scale(
          scale: scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: _toggleListening,
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(
                            alpha: _state == VoiceMicState.listening
                                ? 0.45
                                : 0.25),
                        blurRadius: _state == VoiceMicState.listening ? 22 : 10,
                        spreadRadius: _state == VoiceMicState.listening ? 5 : 1,
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: 38,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _getStatusText(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VoiceSimulationDialog extends StatefulWidget {
  final ValueChanged<String> onSubmit;

  const _VoiceSimulationDialog({required this.onSubmit});

  @override
  State<_VoiceSimulationDialog> createState() => _VoiceSimulationDialogState();
}

class _VoiceSimulationDialogState extends State<_VoiceSimulationDialog> {
  final TextEditingController _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Widget _quickPhraseChip(String phrase) {
    return ActionChip(
      label: Text(phrase, style: const TextStyle(fontSize: 12)),
      onPressed: () => _textController.text = phrase,
      backgroundColor: AppColors.cardBg,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Text('🎙️ ', style: TextStyle(fontSize: 26)),
          Expanded(
            child: Text(
              'Nói đáp án (Mô phỏng AI)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bé hãy đọc hoặc nhập đáp án vào đây nhé:',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _textController,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Ví dụ: "dạ bằng 25 ạ" hoặc "con không biết"',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _quickPhraseChip('dạ bằng năm'),
              _quickPhraseChip('mười lăm ạ'),
              _quickPhraseChip('hai nhăm'),
              _quickPhraseChip('hai mươi mốt'),
              _quickPhraseChip('hăm mốt'),
              _quickPhraseChip('con không biết'),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () {
            final text = _textController.text.trim();
            Navigator.pop(context);
            widget.onSubmit(text);
          },
          child: const Text('Xác nhận'),
        ),
      ],
    );
  }
}
