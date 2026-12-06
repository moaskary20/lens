import 'package:flutter/material.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/auth/forgot_password_page.dart';
import 'package:lens/features/auth/role_choice_page.dart';
import 'package:lens/features/auth/user_register_page.dart';
import 'package:lens/features/auth/vendor_register_page.dart';

class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    this.intendedRole = 'client',
    this.startInRegister = false,
    this.bootstrap = const {},
    this.onSuccess,
    this.onGuest,
  });

  final String intendedRole;
  final bool startInRegister;
  final Map<String, dynamic> bootstrap;
  final VoidCallback? onSuccess;
  final VoidCallback? onGuest;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  static const _asset = 'lib/assits/login.png';

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _register;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;
  late String _role;

  @override
  void initState() {
    super.initState();
    _role = widget.intendedRole == 'vendor' ? 'vendor' : 'client';
    _register = widget.startInRegister;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await SessionStore.instance.register(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          role: _role,
        );
      } else {
        await SessionStore.instance.login(
          email: _email.text,
          password: _password.text,
        );
      }
      widget.onSuccess?.call();
    } catch (error) {
      setState(
        () => _error = error
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('ApiException: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _soon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(LensLocalizations.text('$label is coming soon')),
        backgroundColor: const Color(0xFF1A1B1F),
      ),
    );
  }

  Future<void> _forgotPassword() async {
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ForgotPasswordPage(initialEmail: _email.text.trim()),
      ),
    );
    if (!mounted || email == null || email.isEmpty) {
      return;
    }
    setState(() {
      _register = false;
      _email.text = email;
      _password.clear();
      _error = null;
    });
  }

  Future<void> _joinAsGuest() async {
    if (_busy) {
      return;
    }
    await SessionStore.instance.signOut();
    if (!mounted) {
      return;
    }
    if (widget.onGuest != null) {
      widget.onGuest!();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  static bool _googleReady = false;

  Future<void> _ensureGoogle() async {
    if (_googleReady) {
      return;
    }
    await GoogleSignIn.instance.initialize(
      serverClientId: LensConfig.googleWebClientId,
    );
    _googleReady = true;
  }

  Future<void> _continueWithGoogle() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _ensureGoogle();
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw Exception(
          'Google did not return an ID token. Add the app SHA-1 in Firebase.',
        );
      }
      await SessionStore.instance.loginWithGoogle(
        idToken: idToken,
        role: _role,
      );
      widget.onSuccess?.call();
    } on GoogleSignInException catch (error) {
      if (!mounted || error.code == GoogleSignInExceptionCode.canceled) {
        return;
      }
      setState(() {
        _error = 'Google sign-in failed. Check Firebase SHA-1 and try again.';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('ApiException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _continueWithFacebook() async {
    if (_busy) {
      return;
    }
    if (!LensConfig.facebookLoginConfigured) {
      setState(() {
        _error =
            'Facebook login is not configured yet. Add FACEBOOK_APP_ID to the app build.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await FacebookAuth.instance.login(
        permissions: const ['email', 'public_profile'],
      );
      if (result.status == LoginStatus.cancelled) {
        return;
      }
      if (result.status != LoginStatus.success || result.accessToken == null) {
        throw Exception(
          result.message?.isNotEmpty == true
              ? result.message!
              : 'Facebook sign-in failed.',
        );
      }
      final token = result.accessToken!.tokenString;
      if (token.isEmpty) {
        throw Exception('Facebook did not return an access token.');
      }
      await SessionStore.instance.loginWithFacebook(
        accessToken: token,
        role: _role,
      );
      widget.onSuccess?.call();
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('ApiException: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openRoleChoice() async {
    final role = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) =>
            RoleChoicePage(initialRole: _role == 'vendor' ? 'vendor' : 'user'),
      ),
    );
    if (!mounted || role == null) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => role == 'vendor'
            ? VendorRegisterPage(
                bootstrap: widget.bootstrap,
                onSuccess: widget.onSuccess,
              )
            : UserRegisterPage(
                bootstrap: widget.bootstrap,
                onSuccess: widget.onSuccess,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          _asset,
          fit: BoxFit.cover,
          alignment: const Alignment(0.9, -0.15),
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) =>
              const ColoredBox(color: LensColors.charcoal),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x66000000), Color(0xB8000000), Color(0xF2000000)],
              stops: [0, 0.36, 0.62],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              colors: [Color(0x00000000), Color(0x99000000)],
            ),
          ),
        ),
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lens',
                  style: TextStyle(
                    color: LensColors.primary,
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 32),
                Text.rich(
                  TextSpan(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                    children: [
                      TextSpan(
                        text:
                            LensLocalizations.text(
                              _register ? 'Create your' : 'Welcome',
                            ) +
                            '\n',
                      ),
                      TextSpan(text: LensLocalizations.text('to ')),
                      const TextSpan(
                        text: 'Lens',
                        style: TextStyle(color: LensColors.primary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _register
                      ? LensLocalizations.text('Join as a client or vendor and start booking on Lens.')
                      : LensLocalizations.text('Sign in to book photographers, studios, models and more.'),
                  style: const TextStyle(
                    color: Color(0xFFC4BFB7),
                    fontSize: 14,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 24),
                if (_register) ...[
                  _field(_name, 'Full name', Icons.person_outline_rounded),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _roleChip(
                        'Join as client',
                        _role == 'client',
                        () => setState(() => _role = 'client'),
                      ),
                      const SizedBox(width: 10),
                      _roleChip(
                        'Join as vendor',
                        _role == 'vendor',
                        () => setState(() => _role = 'vendor'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                _field(
                  _email,
                  'Email',
                  Icons.mail_outline_rounded,
                  keyboard: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                _field(
                  _password,
                  'Password',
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
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFFF6B6B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _primaryButton(
                  label: _register ? 'Create an Account' : 'Sign In',
                  onPressed: _busy ? null : _submit,
                ),
                if (!_register) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _forgotPassword,
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(
                        LensLocalizations.text('Forgot password?'),
                        style: TextStyle(
                          color: Color(0xFFB8B3AB),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Divider(
                        color: Color(0xFF2A2A2E),
                        thickness: 0.7,
                        height: 1,
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        LensLocalizations.text('Or continue with'),
                        style: const TextStyle(
                          color: Color(0xFF8E8B84),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Divider(
                        color: Color(0xFF2A2A2E),
                        thickness: 0.7,
                        height: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _social(
                        icon: Icons.facebook_rounded,
                        label: 'Facebook',
                        onTap: _busy ? null : _continueWithFacebook,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _social(
                        icon: Icons.apple,
                        label: 'Apple',
                        onTap: _busy ? null : () => _soon('Apple sign in'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _social(
                        leading: const Text(
                          'G',
                          style: TextStyle(
                            color: Color(0xFF4285F4),
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                        label: 'Google',
                        onTap: _busy ? null : _continueWithGoogle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _secondaryButton(
                  label: _register ? 'Sign In' : 'Create an Account',
                  onPressed: () {
                    if (_register) {
                      setState(() {
                        _register = false;
                        _error = null;
                      });
                      return;
                    }
                    _openRoleChoice();
                  },
                ),
                if (!_register) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: _busy ? null : _joinAsGuest,
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(
                        LensLocalizations.text('Continue as a guest'),
                        style: TextStyle(
                          color: Color(0xFFB8B3AB),
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint,
    IconData icon, {
    bool secret = false,
    TextInputType? keyboard,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: secret,
      keyboardType: keyboard,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        hintText: LensLocalizations.text(hint),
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
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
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

  Widget _primaryButton({required String label, VoidCallback? onPressed}) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: LensColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: LensColors.primary.withValues(alpha: 0.5),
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
            : Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    LensLocalizations.text(label),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Icon(Icons.chevron_right_rounded, size: 26),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _secondaryButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: LensColors.primary,
          side: const BorderSide(color: Color(0xFF2A2A2E)),
          backgroundColor: const Color(0xE6121214),
          shape: const StadiumBorder(),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              LensLocalizations.text(label),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: Icon(Icons.chevron_right_rounded, size: 22),
            ),
          ],
        ),
      ),
    );
  }

  Widget _social({
    required String label,
    required VoidCallback? onTap,
    IconData? icon,
    Widget? leading,
  }) {
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFF2A2A2E)),
          backgroundColor: const Color(0xE6121214),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) Icon(icon, size: 18),
            ?leading,
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                LensLocalizations.text(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleChip(String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF1A120C) : const Color(0xE6121214),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? LensColors.primary : const Color(0xFF2A2A2E),
            ),
          ),
          child: Text(
            LensLocalizations.text(label),
            style: TextStyle(
              color: selected ? LensColors.primary : Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
