import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/app_password.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/egypt_phone.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/upload_progress_meter.dart';
import 'package:lens/features/auth/register_catalog.dart';
import 'package:lens/features/auth/register_scaffold.dart';

class UserRegisterPage extends StatefulWidget {
  const UserRegisterPage({
    super.key,
    required this.bootstrap,
    this.onSuccess,
    this.initialLocale,
  });

  final Map<String, dynamic> bootstrap;
  final VoidCallback? onSuccess;
  final String? initialLocale;

  @override
  State<UserRegisterPage> createState() => _UserRegisterPageState();
}

class _UserRegisterPageState extends State<UserRegisterPage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _phone = TextEditingController();
  late final RegisterCatalog _catalog;
  int _step = 0;
  bool _busy = false;
  bool _hidePassword = true;
  bool _emailVerified = false;
  String? _emailToken;
  Timer? _phoneCheckTimer;
  int _phoneCheckSeq = 0;
  bool _checkingPhone = false;
  bool _phoneAvailable = false;
  String _checkedPhone = '';
  String? _phoneError;
  String? _error;
  String? _cityId;
  String? _gender;
  String _locale = 'en';
  String _verifiedEmail = '';
  XFile? _avatar;
  double _submitProgress = 0;

  @override
  void initState() {
    super.initState();
    _catalog = RegisterCatalog.fromBootstrap(widget.bootstrap);
    _locale = widget.initialLocale ?? SessionStore.instance.locale;
    _email.addListener(_onEmailChanged);
    _phone.addListener(_onPhoneChanged);
  }

  void _onPhoneChanged() {
    final digits = EgyptPhone.digits(_phone.text);
    if (digits == _checkedPhone && (_phoneAvailable || _phoneError != null)) {
      return;
    }
    _phoneCheckTimer?.cancel();
    _phoneCheckSeq += 1;
    if (_checkingPhone ||
        _phoneAvailable ||
        _phoneError != null ||
        _checkedPhone.isNotEmpty) {
      setState(() {
        _checkingPhone = false;
        _phoneAvailable = false;
        _checkedPhone = '';
        _phoneError = null;
      });
    }
    if (!LensConfig.useNetwork || !EgyptPhone.isValid(digits, required: true)) {
      return;
    }
    final seq = _phoneCheckSeq;
    _phoneCheckTimer = Timer(const Duration(milliseconds: 300), () {
      _checkPhoneAvailability(digits, seq);
    });
  }

  Future<void> _checkPhoneAvailability(String digits, int seq) async {
    if (!mounted || seq != _phoneCheckSeq) {
      return;
    }
    setState(() => _checkingPhone = true);
    try {
      await SessionStore.instance.checkRegisterPhone(digits);
      if (!mounted || seq != _phoneCheckSeq) {
        return;
      }
      setState(() {
        _checkingPhone = false;
        _phoneAvailable = true;
        _checkedPhone = digits;
        _phoneError = null;
      });
    } on ApiException catch (error) {
      if (!mounted || seq != _phoneCheckSeq) {
        return;
      }
      if (error.statusCode == 422) {
        setState(() {
          _checkingPhone = false;
          _phoneAvailable = false;
          _checkedPhone = digits;
          _phoneError = error.message;
        });
        return;
      }
      setState(() => _checkingPhone = false);
    } catch (_) {
      if (mounted && seq == _phoneCheckSeq) {
        setState(() => _checkingPhone = false);
      }
    }
  }

  void _onEmailChanged() {
    final current = _email.text.trim().toLowerCase();
    if (_emailVerified && current != _verifiedEmail) {
      setState(() {
        _emailVerified = false;
        _emailToken = null;
        _verifiedEmail = '';
      });
    }
  }

  @override
  void dispose() {
    _phoneCheckTimer?.cancel();
    _email.removeListener(_onEmailChanged);
    _phone.removeListener(_onPhoneChanged);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() => _error = null);
    if (_step == 0) {
      if (_name.text.trim().isEmpty || _email.text.trim().isEmpty) {
        setState(() => _error = 'Enter your name, email, and password.');
        return;
      }
      final passwordError = AppPassword.validate(_password.text);
      if (passwordError != null) {
        setState(() => _error = passwordError);
        return;
      }
      if (_password.text != _confirm.text) {
        setState(() => _error = 'Passwords do not match.');
        return;
      }
      if (!_emailVerified || (_emailToken ?? '').isEmpty) {
        setState(() => _error = 'Verify your email before continuing.');
        return;
      }
      if (_gender != 'male' && _gender != 'female') {
        setState(() => _error = 'Choose man or woman.');
        return;
      }
      setState(() => _step = 1);
      return;
    }
    if (!EgyptPhone.isValid(_phone.text, required: true)) {
      setState(() => _error = EgyptPhone.message);
      return;
    }
    if (_phoneError != null &&
        _checkedPhone == EgyptPhone.digits(_phone.text)) {
      setState(() => _error = _phoneError);
      return;
    }
    if (_cityId == null || _cityId!.isEmpty) {
      setState(() => _error = 'Choose your governorate.');
      return;
    }
    if (_locale.trim().isEmpty) {
      setState(() => _error = 'Choose a language.');
      return;
    }
    if (_avatar == null) {
      setState(() => _error = 'Add a personal photo.');
      return;
    }
    setState(() {
      _busy = true;
      _submitProgress = 0;
    });
    try {
      final files = <http.MultipartFile>[];
      if (LensConfig.useNetwork) {
        files.add(
          await http.MultipartFile.fromPath(
            'avatar',
            _avatar!.path,
            filename: _avatar!.name,
          ),
        );
      }
      await SessionStore.instance.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        role: 'client',
        extra: {
          'phone': EgyptPhone.digits(_phone.text),
          'gender': _gender,
          'locale': _locale,
          'email_token': _emailToken,
          if (_cityId != null && int.tryParse(_cityId!) != null)
            'city_id': int.parse(_cityId!),
        },
        files: files,
        onProgress: files.isEmpty
            ? null
            : throttleUploadProgress((value) {
                if (mounted) {
                  setState(() => _submitProgress = value);
                }
              }),
      );
      if (widget.onSuccess != null) {
        widget.onSuccess!();
      } else if (mounted) {
        Navigator.of(context).pop();
      }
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

  Future<void> _pickAvatar() async {
    if (!LensConfig.useNetwork) {
      setState(() => _avatar = XFile('avatar.jpg'));
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) {
        return;
      }
      setState(() => _avatar = picked);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = LensLocalizations.text(
            'Could not open the photo library.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RegisterScaffold(
      title: _step == 0 ? 'Create your account' : 'Your profile',
      subtitle: _step == 0
          ? 'The same client fields used in the Lens admin panel.'
          : 'Phone, photo, governorate, and language appear on your user record.',
      step: _step,
      total: 2,
      busy: _busy,
      uploadProgress: _busy ? _submitProgress : null,
      error: _error,
      onBack: () {
        if (_step == 0) {
          Navigator.of(context).maybePop();
          return;
        }
        setState(() => _step = 0);
      },
      onContinue: _continue,
      child: _step == 0 ? _account() : _profile(),
    );
  }

  Widget _account() {
    return Column(
      children: [
        RegisterField(
          controller: _name,
          hint: 'Full name *',
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 12),
        RegisterGenderPicker(
          value: _gender,
          onChanged: (value) => setState(() => _gender = value),
        ),
        const SizedBox(height: 12),
        RegisterField(
          controller: _email,
          hint: 'Email *',
          icon: Icons.mail_outline_rounded,
          keyboard: TextInputType.emailAddress,
        ),
        const SizedBox(height: 12),
        RegisterEmailVerify(
          key: ValueKey(_verifiedEmail),
          email: _email,
          verified: _emailVerified,
          onStatus: (value) => setState(() => _error = value),
          onVerified: (token) => setState(() {
            _emailVerified = true;
            _emailToken = token;
            _verifiedEmail = _email.text.trim().toLowerCase();
            _error = null;
          }),
        ),
        const SizedBox(height: 12),
        RegisterField(
          controller: _password,
          hint: 'Password * (${AppPassword.hintDetail})',
          icon: Icons.lock_outline_rounded,
          secret: _hidePassword,
          suffix: IconButton(
            onPressed: () => setState(() => _hidePassword = !_hidePassword),
            icon: Icon(
              _hidePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: const Color(0xFF8E8B84),
            ),
          ),
        ),
        const SizedBox(height: 12),
        RegisterField(
          controller: _confirm,
          hint: 'Confirm password *',
          icon: Icons.lock_outline_rounded,
          secret: _hidePassword,
        ),
      ],
    );
  }

  Widget _profile() {
    final path = _avatar?.path ?? '';
    final hasFile = path.isNotEmpty && File(path).existsSync();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LensLocalizations.text('Personal photo *'),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: GestureDetector(
            key: const Key('client-register-avatar'),
            onTap: _pickAvatar,
            child: CircleAvatar(
              radius: 48,
              backgroundColor: const Color(0xFF24140E),
              backgroundImage: hasFile ? FileImage(File(path)) : null,
              child: hasFile
                  ? null
                  : Icon(
                      _avatar != null
                          ? Icons.check_rounded
                          : Icons.camera_alt_outlined,
                      color: LensColors.primary,
                      size: 28,
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            LensLocalizations.text(
              _avatar == null ? 'Tap to add your photo' : 'Personal photo',
            ),
            style: const TextStyle(color: Color(0xFF8E8B84)),
          ),
        ),
        const SizedBox(height: 16),
        RegisterField(
          controller: _phone,
          hint: 'Phone 010 / 011 / 012 / 015 *',
          icon: Icons.phone_outlined,
          keyboard: TextInputType.phone,
          digitsOnly: true,
          maxLength: 11,
          borderColor: _phoneError != null ? const Color(0xFFFF6B6B) : null,
          suffix: _checkingPhone
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : (_phoneError != null
                    ? const Icon(
                        Icons.error_outline_rounded,
                        color: Color(0xFFFF6B6B),
                      )
                    : (_phoneAvailable
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF7DDE92),
                            )
                          : null)),
        ),
        if (_phoneError != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              LensLocalizations.text(_phoneError!),
              key: const Key('register-phone-error'),
              style: const TextStyle(
                color: Color(0xFFFF6B6B),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        RegisterDropdown(
          value: _cityId,
          options: _catalog.cityChoices,
          hint: 'Governorate *',
          onChanged: (value) => setState(() => _cityId = value),
        ),
        const SizedBox(height: 16),
        Text(
          LensLocalizations.text('Language *'),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        RegisterChoiceChips(
          options: const [
            CatalogOption(id: 'en', label: 'English'),
            CatalogOption(id: 'ar', label: 'Arabic'),
          ],
          selected: _locale,
          onSelect: (value) => setState(() => _locale = value),
        ),
      ],
    );
  }
}
