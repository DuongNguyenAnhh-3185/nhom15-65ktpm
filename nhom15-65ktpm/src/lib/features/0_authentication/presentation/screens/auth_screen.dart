import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:soroban_kids_app/core/constants/app_colors.dart';
import 'package:soroban_kids_app/core/services/auth_service.dart';
import 'package:soroban_kids_app/injection_container.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final RegExp _emailPattern =
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$', caseSensitive: false);
  static final RegExp _passwordPattern =
      RegExp(r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[^A-Za-z\d\s])\S{8,}$');

  static const Color _bgDesktop = Color(0xFFF6F7F9);
  static const Color _pawCircleBg = Color(0xFFFFF1EE);
  static const Color _titleColor = Color(0xFF1E293B);
  static const Color _subtitleColor = Color(0xFF64748B);
  static const Color _borderColor = Color(0xFFCBD5E1);
  static const Color _hoverOrange = Color(0xFFD44B28);

  final _formKey = GlobalKey<FormState>();
  final _parentNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final AuthService _authService = sl<AuthService>();

  bool _isRegistering = false;
  bool _isSubmitting = false;
  bool _isGoogleSubmitting = false;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  String? _submitError;

  @override
  void dispose() {
    _parentNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateParentName(String? value) {
    if ((value?.trim() ?? '').isEmpty) return 'Vui lòng nhập họ và tên.';
    return null;
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Vui lòng nhập email.';
    if (!_emailPattern.hasMatch(email)) {
      return 'Email chưa đúng định dạng.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Vui lòng nhập mật khẩu.';
    if (_isRegistering && !_passwordPattern.hasMatch(password)) {
      return 'Mật khẩu chưa đáp ứng đủ các điều kiện bên dưới.';
    }
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (!_isRegistering) return null;
    if (value == null || value.isEmpty) return 'Vui lòng nhập lại mật khẩu.';
    if (value != _passwordController.text) {
      return 'Mật khẩu nhập lại chưa khớp.';
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      final email = _emailController.text.trim().toLowerCase();
      if (_isRegistering) {
        await _authService.register(
          parentName: _parentNameController.text,
          email: email,
          password: _passwordController.text,
        );
      } else {
        await _authService.signIn(
          email: email,
          password: _passwordController.text,
        );
      }
      // AuthGate listens to Supabase Auth and opens HomeScreen automatically.
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _submitError = _friendlyAuthError(error));
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitError = 'Có lỗi xảy ra. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isGoogleSubmitting = true;
      _submitError = null;
    });

    try {
      await _authService.signInWithGoogle();
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _submitError = _friendlyAuthError(error));
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _submitError = 'Không thể đăng nhập bằng Google. Vui lòng thử lại.',
      );
    } finally {
      if (mounted) setState(() => _isGoogleSubmitting = false);
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final resetController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final dialogFormKey = GlobalKey<FormState>();

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        var sending = false;
        String? dialogError;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Khôi phục mật khẩu',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: _titleColor,
              ),
            ),
            content: Form(
              key: dialogFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Nhập email đã đăng ký, chúng tôi sẽ gửi liên kết đặt lại mật khẩu.',
                    style: TextStyle(color: _subtitleColor, fontSize: 14),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: resetController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDecoration(
                      labelText: 'Email',
                      hintText: 'name@example.com',
                      prefixIcon: Icons.email_outlined,
                    ),
                    validator: _validateEmail,
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: sending
                    ? null
                    : () => Navigator.of(dialogContext).pop(false),
                child: const Text(
                  'Hủy',
                  style: TextStyle(color: _subtitleColor),
                ),
              ),
              FilledButton(
                onPressed: sending
                    ? null
                    : () async {
                        if (!dialogFormKey.currentState!.validate()) return;
                        setDialogState(() {
                          sending = true;
                          dialogError = null;
                        });
                        try {
                          await _authService
                              .sendPasswordResetEmail(resetController.text);
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(true);
                          }
                        } on AuthException catch (error) {
                          setDialogState(() {
                            sending = false;
                            dialogError = _friendlyAuthError(error);
                          });
                        } catch (_) {
                          setDialogState(() {
                            sending = false;
                            dialogError =
                                'Không thể gửi email lúc này. Vui lòng thử lại.';
                          });
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Gửi liên kết'),
              ),
            ],
          ),
        );
      },
    );

    resetController.dispose();
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đã gửi hướng dẫn đặt lại mật khẩu. Vui lòng kiểm tra hộp thư của bạn.',
          ),
        ),
      );
    }
  }

  void _showLegalDialog(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: _titleColor,
          ),
        ),
        content: Text(
          body,
          style: const TextStyle(color: _subtitleColor, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text(
              'Đã hiểu',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _friendlyAuthError(AuthException error) {
    final msg = error.message.toLowerCase();
    if (msg.contains('already registered') || msg.contains('already exists')) {
      return 'Email này đã có tài khoản. Hãy đăng nhập.';
    }
    if (msg.contains('invalid login credentials')) {
      return 'Email hoặc mật khẩu chưa chính xác.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Email chưa được xác nhận. Hãy kiểm tra hộp thư hoặc tắt Confirm Email trong Supabase Dashboard.';
    }
    if (msg.contains('password should be at least')) {
      return 'Mật khẩu chưa đủ mạnh. Hãy dùng ít nhất 8 ký tự.';
    }
    if (msg.contains('rate limit') || msg.contains('too many requests')) {
      return 'Bạn thử quá nhiều lần. Hãy đợi một lúc rồi thử lại.';
    }
    if (msg.contains('network') || msg.contains('socket')) {
      return 'Không có kết nối mạng. Hãy kiểm tra Internet rồi thử lại.';
    }
    return error.message.isNotEmpty
        ? error.message
        : 'Không thể xác thực tài khoản. Vui lòng thử lại.';
  }

  void _toggleMode() {
    setState(() {
      _isRegistering = !_isRegistering;
      _submitError = null;
      _hidePassword = true;
      _hideConfirmPassword = true;
      _parentNameController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
    _formKey.currentState?.reset();
  }

  InputDecoration _inputDecoration({
    required String labelText,
    String? hintText,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    final baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: _borderColor, width: 1),
    );
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
      labelStyle: const TextStyle(color: _subtitleColor),
      floatingLabelStyle: const TextStyle(
        color: AppColors.primary,
        fontWeight: FontWeight.w600,
      ),
      prefixIcon: Icon(prefixIcon, color: _subtitleColor),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      constraints: const BoxConstraints(minHeight: 52),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: baseBorder,
      enabledBorder: baseBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobileLayout = screenWidth < 650;
    final busy = _isSubmitting || _isGoogleSubmitting;

    final formContent = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: _pawCircleBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.pets_rounded,
                color: AppColors.primary,
                size: 36,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _isRegistering ? 'Tạo tài khoản phụ huynh' : 'Đăng nhập',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: _titleColor,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            _isRegistering
                ? 'Lưu hồ sơ và tiến độ học của bé trên đám mây.'
                : 'Đăng nhập để tiếp tục hành trình học toán.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _subtitleColor,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          SizedBox(height: _isRegistering ? 26 : 24),
          if (_isRegistering) ...[
            TextFormField(
              controller: _parentNameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: _inputDecoration(
                labelText: 'Họ và tên',
                hintText: 'Nguyễn Văn A',
                prefixIcon: Icons.person_outline,
              ),
              validator: _validateParentName,
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            decoration: _inputDecoration(
              labelText: 'Email',
              hintText: 'name@example.com',
              prefixIcon: Icons.email_outlined,
            ),
            validator: _validateEmail,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _passwordController,
            obscureText: _hidePassword,
            textInputAction:
                _isRegistering ? TextInputAction.next : TextInputAction.done,
            autofillHints: _isRegistering
                ? const [AutofillHints.newPassword]
                : const [AutofillHints.password],
            onChanged: _isRegistering ? (_) => setState(() {}) : null,
            decoration: _inputDecoration(
              labelText: 'Mật khẩu',
              prefixIcon: Icons.lock_outline,
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: _subtitleColor,
                ),
              ),
            ),
            validator: _validatePassword,
            onFieldSubmitted: (_) {
              if (!_isRegistering) _submit();
            },
          ),
          if (!_isRegistering) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: busy ? null : _showForgotPasswordDialog,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Quên mật khẩu?',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
          if (_isRegistering) ...[
            const SizedBox(height: 10),
            _PasswordChecklist(password: _passwordController.text),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: _hideConfirmPassword,
              textInputAction: TextInputAction.done,
              decoration: _inputDecoration(
                labelText: 'Nhập lại mật khẩu',
                prefixIcon: Icons.lock_reset_outlined,
                suffixIcon: IconButton(
                  tooltip: _hideConfirmPassword
                      ? 'Hiện mật khẩu'
                      : 'Ẩn mật khẩu',
                  onPressed: () => setState(
                    () => _hideConfirmPassword = !_hideConfirmPassword,
                  ),
                  icon: Icon(
                    _hideConfirmPassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: _subtitleColor,
                  ),
                ),
              ),
              validator: _validateConfirmation,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
          if (_submitError != null) ...[
            const SizedBox(height: 14),
            Text(
              _submitError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (_isRegistering) ...[
            const SizedBox(height: 16),
            _TermsNotice(
              onTapTerms: () => _showLegalDialog(
                'Điều khoản dịch vụ',
                'Ứng dụng hỗ trợ phụ huynh và trẻ em luyện toán ngón tay Finger Math. '
                    'Phụ huynh chịu trách nhiệm quản lý tài khoản và dữ liệu học tập của bé.',
              ),
              onTapPrivacy: () => _showLegalDialog(
                'Chính sách bảo mật',
                'Hồ sơ và tiến độ học của bé được lưu trữ an toàn trên đám mây, '
                    'chỉ phục vụ việc đồng bộ giữa các thiết bị của phụ huynh.',
              ),
            ),
          ],
          SizedBox(height: _isRegistering ? 14 : 18),
          FilledButton(
            onPressed: busy ? null : _submit,
            style: ButtonStyle(
              backgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.disabled)) {
                  return AppColors.primary.withValues(alpha: 0.6);
                }
                if (states.contains(WidgetState.hovered)) {
                  return _hoverOrange;
                }
                return AppColors.primary;
              }),
              foregroundColor: WidgetStateProperty.all(Colors.white),
              minimumSize: WidgetStateProperty.all(const Size.fromHeight(52)),
              shape: WidgetStateProperty.all(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              textStyle: WidgetStateProperty.all(
                const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(_isRegistering ? 'ĐĂNG KÝ' : 'ĐĂNG NHẬP'),
          ),
          const SizedBox(height: 16),
          const _OrDivider(),
          const SizedBox(height: 16),
          _GoogleSignInButton(
            label: _isRegistering
                ? 'Đăng ký nhanh với Google'
                : 'Tiếp tục với Google',
            isLoading: _isGoogleSubmitting,
            onPressed: busy ? null : _signInWithGoogle,
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton(
              onPressed: busy ? null : _toggleMode,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _isRegistering
                          ? 'Đã có tài khoản? '
                          : 'Chưa có tài khoản? ',
                      style: const TextStyle(
                        color: _subtitleColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextSpan(
                      text: _isRegistering ? 'Đăng nhập' : 'Đăng ký',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: isMobileLayout ? Colors.white : _bgDesktop,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobileLayout ? 24 : 20,
              vertical: 24,
            ),
            child: isMobileLayout
                ? formContent
                : ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: _isRegistering ? 460 : 440,
                    ),
                    child: Card(
                      elevation: 2,
                      shadowColor: Colors.black.withValues(alpha: 0.08),
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 30,
                        ),
                        child: formContent,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _PasswordChecklist extends StatelessWidget {
  const _PasswordChecklist({required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final hasMinLength = password.length >= 8;
    final hasLetterAndDigit =
        RegExp(r'(?=.*[A-Za-z])(?=.*\d)').hasMatch(password);
    final hasSpecialChar = RegExp(r'[^A-Za-z\d\s]').hasMatch(password);
    final hasNoSpaces =
        password.isNotEmpty && !password.contains(RegExp(r'\s'));

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _ChecklistItem(
                label: 'Ít nhất 8 ký tự',
                met: hasMinLength,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChecklistItem(
                label: 'Có chữ cái & số',
                met: hasLetterAndDigit,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _ChecklistItem(
                label: 'Có ký tự đặc biệt',
                met: hasSpecialChar,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ChecklistItem(
                label: 'Không khoảng trắng',
                met: hasNoSpaces,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChecklistItem extends StatelessWidget {
  const _ChecklistItem({required this.label, required this.met});

  final String label;
  final bool met;

  static const Color _metColor = Color(0xFF16A34A);
  static const Color _unmetColor = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    final color = met ? _metColor : _unmetColor;
    return Row(
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 15,
          color: color,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: Color(0xFFE2E8F0), thickness: 1)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Hoặc',
            style: TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: Color(0xFFE2E8F0), thickness: 1)),
      ],
    );
  }
}

class _GoogleSignInButton extends StatelessWidget {
  const _GoogleSignInButton({
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1E293B),
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Color(0xFFCBD5E1), width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const _GoogleLogoBadge(),
                const SizedBox(width: 10),
                Text(label),
              ],
            ),
    );
  }
}

class _GoogleLogoBadge extends StatelessWidget {
  const _GoogleLogoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        color: Colors.white,
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w900,
          color: Color(0xFF4285F4),
          height: 1,
        ),
      ),
    );
  }
}

class _TermsNotice extends StatelessWidget {
  const _TermsNotice({
    required this.onTapTerms,
    required this.onTapPrivacy,
  });

  final VoidCallback onTapTerms;
  final VoidCallback onTapPrivacy;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        style: const TextStyle(
          color: Color(0xFF64748B),
          fontSize: 12,
          height: 1.45,
        ),
        children: [
          const TextSpan(text: 'Bằng việc đăng ký, bạn đồng ý với '),
          TextSpan(
            text: 'Điều khoản dịch vụ',
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
            recognizer: TapGestureRecognizer()..onTap = onTapTerms,
          ),
          const TextSpan(text: ' và '),
          TextSpan(
            text: 'Chính sách bảo mật',
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
            recognizer: TapGestureRecognizer()..onTap = onTapPrivacy,
          ),
          const TextSpan(text: ' của chúng tôi.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
