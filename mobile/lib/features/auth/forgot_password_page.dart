import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/core/widgets/support_header_button.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _sent = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail.trim();
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter the email for your Lens account.');
      return;
    }
    if (!LensConfig.useNetwork) {
      setState(() => _error = 'Password reset needs network.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final payload = await ApiClient().postJson('/app/auth/forgot-password', {
        'email': email,
      });
      if (!mounted) {
        return;
      }
      setState(() {
        _sent = true;
        _info =
            payload['message']?.toString() ??
            'If that email is registered, a reset code is on its way.';
        final debug = payload['debug_code']?.toString();
        if (debug != null && debug.isNotEmpty) {
          _code.text = debug;
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    final code = _code.text.trim();
    final password = _password.text;
    final confirm = _confirm.text;

    if (code.length != 6) {
      setState(() => _error = 'Enter the 6-digit code from your email.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters.');
      return;
    }
    if (password != confirm) {
      setState(() => _error = 'Password confirmation does not match.');
      return;
    }
    if (!LensConfig.useNetwork) {
      setState(() => _error = 'Password reset needs network.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final payload = await ApiClient().postJson('/app/auth/reset-password', {
        'email': email,
        'code': code,
        'password': password,
        'password_confirmation': confirm,
      });
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            payload['message']?.toString() ??
                'Password updated. You can sign in now.',
          ),
          backgroundColor: const Color(0xFF1A1B1F),
        ),
      );
      Navigator.of(context).pop(email);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.toString().replaceFirst('ApiException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: LensColors.cream,
                      size: 32,
                    ),
                  ),
                  const Expanded(child: Center(child: BrandHeader(height: 36))),
                  const SupportHeaderButton(reserveSpace: true),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                children: [
                  const Text(
                    'Reset password',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _sent
                        ? 'Enter the code we emailed you, then choose a new password.'
                        : 'We will email a 6-digit code so you can set a new password.',
                    style: const TextStyle(
                      color: Color(0xFF8E8B84),
                      fontSize: 14.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _field(
                    _email,
                    'Email',
                    Icons.mail_outline_rounded,
                    keyboard: TextInputType.emailAddress,
                    enabled: !_sent || !_busy,
                  ),
                  if (_sent) ...[
                    const SizedBox(height: 12),
                    _field(
                      _code,
                      '6-digit code',
                      Icons.pin_outlined,
                      keyboard: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _field(
                      _password,
                      'New password',
                      Icons.lock_outline_rounded,
                      secret: _hidePassword,
                      suffix: IconButton(
                        onPressed: () =>
                            setState(() => _hidePassword = !_hidePassword),
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: const Color(0xFF8E8B84),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _field(
                      _confirm,
                      'Confirm password',
                      Icons.lock_outline_rounded,
                      secret: _hidePassword,
                    ),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _info!,
                      style: const TextStyle(
                        color: Color(0xFF4ADE80),
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: Color(0xFFFF6B6B),
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 54,
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : (_sent ? _reset : _sendCode),
                      style: FilledButton.styleFrom(
                        backgroundColor: LensColors.primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: LensColors.primary.withValues(
                          alpha: 0.5,
                        ),
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _sent ? 'Update password' : 'Send reset code',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                  if (_sent) ...[
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _busy ? null : _sendCode,
                      child: const Text(
                        'Resend code',
                        style: TextStyle(
                          color: Color(0xFF8E8B84),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint,
    IconData icon, {
    bool secret = false,
    bool enabled = true,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: secret,
      enabled: enabled,
      keyboardType: keyboard,
      inputFormatters: inputFormatters,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: Color(0xFF8E8B84),
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: Icon(icon, color: const Color(0xFF8E8B84)),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xE6121214),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: Color(0xFF2A2A2E)),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: Color(0xFF2A2A2E)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: const BorderSide(color: LensColors.primary),
        ),
      ),
    );
  }
}
