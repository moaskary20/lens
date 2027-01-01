import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/app_password.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/egypt_phone.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/auth/register_catalog.dart';
import 'package:lens/core/widgets/upload_progress_meter.dart';
import 'package:lens/features/auth/register_scaffold.dart';
import 'package:lens/features/home/book_draft.dart';
import 'package:lens/features/home/book_map_picker_page.dart';
import 'package:lens/features/home/book_project_catalog.dart';
import 'package:lens/features/profile/profile_scaffold.dart';

class VendorRegisterPage extends StatefulWidget {
  const VendorRegisterPage({
    super.key,
    required this.bootstrap,
    this.onSuccess,
    this.editing = false,
    this.initialLocale,
    this.initialStep = 0,
    this.apiClient,
    this.pickProjectMedia,
  });

  final Map<String, dynamic> bootstrap;
  final VoidCallback? onSuccess;
  final bool editing;
  final String? initialLocale;

  /// 0 Identity · 1 Type profile · 2 Previous projects · 3 Pricing · 4 Calendar · 5 Bank
  final int initialStep;
  final ApiClient? apiClient;
  final Future<List<XFile>> Function()? pickProjectMedia;

  @override
  State<VendorRegisterPage> createState() => _VendorRegisterPageState();
}

class _VendorRegisterPageState extends State<VendorRegisterPage> {
  static const _titles = [
    'Identity',
    'Type profile',
    'Previous projects',
    'Pricing',
    'Calendar',
    'Bank & payouts',
  ];
  static const _subtitles = [
    'Account, vendor type, and identity fields from Create Vendor.',
    'Choosing a vendor type loads the matching profile fields.',
    'Past jobs already delivered — photos, galleries, or videos.',
    'Admin-defined price fields for the selected vendor type.',
    'Weekly working hours — open each day and set the available time window.',
    'The same payout options as Create Vendor in admin.',
  ];

  static final _timeChoices = [
    for (var hour = 6; hour <= 23; hour++)
      for (final minute in const [0, 30])
        if (!(hour == 23 && minute == 30))
          CatalogOption(
            id: '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
            label: _formatAmPm(hour, minute),
          ),
  ];

  static String _formatAmPm(int hour, int minute) {
    final meridiem = hour >= 12 ? 'PM' : 'AM';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $meridiem';
  }

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _displayName = TextEditingController();
  final _yearsExperience = TextEditingController();
  final _bio = TextEditingController();
  final _whatsapp = TextEditingController();
  final _instagram = TextEditingController();
  final _instagramFollowers = TextEditingController();
  final _tiktok = TextEditingController();
  final _tiktokFollowers = TextEditingController();
  final _facebook = TextEditingController();
  final _facebookFollowers = TextEditingController();
  final _address = TextEditingController();
  final _holder = TextEditingController();
  final _accountNumber = TextEditingController();
  final _iban = TextEditingController();
  final _swift = TextEditingController();
  final _branch = TextEditingController();
  final _branchCode = TextEditingController();
  final _walletPhone = TextEditingController();
  final _paypalEmail = TextEditingController();
  final _paypalName = TextEditingController();
  final _transferNotes = TextEditingController();
  final Map<String, TextEditingController> _texts = {};
  final Map<String, List<String>> _lists = {};
  final List<_ProjectDraft> _projects = [];
  final List<_SlotDraft> _slots = [];
  late final List<_WeekDayDraft> _weekDays;
  static const _weeksAhead = 4;
  late final RegisterCatalog _catalog;
  late final ApiClient _api = widget.apiClient ?? ApiClient();
  int _step = 0;
  bool _busy = false;
  double _submitProgress = 0;
  bool _loading = false;
  bool _hidePassword = true;
  bool _emailVerified = false;
  String? _emailToken;
  String _verifiedEmail = '';
  Timer? _phoneCheckTimer;
  int _phoneCheckSeq = 0;
  bool _checkingPhone = false;
  bool _phoneAvailable = false;
  String _checkedPhone = '';
  String? _phoneError;
  String? _error;
  String? _vendorType;
  String? _cityId;
  DateTime? _dob;
  String? _payoutMethod;
  String? _accountType;
  String? _bankName;
  String? _walletNetwork;
  String? _walletTelecom;
  String? _walletBank;
  String? _pricingModelId;
  XFile? _profilePhoto;
  XFile? _nationalId;
  XFile? _coverImage;
  String? _profilePhotoUrl;
  String? _nationalIdUrl;
  String? _coverImageUrl;
  double? _latitude;
  double? _longitude;

  VendorTypeSpec get _spec => _catalog.specFor(_vendorType);

  List<PricingModelSpec> get _pricingModels => _spec.resolvedModels;

  PricingModelSpec? get _selectedPricing {
    for (final model in _pricingModels) {
      if (model.id == _pricingModelId) {
        return model;
      }
    }
    return _pricingModels.isNotEmpty ? _pricingModels.first : null;
  }

  bool get _editing => widget.editing;

  bool get _followersOnlyType =>
      RegisterCatalog.isFollowersOnlyType(_vendorType);
  bool get _isStudio => _vendorType == 'studio';
  bool get _isLocationPortfolio =>
      _vendorType == 'studio' || _vendorType == 'model';
  bool get _isVoiceOverType => _vendorType == 'voice';
  String get _projectsStepTitle =>
      _isLocationPortfolio ? 'Previous locations' : 'Previous projects';
  String get _addProjectLabel =>
      _isLocationPortfolio ? 'Add previous Location' : 'Add previous project';
  List<String> get _displayTitles => [
    for (var index = 0; index < _titles.length; index++)
      index == 2 && _isLocationPortfolio ? 'Previous locations' : _titles[index],
  ];
  bool get _skipTypeProfileStep =>
      RegisterCatalog.skipsTypeProfileStep(_vendorType);

  /// Profile-less types skip this step during vendor registration.
  int get _wizardTotal => _skipTypeProfileStep ? 5 : 6;

  int get _wizardStep {
    if (!_skipTypeProfileStep) {
      return _step;
    }
    if (_step <= 0) {
      return 0;
    }
    // Internal steps: 0, 2, 3, 4, 5 → display 0..4
    return (_step - 1).clamp(0, 4);
  }

  String get _wizardTitle {
    if (_step == 1 && !_skipTypeProfileStep) {
      return LensLocalizations.text(_spec.profileTitle);
    }
    if (_step == 2) {
      return LensLocalizations.text(_projectsStepTitle);
    }
    return LensLocalizations.text(_displayTitles[_step.clamp(0, _displayTitles.length - 1)]);
  }

  String get _wizardSubtitle {
    if (_step == 1 && !_skipTypeProfileStep) {
      return LensLocalizations.text(_spec.profileDescription);
    }
    if (_step == 2 && _isLocationPortfolio) {
      return LensLocalizations.text('Add photos of your previous locations.');
    }
    if (_step == 2) {
      return LensLocalizations.text(
        'Videos upload on this screen. The last step only creates your account.',
      );
    }
    if (_step == 5) {
      return LensLocalizations.text(
        'Submit to create your account. Previous-project videos are already uploaded.',
      );
    }
    return LensLocalizations.text(_subtitles[_step.clamp(0, _subtitles.length - 1)]);
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialLocale != null) {
      SessionStore.instance.setLocale(widget.initialLocale!);
    }
    _catalog = RegisterCatalog.fromBootstrap(widget.bootstrap);
    _weekDays = _WeekDayDraft.defaults();
    _step = widget.initialStep.clamp(0, _titles.length - 1);
    _email.addListener(_onEmailChanged);
    _phone.addListener(_onPhoneChanged);
    if (_editing) {
      _emailVerified = true;
      _hydrateFromSession();
      _loadProfile();
    }
  }

  void _onEmailChanged() {
    if (_editing) {
      return;
    }
    final current = _email.text.trim().toLowerCase();
    if (_emailVerified && current != _verifiedEmail) {
      setState(() {
        _emailVerified = false;
        _emailToken = null;
        _verifiedEmail = '';
      });
    }
  }

  void _onPhoneChanged() {
    if (_editing) {
      return;
    }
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

  @override
  void dispose() {
    _phoneCheckTimer?.cancel();
    _email.removeListener(_onEmailChanged);
    _phone.removeListener(_onPhoneChanged);
    for (final controller in [
      _name,
      _email,
      _password,
      _phone,
      _displayName,
      _yearsExperience,
      _bio,
      _whatsapp,
      _instagram,
      _instagramFollowers,
      _tiktok,
      _tiktokFollowers,
      _facebook,
      _facebookFollowers,
      _address,
      _holder,
      _accountNumber,
      _iban,
      _swift,
      _branch,
      _branchCode,
      _walletPhone,
      _paypalEmail,
      _paypalName,
      _transferNotes,
    ]) {
      controller.dispose();
    }
    for (final controller in _texts.values) {
      controller.dispose();
    }
    for (final project in _projects) {
      project.dispose();
    }
    for (final slot in _slots) {
      slot.dispose();
    }
    super.dispose();
  }

  TextEditingController _text(String key) =>
      _texts.putIfAbsent(key, TextEditingController.new);

  List<String> _list(String key) => _lists.putIfAbsent(key, () => <String>[]);

  bool get _live =>
      LensConfig.useNetwork && SessionStore.instance.account != null;

  void _hydrateFromSession() {
    final account = SessionStore.instance.account;
    if (account == null) {
      return;
    }
    _name.text = account.name;
    _email.text = account.email;
    _phone.text = account.phone ?? '';
    _displayName.text = account.vendorName ?? account.name;
    _cityId = account.cityId?.toString();
    _vendorType ??= 'photographer';
  }

  Future<void> _loadProfile() async {
    if (!_live) {
      _hydrateDemoVendor();
      return;
    }
    setState(() => _loading = true);
    try {
      final payload = await _api.getJson('/app/account/profile');
      if (!mounted) {
        return;
      }
      _applyProfile(payload);
      setState(() => _loading = false);
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _hydrateDemoVendor() {
    _vendorType = 'photographer';
    _displayName.text =
        SessionStore.instance.account?.vendorName ?? 'Fahad Studio Light';
    _yearsExperience.text = '8';
    _bio.text =
        'Product and wedding photography with portrait lenses and strobe lighting.';
    _whatsapp.text = _phone.text;
    _instagram.text = 'https://instagram.com/fahadstudiolight';
    _instagramFollowers.text = '128000';
    _tiktok.text = 'https://tiktok.com/@fahadstudiolight';
    _tiktokFollowers.text = '86000';
    _facebook.text = 'https://facebook.com/fahadstudiolight';
    _facebookFollowers.text = '24000';
    _address.text = 'Zamalek, Cairo';
    _latitude = 30.0626;
    _longitude = 31.2197;
    _coverImageUrl =
        'https://images.unsplash.com/photo-1539650116574-75c0c6d73f6e?auto=format&fit=crop&w=1400&h=900&q=80';
    _nationalIdUrl =
        'https://images.unsplash.com/photo-1589330694653-beb37556d8e1?auto=format&fit=crop&w=800&h=500&q=80';
    _profilePhotoUrl = SessionStore.instance.account?.avatarUrl;
    _dob = DateTime(1992, 4, 18);
    _payoutMethod = 'bank';
    _bankName = 'Banque Misr';
    _accountType = 'current';
    _holder.text = 'Fahad Photography';
    _accountNumber.text = '2039485761';
    _iban.text = 'EG380003000203948576100000000';
    _swift.text = 'BMISEGCXXXX';
    _branch.text = 'Zamalek';
    _branchCode.text = '003';
    _transferNotes.text = 'Use InstaPay for same-day payouts.';
    _text('half_day_price').text = '1800';
    _text('full_day_price').text = '3200';
    _lists['specialties'] = ['wedding', 'product', 'editorial'];
    final models = _spec.resolvedModels;
    _pricingModelId = models.length == 1 ? models.first.id : _pricingModelId;
  }

  void _applyProfile(Map<String, dynamic> payload) {
    _name.text = payload['name']?.toString() ?? _name.text;
    _email.text = payload['email']?.toString() ?? _email.text;
    _phone.text = payload['phone']?.toString() ?? _phone.text;
    _cityId = payload['city_id']?.toString() ?? _cityId;
    final vendor = Map<String, dynamic>.from(
      (payload['vendor'] as Map?) ?? const {},
    );
    if (vendor.isEmpty) {
      return;
    }
    _vendorType = vendor['vendor_type']?.toString() ?? _vendorType;
    _displayName.text = vendor['display_name']?.toString() ?? _displayName.text;
    _yearsExperience.text = vendor['years_experience']?.toString() ?? '';
    _bio.text = vendor['bio']?.toString() ?? '';
    _whatsapp.text = vendor['whatsapp']?.toString() ?? '';
    _instagram.text = vendor['instagram']?.toString() ?? '';
    _instagramFollowers.text = vendor['instagram_followers']?.toString() ?? '';
    _tiktok.text = vendor['tiktok_url']?.toString() ?? '';
    _tiktokFollowers.text = vendor['tiktok_followers']?.toString() ?? '';
    _facebook.text = vendor['facebook_url']?.toString() ?? '';
    _facebookFollowers.text = vendor['facebook_followers']?.toString() ?? '';
    _address.text = vendor['address']?.toString() ?? '';
    _latitude = _asDouble(vendor['latitude']);
    _longitude = _asDouble(vendor['longitude']);
    _profilePhotoUrl = vendor['profile_photo']?.toString();
    _nationalIdUrl = vendor['national_id_image']?.toString();
    _coverImageUrl = vendor['cover_image']?.toString();
    _cityId = vendor['city_id']?.toString() ?? _cityId;
    _dob = DateTime.tryParse(vendor['date_of_birth']?.toString() ?? '');
    _payoutMethod = vendor['payout_method']?.toString();
    _bankName = vendor['bank_name']?.toString();
    _accountType = vendor['bank_account_type']?.toString();
    _holder.text = vendor['bank_account_holder']?.toString() ?? '';
    _accountNumber.text = vendor['bank_account_number']?.toString() ?? '';
    _iban.text = vendor['bank_iban']?.toString() ?? '';
    _swift.text = vendor['bank_swift']?.toString() ?? '';
    _branch.text = vendor['bank_branch']?.toString() ?? '';
    _branchCode.text = vendor['bank_branch_code']?.toString() ?? '';
    _walletNetwork = vendor['wallet_network_type']?.toString();
    _walletTelecom = vendor['wallet_telecom']?.toString();
    _walletBank = vendor['wallet_bank_name']?.toString();
    _walletPhone.text = vendor['wallet_phone']?.toString() ?? '';
    _paypalEmail.text = vendor['paypal_email']?.toString() ?? '';
    _paypalName.text = vendor['paypal_name']?.toString() ?? '';
    _transferNotes.text = vendor['transfer_notes']?.toString() ?? '';
    _pricingModelId = vendor['pricing_model_id']?.toString();
    _lists['specialties'] = _stringList(vendor['specialties']);
    _lists['delivery_formats'] = _stringList(vendor['delivery_formats']);
    final extras = Map<String, dynamic>.from(
      (vendor['extras'] as Map?) ?? const {},
    );
    extras.forEach((key, value) {
      if (key == 'prices' && value is Map) {
        value.forEach((priceKey, priceValue) {
          _text('extras.prices.$priceKey').text = '${priceValue ?? ''}';
        });
        return;
      }
      if (value is List) {
        _lists['extras.$key'] = _stringList(value);
        return;
      }
      final text = value?.toString() ?? '';
      _text('extras.$key').text = text;
      if (text.isNotEmpty) {
        _lists['extras.$key'] = [text];
      }
    });
    for (final field in [..._spec.fields, ...?_selectedPricing?.fields]) {
      if (field.key.startsWith('filter.') || field.isList) {
        continue;
      }
      final raw = vendor[field.key];
      if (raw != null) {
        _text(field.key).text = '$raw';
      }
    }
    _applyFilterTags(_stringList(vendor['filter_tags']));
    for (final project in _projects) {
      project.dispose();
    }
    _projects
      ..clear()
      ..addAll(
        (vendor['projects'] as List<dynamic>? ?? const []).whereType<Map>().map(
          (item) => _ProjectDraft.fromJson(Map<String, dynamic>.from(item)),
        ),
      );
    for (final slot in _slots) {
      slot.dispose();
    }
    final availabilityMaps =
        (vendor['availabilities'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
    _slots
      ..clear()
      ..addAll(
        availabilityMaps.map(_SlotDraft.fromJson).where((slot) => slot.locked),
      );
    _hydrateWeekDaysFromAvailabilities(availabilityMaps);
    final models = _spec.resolvedModels;
    if (_pricingModelId == null && models.isNotEmpty) {
      _pricingModelId = models.first.id;
    }
  }

  void _applyFilterTags(List<String> tags) {
    for (final field in _spec.fields) {
      if (!field.key.startsWith('filter.')) {
        continue;
      }
      final allowed = field.options.map((item) => item.id).toSet();
      final matched = tags.where(allowed.contains).toList();
      // Gender (and other segment fields) accept exactly one option.
      _lists[field.key] = field.type == 'choice' && matched.isNotEmpty
          ? [matched.first]
          : matched;
    }
  }

  List<String> _stringList(Object? raw) {
    return (raw as List<dynamic>? ?? const [])
        .map((item) => item.toString())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  double? _asDouble(Object? raw) {
    if (raw is num) {
      return raw.toDouble();
    }
    return double.tryParse(raw?.toString() ?? '');
  }

  String? _identityError({required bool requirePassword}) {
    if (_name.text.trim().isEmpty || _email.text.trim().isEmpty) {
      return 'Enter your full name and email.';
    }
    if (requirePassword) {
      final passwordError = AppPassword.validate(_password.text);
      if (passwordError != null) {
        return passwordError;
      }
    }
    if (!EgyptPhone.isValid(_phone.text, required: true)) {
      return EgyptPhone.message;
    }
    if (!_editing &&
        _phoneError != null &&
        _checkedPhone == EgyptPhone.digits(_phone.text)) {
      return _phoneError;
    }
    if ((_vendorType ?? '').isEmpty) {
      return 'Choose a vendor type to load the matching Type profile.';
    }
    if (_displayName.text.trim().isEmpty) {
      _displayName.text = _name.text.trim();
    }
    if (_profilePhoto == null &&
        (_profilePhotoUrl == null || _profilePhotoUrl!.trim().isEmpty)) {
      return 'Add your personal photo.';
    }
    if (_nationalId == null &&
        (_nationalIdUrl == null || _nationalIdUrl!.trim().isEmpty)) {
      return 'Upload your national ID card.';
    }
    if (_dob == null) {
      return 'Enter your date of birth / age.';
    }
    final years = int.tryParse(_yearsExperience.text.trim());
    if (years == null || years < 0) {
      return 'Enter your years of experience.';
    }
    if (_bio.text.trim().isEmpty) {
      return 'Write a short About section.';
    }
    if (!EgyptPhone.isValid(_whatsapp.text, required: true)) {
      return 'Enter a valid WhatsApp number.';
    }
    if (_instagram.text.trim().isEmpty) {
      return 'Enter your Instagram link.';
    }
    if (_followersOnlyType) {
      if (_instagramFollowers.text.trim().isEmpty) {
        return 'Enter your Instagram followers count.';
      }
      if (_tiktok.text.trim().isEmpty || _tiktokFollowers.text.trim().isEmpty) {
        return 'Enter your TikTok link and followers count.';
      }
      if (_facebook.text.trim().isEmpty ||
          _facebookFollowers.text.trim().isEmpty) {
        return 'Enter your Facebook link and followers count.';
      }
    }
    if (_cityId == null || _cityId!.isEmpty) {
      return 'Choose your home governorate.';
    }
    if (_address.text.trim().isEmpty &&
        (_latitude == null || _longitude == null)) {
      return 'Enter your address or pin it on the map.';
    }
    if (_coverImage == null &&
        (_coverImageUrl == null || _coverImageUrl!.trim().isEmpty)) {
      return 'Add a cover image.';
    }
    return null;
  }

  String? _typeProfileError() {
    if ((_vendorType ?? '').isEmpty) {
      return 'Choose a vendor type on Identity first.';
    }
    if (_followersOnlyType) {
      return null;
    }
    const optionalGear = {
      'extras.camera_type',
      'extras.lenses_available',
      'extras.lighting_gear',
      'extras.photo_extras',
      'extras.video_quality',
      'extras.video_gear',
      'extras.delivery_formats_notes',
      'extras.mobile_type',
      'extras.light_type',
      'extras.other_equipments',
      'extras.studio_features',
      'extras.model_experience_notes',
      'extras.ugc_experience',
      'extras.ugc_about',
      'extras.food_expertise_notes',
      'extras.food_content_notes',
      'extras.addon_notes',
    };
    for (final field in _spec.fields) {
      if (optionalGear.contains(field.key)) {
        continue;
      }
      if (field.isList) {
        if (_list(field.key).isEmpty) {
          return 'Complete every Type profile field (${field.label}).';
        }
      } else if (_text(field.key).text.trim().isEmpty) {
        return 'Complete every Type profile field (${field.label}).';
      }
    }
    return null;
  }

  String? _projectsError() {
    final filled = _projects
        .where((project) => project.title.text.trim().isNotEmpty)
        .toList();
    if (filled.isEmpty) {
      return 'Add at least one previous project.';
    }
    for (final project in filled) {
      if (project.files.any((file) => file.uploading)) {
        return 'Wait for files to finish uploading on this screen.';
      }
      if (project.files.any((file) => file.error != null)) {
        return 'A file failed to upload. Remove it to continue.';
      }
      if (project.files.isEmpty &&
          project.ids.isEmpty &&
          project.existing.isEmpty) {
        return 'Upload media for project “${project.title.text.trim()}”.';
      }
    }
    return null;
  }

  String? _calendarError() {
    for (final day in _weekDays) {
      if (!day.open) {
        continue;
      }
      if (day.windows.isEmpty) {
        return '${day.full}: add at least one From → To window.';
      }
      final sorted = [...day.windows]
        ..sort((a, b) => _minutes(a.start).compareTo(_minutes(b.start)));
      var prevEnd = -1;
      for (final window in sorted) {
        if (_minutes(window.end) <= _minutes(window.start)) {
          return '${day.full}: end time must be after start time.';
        }
        if (_minutes(window.start) < prevEnd) {
          return '${day.full}: time windows cannot overlap.';
        }
        prevEnd = _minutes(window.end);
      }
    }
    return null;
  }

  int _minutes(String value) {
    final parts = value.split(':');
    final hour = int.tryParse(parts.first) ?? 0;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return hour * 60 + minute;
  }

  void _hydrateWeekDaysFromAvailabilities(List<Map<String, dynamic>> rows) {
    for (final day in _weekDays) {
      day.open = false;
      day.windows
        ..clear()
        ..add(_TimeWindow(start: '10:00', end: '18:00'));
    }
    final openRows = rows.where((row) {
      final status = row['status']?.toString();
      return status != 'blocked' && status != 'booked' && row['locked'] != true;
    });
    final seen = <String>{};
    for (final row in openRows) {
      final start = DateTime.tryParse(
        row['starts_at']?.toString() ?? '',
      )?.toLocal();
      final end = DateTime.tryParse(
        row['ends_at']?.toString() ?? '',
      )?.toLocal();
      if (start == null || end == null) {
        continue;
      }
      final jsWeekday =
          start.weekday % 7; // Dart Mon=1..Sun=7 → JS Sun=0..Sat=6
      final startId =
          '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
      final endId =
          '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
      final key = '$jsWeekday-$startId-$endId';
      if (!seen.add(key)) {
        continue;
      }
      for (final day in _weekDays) {
        if (day.jsWeekday != jsWeekday) {
          continue;
        }
        if (!day.open) {
          day.open = true;
          day.windows.clear();
        }
        day.windows.add(_TimeWindow(start: startId, end: endId));
      }
    }
    for (final day in _weekDays) {
      if (day.windows.isEmpty) {
        day.windows.add(_TimeWindow(start: '10:00', end: '18:00'));
      } else {
        day.windows.sort(
          (a, b) => _minutes(a.start).compareTo(_minutes(b.start)),
        );
      }
    }
  }

  List<Map<String, dynamic>> _availabilityPayload() {
    final out = <Map<String, dynamic>>[];
    for (final slot in _slots) {
      if (!slot.locked || slot.startsAt == null || slot.endsAt == null) {
        continue;
      }
      out.add({
        if (slot.id != null) 'id': slot.id,
        'starts_at': slot.startsAt!.toIso8601String(),
        'ends_at': slot.endsAt!.toIso8601String(),
        'status': slot.status,
        if (slot.notes.text.trim().isNotEmpty) 'notes': slot.notes.text.trim(),
      });
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var week = 0; week < _weeksAhead; week++) {
      for (final day in _weekDays) {
        if (!day.open) {
          continue;
        }
        final dartWeekday = day.jsWeekday == 0
            ? DateTime.sunday
            : day.jsWeekday;
        final delta = (dartWeekday - today.weekday + 7) % 7;
        final date = today.add(Duration(days: delta + (week * 7)));
        for (final window in day.windows) {
          if (_minutes(window.end) <= _minutes(window.start)) {
            continue;
          }
          final startParts = window.start.split(':');
          final endParts = window.end.split(':');
          final startsAt = DateTime(
            date.year,
            date.month,
            date.day,
            int.tryParse(startParts.first) ?? 10,
            startParts.length > 1 ? int.tryParse(startParts[1]) ?? 0 : 0,
          );
          final endsAt = DateTime(
            date.year,
            date.month,
            date.day,
            int.tryParse(endParts.first) ?? 18,
            endParts.length > 1 ? int.tryParse(endParts[1]) ?? 0 : 0,
          );
          out.add({
            'starts_at': startsAt.toIso8601String(),
            'ends_at': endsAt.toIso8601String(),
            'status': 'open',
          });
        }
      }
    }
    return out;
  }

  String? _pricingError() {
    final model = _selectedPricing;
    if (model == null) {
      return 'Choose the pricing model assigned to this vendor type.';
    }
    for (final field in model.fields) {
      if (_text(field.key).text.trim().isEmpty) {
        return 'Fill every price field from ${model.name}.';
      }
    }
    return null;
  }

  String? _payoutError() {
    if ((_payoutMethod ?? '').isEmpty) {
      return 'Choose a payout method.';
    }
    if (_payoutMethod == 'bank') {
      if ((_bankName ?? '').isEmpty || (_accountType ?? '').isEmpty) {
        return 'Choose bank and account type.';
      }
      if (_holder.text.trim().isEmpty ||
          _accountNumber.text.trim().isEmpty ||
          _iban.text.trim().isEmpty ||
          _swift.text.trim().isEmpty ||
          _branch.text.trim().isEmpty ||
          _branchCode.text.trim().isEmpty) {
        return 'Fill every bank payout field.';
      }
    } else if (_payoutMethod == 'wallet') {
      if (!EgyptPhone.isValid(_walletPhone.text, required: true)) {
        return EgyptPhone.message;
      }
      if ((_walletNetwork ?? '').isEmpty) {
        return 'Choose whether the wallet is telecom or bank issued.';
      }
      if (_walletNetwork == 'telecom' && (_walletTelecom ?? '').isEmpty) {
        return 'Choose the telecom company.';
      }
      if (_walletNetwork == 'bank' && (_walletBank ?? '').isEmpty) {
        return 'Choose the wallet bank.';
      }
    } else if (_payoutMethod == 'paypal') {
      if (_paypalEmail.text.trim().isEmpty || _paypalName.text.trim().isEmpty) {
        return 'Enter PayPal email and account name.';
      }
    }
    return null;
  }

  void _goBack() {
    if (_busy) {
      return;
    }
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    if (_step == 2 && _skipTypeProfileStep) {
      setState(() => _step = 0);
      return;
    }
    setState(() => _step -= 1);
  }

  Future<void> _showValidationError(String message) async {
    if (!mounted) {
      return;
    }
    if (_error != null) {
      setState(() => _error = null);
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1612),
        title: Text(
          LensLocalizations.text('Check your data'),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          LensLocalizations.text(message),
          style: const TextStyle(color: Color(0xFFB0ABA3), height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(LensLocalizations.text('OK')),
          ),
        ],
      ),
    );
  }

  Future<void> _continue() async {
    setState(() => _error = null);
    if (_editing) {
      await _saveEdit();
      return;
    }
    if (_step == 0) {
      if (!_editing && (!_emailVerified || (_emailToken ?? '').isEmpty)) {
        await _showValidationError('Verify your email before continuing.');
        return;
      }
      final error = _identityError(requirePassword: true);
      if (error != null) {
        await _showValidationError(error);
        return;
      }
      if (LensConfig.useNetwork) {
        final digits = EgyptPhone.digits(_phone.text);
        if (!(_phoneAvailable && _checkedPhone == digits)) {
          _phoneCheckTimer?.cancel();
          final seq = ++_phoneCheckSeq;
          setState(() {
            _busy = true;
            _checkingPhone = true;
          });
          try {
            await SessionStore.instance.checkRegisterPhone(digits);
            if (!mounted) {
              return;
            }
            setState(() {
              _phoneAvailable = true;
              _checkedPhone = digits;
              _phoneError = null;
            });
          } on ApiException catch (error) {
            if (!mounted) {
              return;
            }
            if (error.statusCode == 422) {
              setState(() {
                _phoneAvailable = false;
                _checkedPhone = digits;
                _phoneError = error.message;
              });
              await _showValidationError(error.message);
              return;
            }
            if (error.statusCode != 404) {
              await _showValidationError(error.message);
              return;
            }
          } catch (error) {
            if (!mounted) {
              return;
            }
            await _showValidationError(
              error
                  .toString()
                  .replaceFirst('Exception: ', '')
                  .replaceFirst('ApiException: ', ''),
            );
            return;
          } finally {
            if (mounted) {
              setState(() {
                _busy = false;
                if (seq == _phoneCheckSeq) {
                  _checkingPhone = false;
                }
              });
            }
          }
        }
      }
      setState(() => _step = _skipTypeProfileStep ? 2 : 1);
      return;
    }
    if (_step == 1) {
      if (_skipTypeProfileStep) {
        setState(() => _step = 2);
        return;
      }
      final error = _typeProfileError();
      if (error != null) {
        await _showValidationError(error);
        return;
      }
      setState(() => _step = 2);
      return;
    }
    if (_step == 2) {
      final error = _projectsError();
      if (error != null) {
        await _showValidationError(error);
        return;
      }
      setState(() => _step = 3);
      return;
    }
    if (_step == 3) {
      final error = _pricingError();
      if (error != null) {
        await _showValidationError(error);
        return;
      }
      setState(() => _step = 4);
      return;
    }
    if (_step == 4) {
      final error = _calendarError();
      if (error != null) {
        await _showValidationError(error);
        return;
      }
      setState(() => _step = 5);
      return;
    }
    final payoutError = _payoutError();
    if (payoutError != null) {
      await _showValidationError(payoutError);
      return;
    }
    setState(() {
      _busy = true;
      _submitProgress = 0;
    });
    try {
      final files = [...await _identityFiles(), ...await _projectFiles()];
      await SessionStore.instance.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        role: 'vendor',
        extra: _payload(),
        files: files,
        onProgress: files.isEmpty
            ? null
            : throttleUploadProgress((value) {
                if (mounted) {
                  setState(() => _submitProgress = value);
                }
              }),
      );
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1A1612),
          title: Text(
            LensLocalizations.text('Account created'),
            style: const TextStyle(color: Colors.white),
          ),
          content: Text(
            LensLocalizations.text(
              'Your previous-project videos are already uploaded. Staff will review your profile.',
            ),
            style: const TextStyle(color: Color(0xFFB0ABA3), height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(LensLocalizations.text('OK')),
            ),
          ],
        ),
      );
      if (widget.onSuccess != null) {
        widget.onSuccess!();
      } else if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      await _showValidationError(
        error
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

  Future<void> _saveEdit() async {
    final identityError = _identityError(requirePassword: false);
    if (identityError != null) {
      await _showValidationError(identityError);
      return;
    }
    final typeError = _typeProfileError();
    if (typeError != null) {
      await _showValidationError(typeError);
      return;
    }
    final projectsError = _projectsError();
    if (projectsError != null) {
      await _showValidationError(projectsError);
      return;
    }
    final pricingError = _pricingError();
    if (pricingError != null) {
      await _showValidationError(pricingError);
      return;
    }
    final calendarError = _calendarError();
    if (calendarError != null) {
      await _showValidationError(calendarError);
      return;
    }
    final payoutError = _payoutError();
    if (payoutError != null) {
      await _showValidationError(payoutError);
      return;
    }

    setState(() {
      _busy = true;
      _submitProgress = 0;
    });
    final next =
        (SessionStore.instance.account ??
                SessionAccount(
                  name: _name.text.trim(),
                  email: _email.text.trim(),
                  role: 'vendor',
                ))
            .copyWith(
              name: _name.text.trim(),
              email: _email.text.trim(),
              phone: EgyptPhone.digits(_phone.text),
              vendorName: _displayName.text.trim(),
              cityId: int.tryParse(_cityId ?? ''),
            );
    try {
      if (_live) {
        final body = {
          'name': next.name,
          'email': next.email,
          'locale': next.locale,
          ..._payload(),
        };
        final sentProfile = _profilePhoto != null;
        final sentNid = _nationalId != null;
        final sentCover = _coverImage != null;
        final files = [...await _identityFiles(), ...await _projectFiles()];
        final payload = files.isEmpty
            ? await _api.postJson('/app/account/profile', body)
            : await _api.postForm(
                '/app/account/profile',
                body,
                files: files,
                onProgress: throttleUploadProgress((value) {
                  if (mounted) {
                    setState(() => _submitProgress = value);
                  }
                }),
              );
        final vendor = payload['vendor'] is Map
            ? Map<String, dynamic>.from(payload['vendor'] as Map)
            : null;
        final avatar = payload['avatar']?.toString();
        final vendorPhoto = vendor?['profile_photo']?.toString();
        final vendorNid = vendor?['national_id_image']?.toString();
        final vendorCover = vendor?['cover_image']?.toString();
        if (sentNid && (vendorNid == null || vendorNid.trim().isEmpty)) {
          throw Exception(
            'National ID card did not save. Try a smaller JPG/PNG and save again.',
          );
        }
        if (sentCover && (vendorCover == null || vendorCover.trim().isEmpty)) {
          throw Exception(
            'Cover image did not save. Try a smaller JPG/PNG and save again.',
          );
        }
        if (sentProfile &&
            (vendorPhoto == null || vendorPhoto.trim().isEmpty) &&
            (avatar == null || avatar.trim().isEmpty)) {
          throw Exception(
            'Personal photo did not save. Try a smaller JPG/PNG and save again.',
          );
        }
        SessionStore.instance.applyAccount(
          SessionAccount.fromJson(payload).copyWith(
            vendorId: next.vendorId,
            vendorName: payload['vendor_name']?.toString() ?? next.vendorName,
            avatarUrl: (avatar != null && avatar.isNotEmpty)
                ? avatar
                : (vendorPhoto != null && vendorPhoto.isNotEmpty
                      ? vendorPhoto
                      : next.avatarUrl),
          ),
        );
        if (vendorPhoto != null && vendorPhoto.isNotEmpty) {
          _profilePhotoUrl = vendorPhoto;
          _profilePhoto = null;
        }
        if (vendorNid != null && vendorNid.isNotEmpty) {
          _nationalIdUrl = vendorNid;
          _nationalId = null;
        }
        if (vendorCover != null && vendorCover.isNotEmpty) {
          _coverImageUrl = vendorCover;
          _coverImage = null;
        }
      } else {
        SessionStore.instance.applyAccount(
          next.copyWith(
            avatarUrl:
                _profilePhoto?.path ?? _profilePhotoUrl ?? next.avatarUrl,
          ),
        );
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated'),
          backgroundColor: Color(0xFF24140E),
        ),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      await _showValidationError(
        error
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

  Map<String, dynamic> _payload() {
    final extras = <String, dynamic>{};
    final prices = <String, dynamic>{};
    final body = <String, dynamic>{
      if (_selectedPricing != null &&
          int.tryParse(_selectedPricing!.id) != null)
        'pricing_model_id': int.parse(_selectedPricing!.id),
      if (_emailToken != null) 'email_token': _emailToken,
      'phone': EgyptPhone.digits(_phone.text),
      'vendor_type': _vendorType,
      'display_name': _displayName.text.trim(),
      'date_of_birth': _dob?.toIso8601String().split('T').first,
      'years_experience': int.tryParse(_yearsExperience.text.trim()) ?? 0,
      'bio': _bio.text.trim(),
      'contact_phone': EgyptPhone.digits(_phone.text),
      'contact_email': _email.text.trim(),
      'whatsapp': EgyptPhone.digits(_whatsapp.text),
      'instagram': _instagram.text.trim(),
      if (_followersOnlyType) ...{
        'instagram_followers': _followers(_instagramFollowers),
        'tiktok_url': _tiktok.text.trim(),
        'tiktok_followers': _followers(_tiktokFollowers),
        'facebook_url': _facebook.text.trim(),
        'facebook_followers': _followers(_facebookFollowers),
      },
      'address': _address.text.trim(),
      if (_latitude != null) 'latitude': _latitude,
      if (_longitude != null) 'longitude': _longitude,
      if (_cityId != null && int.tryParse(_cityId!) != null)
        'city_id': int.parse(_cityId!),
      'payout_method': _payoutMethod,
      'bank_name': _bankName,
      'bank_account_type': _accountType,
      'bank_account_holder': _holder.text.trim(),
      'bank_account_number': _accountNumber.text.trim(),
      'bank_iban': _iban.text.trim(),
      'bank_swift': _swift.text.trim(),
      'bank_branch': _branch.text.trim(),
      'bank_branch_code': _branchCode.text.trim(),
      'wallet_network_type': _walletNetwork,
      'wallet_telecom': _walletTelecom,
      'wallet_bank_name': _walletBank,
      'wallet_phone': EgyptPhone.digits(_walletPhone.text),
      'paypal_email': _paypalEmail.text.trim(),
      'paypal_name': _paypalName.text.trim(),
      'transfer_notes': _transferNotes.text.trim(),
      'projects': [
        for (final project in _projects)
          if (project.title.text.trim().isNotEmpty)
            {
              'ids': project.ids,
              if (project.coverId != null) 'cover_id': project.coverId,
              'type': _detectedProjectType(project),
              'title': project.title.text.trim(),
              if ((project.location ?? '').trim().isNotEmpty)
                'location': project.location!.trim(),
              'completed_on': '',
              'external_url': project.url.text.trim(),
              'description': '',
              'is_featured': project.featured,
              'uploads': [
                for (final file in project.files)
                  if (file.token != null && file.token!.length == 40)
                    file.token,
              ],
            },
      ],
      'availabilities': _availabilityPayload(),
    };

    final filterTags = <String>[];
    for (final field in [..._spec.fields, ...?_selectedPricing?.fields]) {
      if (field.isList) {
        final values = _list(field.key);
        if (field.key.startsWith('filter.')) {
          filterTags.addAll(values);
        } else if (field.key == 'specialties') {
          body['specialties'] = values;
        } else if (field.key == 'delivery_formats') {
          body['delivery_formats'] = values;
        } else if (field.key.startsWith('extras.')) {
          extras[field.key.substring(7)] =
              (field.type == 'select' || field.type == 'choice') &&
                  values.isNotEmpty
              ? values.first
              : values;
        }
        continue;
      }
      final raw = _text(field.key).text.trim();
      if (raw.isEmpty) {
        continue;
      }
      final value = field.type == 'number' ? num.tryParse(raw) ?? raw : raw;
      if (field.key.startsWith('extras.prices.')) {
        prices[field.key.substring('extras.prices.'.length)] = value;
      } else if (field.key.startsWith('extras.')) {
        extras[field.key.substring(7)] = value;
      } else {
        body[field.key] = value;
      }
    }
    if (prices.isNotEmpty) {
      extras['prices'] = prices;
    }
    if (extras.isNotEmpty) {
      body['extras'] = extras;
    }
    if (filterTags.isNotEmpty) {
      body['filter_tags'] = filterTags;
    }
    return body;
  }

  Future<List<http.MultipartFile>> _identityFiles() async {
    final files = <http.MultipartFile>[];
    Future<void> add(String field, XFile? file) async {
      if (file == null) {
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw Exception('Could not read $field. Pick the photo again.');
      }
      // fromBytes + explicit jpeg avoids Android content-URI / mime issues that
      // made National ID + Cover silently miss Laravel's hasFile() check.
      final name = file.name.trim();
      final filename =
          name.toLowerCase().endsWith('.jpg') ||
              name.toLowerCase().endsWith('.jpeg') ||
              name.toLowerCase().endsWith('.png') ||
              name.toLowerCase().endsWith('.webp')
          ? name
          : '$field.jpg';
      files.add(
        http.MultipartFile.fromBytes(
          field,
          bytes,
          filename: filename,
          contentType: MediaType(
            'image',
            filename.toLowerCase().endsWith('.png') ? 'png' : 'jpeg',
          ),
        ),
      );
    }

    await add('profile_photo', _profilePhoto);
    await add('national_id_image', _nationalId);
    await add('cover_image', _coverImage);
    return files;
  }

  Future<List<http.MultipartFile>> _projectFiles() async {
    final files = <http.MultipartFile>[];
    var payloadIndex = 0;
    for (final project in _projects) {
      if (project.title.text.trim().isEmpty) {
        continue;
      }
      final coverIndex = project.coverFileIndex;
      if (coverIndex != null &&
          coverIndex >= 0 &&
          coverIndex < project.files.length &&
          project.files[coverIndex].error == null &&
          !project.files[coverIndex].cancelled &&
          _isImageFile(project.files[coverIndex].file)) {
        final cover = project.files[coverIndex].file;
        final bytes = await cover.readAsBytes();
        if (bytes.isNotEmpty) {
          final name = cover.name.trim();
          final filename =
              name.toLowerCase().endsWith('.jpg') ||
                  name.toLowerCase().endsWith('.jpeg') ||
                  name.toLowerCase().endsWith('.png') ||
                  name.toLowerCase().endsWith('.webp')
              ? name
              : 'project_cover_$payloadIndex.jpg';
          files.add(
            http.MultipartFile.fromBytes(
              'projects[$payloadIndex][cover]',
              bytes,
              filename: filename,
              contentType: MediaType(
                'image',
                filename.toLowerCase().endsWith('.png') ? 'png' : 'jpeg',
              ),
            ),
          );
        }
      }
      var fileOrder = 0;
      for (var index = 0; index < project.files.length; index++) {
        if (index == coverIndex) {
          continue;
        }
        final staged = project.files[index];
        if (staged.token != null || staged.error != null || staged.cancelled) {
          continue;
        }
        files.add(
          http.MultipartFile.fromBytes(
            'projects[$payloadIndex][files][$fileOrder]',
            await staged.file.readAsBytes(),
            filename: staged.name,
          ),
        );
        fileOrder += 1;
      }
      payloadIndex += 1;
    }
    return files;
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      final editTitles = _followersOnlyType
          ? const [
              'Identity',
              'Previous projects',
              'Pricing',
              'Calendar',
              'Bank & payouts',
            ]
          : _displayTitles;
      final editViews = _followersOnlyType
          ? [
              _scroll(_identity()),
              _scroll(_projectsStep()),
              _scroll(_pricing()),
              _scroll(_calendarStep()),
              _scroll(_payout()),
            ]
          : [
              _scroll(_identity()),
              _scroll(_typeProfile()),
              _scroll(_projectsStep()),
              _scroll(_pricing()),
              _scroll(_calendarStep()),
              _scroll(_payout()),
            ];
      return DefaultTabController(
        length: editTitles.length,
        child: ProfileScaffold(
          title: 'Edit Profile',
          action: TextButton(
            onPressed: _busy ? null : _continue,
            child: Text(
              LensLocalizations.text(_busy ? 'Saving' : 'Save'),
              style: const TextStyle(
                color: LensColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  _followersOnlyType
                      ? 'Same Identity, Previous projects, Pricing, Calendar, and Bank & payouts tabs as the admin vendor page. Social links live on Identity.'
                      : 'Same Identity, Type profile, $_projectsStepTitle, Pricing, Calendar, and Bank & payouts tabs as the admin vendor page.',
                  style: const TextStyle(
                    color: Color(0xFF8E8B84),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ),
              TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: LensColors.primary,
                unselectedLabelColor: const Color(0xFF8E8B84),
                indicatorColor: LensColors.primary,
                dividerColor: const Color(0xFF2A2A2E),
                tabs: [
                  for (final title in editTitles)
                    Tab(text: LensLocalizations.text(title)),
                ],
              ),
              if (_loading)
                const LinearProgressIndicator(
                  color: LensColors.primary,
                  minHeight: 2,
                ),
              Expanded(child: TabBarView(children: editViews)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFFF6B6B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Column(
                  children: [
                    if (_busy)
                      UploadProgressMeter(progress: _submitProgress),
                    SizedBox(
                  height: 54,
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _continue,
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
                        ? Text(
                            uploadPercentLabel(_submitProgress),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          )
                        : Text(
                            LensLocalizations.text('Save changes'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return PopScope<void>(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _step == 0) {
          return;
        }
        _goBack();
      },
      child: RegisterScaffold(
        title: _wizardTitle,
        subtitle: _wizardSubtitle,
        step: _wizardStep,
        total: _wizardTotal,
        busy: _busy,
        uploadProgress: _busy && _step == 5 ? _submitProgress : null,
        error: _error,
        onBack: _goBack,
        onContinue: _continue,
        continueLabel: _step == 5 ? 'Create account' : 'Continue',
        child: switch (_step) {
          0 => _identity(),
          1 => _typeProfile(),
          2 => _projectsStep(),
          3 => _pricing(),
          4 => _calendarStep(),
          _ => _payout(),
        },
      ),
    );
  }

  Widget _scroll(Widget child) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: child,
    );
  }

  int? _followers(TextEditingController controller) {
    final digits = controller.text.trim();
    if (digits.isEmpty) {
      return null;
    }
    return int.tryParse(digits);
  }

  Widget _socialAccount({
    required String title,
    required TextEditingController link,
    required TextEditingController followers,
    required IconData icon,
    required String linkHint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LensLocalizations.text(title),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        RegisterField(
          controller: link,
          hint: linkHint,
          icon: icon,
          keyboard: TextInputType.url,
        ),
        const SizedBox(height: 8),
        RegisterField(
          controller: followers,
          hint: 'Number of followers *',
          icon: Icons.groups_outlined,
          keyboard: TextInputType.number,
          digitsOnly: true,
          maxLength: 12,
        ),
      ],
    );
  }

  Widget _identity() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RegisterField(
          controller: _name,
          hint: 'Full name *',
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 12),
        RegisterField(
          controller: _displayName,
          hint: 'Nickname *',
          icon: Icons.badge_outlined,
        ),
        const SizedBox(height: 12),
        RegisterField(
          controller: _email,
          hint: 'Email *',
          icon: Icons.mail_outline_rounded,
          keyboard: TextInputType.emailAddress,
        ),
        if (!_editing) ...[
          const SizedBox(height: 12),
          RegisterEmailVerify(
            key: ValueKey(_verifiedEmail),
            email: _email,
            role: 'vendor',
            verified: _emailVerified,
            onStatus: (value) {
              if (value == null) {
                setState(() => _error = null);
              } else {
                _showValidationError(value);
              }
            },
            onVerified: (token) => setState(() {
              _emailVerified = true;
              _emailToken = token;
              _verifiedEmail = _email.text.trim().toLowerCase();
              _error = null;
            }),
          ),
        ],
        const SizedBox(height: 12),
        RegisterField(
          controller: _phone,
          hint: 'Phone 010 / 011 / 012 / 015 *',
          icon: Icons.phone_outlined,
          keyboard: TextInputType.phone,
          digitsOnly: true,
          maxLength: 11,
          borderColor: !_editing && _phoneError != null
              ? const Color(0xFFFF6B6B)
              : null,
          suffix: _editing
              ? null
              : (_checkingPhone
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
                                : null))),
        ),
        if (!_editing && _phoneError != null) ...[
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
        RegisterField(
          controller: _whatsapp,
          hint: 'WhatsApp 010 / 011 / 012 / 015 *',
          icon: Icons.chat_outlined,
          keyboard: TextInputType.phone,
          digitsOnly: true,
          maxLength: 11,
        ),
        if (!_editing) ...[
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
        ],
        const SizedBox(height: 18),
        Text(
          LensLocalizations.text('Vendor type *'),
          style: TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choosing a type loads the matching Type profile — the same filter-screen fields clients use in the app.',
          style: TextStyle(
            color: Color(0xFF8E8B84),
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 8),
        RegisterDropdown(
          value: _vendorType,
          options: _catalog.typeChoices,
          hint: 'Select vendor type *',
          onChanged: (value) => setState(() {
            _vendorType = value;
            final models = _catalog.specFor(value).resolvedModels;
            _pricingModelId = models.isNotEmpty ? models.first.id : null;
          }),
        ),
        if (!_followersOnlyType) ...[
          const SizedBox(height: 18),
          Text(
            LensLocalizations.text('Instagram *'),
            style: TextStyle(
              color: Color(0xFFB0ABA3),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Used for admin review only — not shown on your public vendor profile.',
            style: TextStyle(
              color: Color(0xFF8E8B84),
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          RegisterField(
            controller: _instagram,
            hint: 'Instagram link *',
            icon: Icons.camera_alt_outlined,
            keyboard: TextInputType.url,
          ),
        ],
        if (_followersOnlyType) ...[
          const SizedBox(height: 18),
          Text(
            LensLocalizations.text('Social reach *'),
            style: TextStyle(
              color: Color(0xFFB0ABA3),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Add Instagram followers and link, plus TikTok and Facebook links with counts.',
            style: TextStyle(
              color: Color(0xFF8E8B84),
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          RegisterField(
            controller: _instagramFollowers,
            hint: 'Number of Instagram followers *',
            keyboard: TextInputType.number,
          ),
          const SizedBox(height: 14),
          RegisterField(
            controller: _instagram,
            hint: 'Instagram link *',
            icon: Icons.camera_alt_outlined,
            keyboard: TextInputType.url,
          ),
          const SizedBox(height: 14),
          _socialAccount(
            title: 'TikTok *',
            link: _tiktok,
            followers: _tiktokFollowers,
            icon: Icons.music_note_outlined,
            linkHint: 'TikTok link *',
          ),
          const SizedBox(height: 14),
          _socialAccount(
            title: 'Facebook *',
            link: _facebook,
            followers: _facebookFollowers,
            icon: Icons.facebook_outlined,
            linkHint: 'Facebook link *',
          ),
        ],
        const SizedBox(height: 14),
        _imageField(
          label: 'Personal photo *',
          hint: 'Required. Same avatar used on the admin Identity tab.',
          icon: Icons.person_outline_rounded,
          file: _profilePhoto,
          url: _profilePhotoUrl,
          height: 140,
          onPick: (file) => setState(() => _profilePhoto = file),
        ),
        const SizedBox(height: 12),
        _imageField(
          label: 'National ID card *',
          hint: 'Required. Front of the Egyptian national ID for verification.',
          icon: Icons.badge_outlined,
          file: _nationalId,
          url: _nationalIdUrl,
          height: 160,
          onPick: (file) => setState(() => _nationalId = file),
        ),
        const SizedBox(height: 12),
        _imageField(
          label: 'Cover image *',
          hint: 'Required. Marketplace cover used on the admin Identity tab.',
          icon: Icons.photo_outlined,
          file: _coverImage,
          url: _coverImageUrl,
          height: 170,
          onPick: (file) => setState(() => _coverImage = file),
        ),
        const SizedBox(height: 12),
        _dateField(),
        if (_dob != null) ...[
          const SizedBox(height: 8),
          Text(
            'Age ${_ageYears()} years',
            style: const TextStyle(
              color: Color(0xFF8E8B84),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 12),
        RegisterField(
          controller: _yearsExperience,
          hint: 'Years of experience *',
          icon: Icons.timeline_outlined,
          keyboard: TextInputType.number,
          digitsOnly: true,
          maxLength: 2,
        ),
        const SizedBox(height: 12),
        RegisterField(controller: _bio, hint: 'About *', maxLines: 4),
        const SizedBox(height: 12),
        RegisterDropdown(
          value: _cityId,
          options: _catalog.cityChoices,
          hint: 'Home governorate *',
          onChanged: (value) => setState(() => _cityId = value),
        ),
        const SizedBox(height: 12),
        RegisterField(
          controller: _address,
          hint: 'Address *',
          icon: Icons.location_on_outlined,
          maxLines: 2,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: Text(
              'OR',
              style: TextStyle(
                color: Color(0xFF8E8B84),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        _mapAddressTile(),
      ],
    );
  }

  Widget _typeProfile() {
    if ((_vendorType ?? '').isEmpty) {
      return const Text(
        'Choose a vendor type on Identity. Matching portfolio, gear, and specialty fields will appear here.',
        style: TextStyle(color: Color(0xFFB0ABA3), height: 1.4),
      );
    }
    if (_followersOnlyType) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Social reach',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'For Bloggers & Instructors, enter Instagram, TikTok, and Facebook links with follower counts on the Identity tab. No gear or equipment fields are required here.',
            style: TextStyle(color: Color(0xFFB0ABA3), height: 1.4),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final field in _spec.fields) ...[
          Text(
            LensLocalizations.text('${field.label} *'),
            style: const TextStyle(
              color: Color(0xFFB0ABA3),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          _dynamicField(field),
          const SizedBox(height: 14),
        ],
        Text(
          'Every Type profile field is required. Add a portfolio under $_projectsStepTitle next.',
          style: TextStyle(
            color: Color(0xFF8E8B84),
            fontSize: 13,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _projectsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _isLocationPortfolio
              ? 'Add photos of your previous locations.'
              : (_isVoiceOverType
                    ? 'Add files from your previous work. You can select several files at once. Photos, videos, and voice samples are detected automatically.'
                    : 'Add files from your previous work. You can select several files at once. Photos and videos are detected automatically.'),
          style: const TextStyle(color: Color(0xFFB0ABA3), height: 1.35),
        ),
        const SizedBox(height: 14),
        for (var index = 0; index < _projects.length; index++) ...[
          _projectCard(_projects[index], index),
          const SizedBox(height: 12),
        ],
        OutlinedButton.icon(
          onPressed: () => setState(
            () => _projects.add(
              _ProjectDraft()..type = _isVoiceOverType ? 'audio' : 'image',
            ),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(_addProjectLabel),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Color(0xFF2E2A26)),
            backgroundColor: const Color(0xFF141210),
            shape: const StadiumBorder(),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ],
    );
  }

  Widget _projectCard(_ProjectDraft project, int index) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xE6121214),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF2A2A2E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${_isLocationPortfolio ? 'Location' : 'Project'} ${index + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => setState(() {
                  project.dispose();
                  _projects.removeAt(index);
                }),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFF8E8B84),
                ),
              ),
            ],
          ),
          RegisterField(
            controller: project.title,
            hint: _isLocationPortfolio ? 'Location name' : 'Project title',
          ),
          if (_vendorType == 'studio') ...[
            const SizedBox(height: 12),
            RegisterDropdown(
              value: project.location,
              options: [
                for (final label in BookProjectCatalog.studioLocationOptions)
                  CatalogOption(id: label, label: label),
              ],
              hint: 'Location',
              onChanged: (value) => setState(() => project.location = value),
            ),
          ],
          const SizedBox(height: 12),
          _mediaButton(
            label: project.files.isEmpty && project.existing.isEmpty
                ? 'Add file'
                : 'Add more files',
            icon: Icons.attach_file_rounded,
            onTap: () => _pickProjectFiles(project),
          ),
          if (project.files.any((file) => file.uploading)) ...[
            const SizedBox(height: 10),
            _projectUploadMeter(project),
          ],
          const SizedBox(height: 12),
          RegisterField(
            controller: project.url,
            hint: 'Sample URL (optional)',
            keyboard: TextInputType.url,
          ),
          if (project.existing.isNotEmpty || project.files.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (
                  var fileIndex = 0;
                  fileIndex < project.existing.length;
                  fileIndex++
                )
                  _existingChip(project, fileIndex),
                for (
                  var fileIndex = 0;
                  fileIndex < project.files.length;
                  fileIndex++
                )
                  _fileChip(project, fileIndex),
              ],
            ),
          ],
          if (_hasProjectCoverChoices(project)) ...[
            const SizedBox(height: 12),
            _projectCoverChoices(project),
          ],
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: project.featured,
            onChanged: (value) => setState(() => project.featured = value),
            activeThumbColor: LensColors.primary,
            title: const Text(
              'Feature this project',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pricing() {
    if (_pricingModels.isEmpty) {
      return const Text(
        'This vendor type has no pricing model yet. Admin must add a Pricing model and select this vendor type.',
        style: TextStyle(color: Color(0xFFB0ABA3), height: 1.4),
      );
    }
    final selected = _selectedPricing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LensLocalizations.text('Pricing model'),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        RegisterChoiceChips(
          options: [
            for (final model in _pricingModels)
              CatalogOption(id: model.id, label: model.name),
          ],
          selected: selected?.id,
          hint: 'Pricing model',
          onSelect: (value) => setState(() => _pricingModelId = value),
        ),
        const SizedBox(height: 16),
        if (selected == null)
          const Text(
            'Choose the pricing model for this vendor type, then fill the amounts.',
            style: TextStyle(color: Color(0xFFB0ABA3), height: 1.4),
          )
        else ...[
          for (final field in selected.fields) ...[
            Text(
              LensLocalizations.text(field.label),
              style: const TextStyle(
                color: Color(0xFFB0ABA3),
                fontWeight: FontWeight.w600,
              ),
            ),
            if ((field.helper ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                LensLocalizations.text(field.helper!),
                style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 13),
              ),
            ],
            const SizedBox(height: 8),
            _dynamicField(field),
            const SizedBox(height: 14),
          ],
        ],
      ],
    );
  }

  bool _hasProjectCoverChoices(_ProjectDraft project) {
    return project.existing.any((file) => file.kind == 'image') ||
        project.files.any(
          (file) => file.error == null && _isImageFile(file.file),
        );
  }

  Widget _projectCoverChoices(_ProjectDraft project) {
    final existingPhotos = project.existing
        .where((file) => file.kind == 'image')
        .toList();
    final newPhotoIndexes = [
      for (var index = 0; index < project.files.length; index++)
        if (project.files[index].error == null &&
            _isImageFile(project.files[index].file))
          index,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose a gallery photo as Photo cover',
          style: TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final file in existingPhotos)
              ChoiceChip(
                label: Text(file.name),
                selected:
                    project.coverFileIndex == null &&
                    project.coverId == file.id,
                onSelected: (_) => setState(() {
                  project.coverId = file.id;
                  project.coverFileIndex = null;
                }),
              ),
            for (final index in newPhotoIndexes)
              ChoiceChip(
                label: Text(project.files[index].name),
                selected:
                    project.coverId == null && project.coverFileIndex == index,
                onSelected: (_) => setState(() {
                  project.coverId = null;
                  project.coverFileIndex = index;
                }),
              ),
          ],
        ),
      ],
    );
  }

  bool _isImageFile(XFile file) {
    if (file.mimeType?.startsWith('image/') == true) {
      return true;
    }

    final name = file.name.toLowerCase();
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.webp') ||
        name.endsWith('.heic') ||
        name.endsWith('.gif');
  }

  bool _isVideoFile(XFile file) {
    if (file.mimeType?.startsWith('video/') == true) {
      return true;
    }

    final name = file.name.toLowerCase();
    return name.endsWith('.mp4') ||
        name.endsWith('.mov') ||
        name.endsWith('.m4v') ||
        name.endsWith('.webm') ||
        name.endsWith('.avi') ||
        name.endsWith('.mkv') ||
        name.endsWith('.3gp');
  }

  bool _isAudioFile(XFile file) {
    if (file.mimeType?.startsWith('audio/') == true) {
      return true;
    }

    final name = file.name.toLowerCase();
    return name.endsWith('.mp3') ||
        name.endsWith('.m4a') ||
        name.endsWith('.wav') ||
        name.endsWith('.aac') ||
        name.endsWith('.ogg') ||
        name.endsWith('.caf');
  }

  String _detectedProjectType(_ProjectDraft project) {
    final hasAudio =
        project.existing.any((file) => file.kind == 'audio') ||
        project.files.any((file) => _isAudioFile(file.file));
    final hasVideo =
        project.existing.any((file) => file.kind == 'video') ||
        project.files.any((file) => _isVideoFile(file.file));
    if (hasVideo) {
      return 'video';
    }
    if (hasAudio) {
      return 'audio';
    }
    return 'image';
  }

  void _syncProjectType(_ProjectDraft project) {
    project.type = _detectedProjectType(project);
  }

  Widget _mediaButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(LensLocalizations.text(label)),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFF2E2A26)),
        backgroundColor: const Color(0xFF141210),
        shape: const StadiumBorder(),
        minimumSize: const Size.fromHeight(48),
      ),
    );
  }

  Widget _fileChip(_ProjectDraft project, int index) {
    final staged = project.files[index];
    return GestureDetector(
      onTap: () => _removeProjectFile(project, index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1A120C),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: staged.error != null
                ? const Color(0xFFFF6B6B)
                : LensColors.primary,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (staged.uploading)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  value: staged.progress > 0 ? staged.progress.clamp(0, 1) : null,
                  strokeWidth: 2,
                  color: LensColors.primary,
                ),
              )
            else
              Icon(
                staged.error != null
                    ? Icons.error_outline_rounded
                    : switch (project.type) {
                        'video' => Icons.videocam_outlined,
                        'audio' => Icons.mic_none_rounded,
                        _ => Icons.image_outlined,
                      },
                color: staged.error != null
                    ? const Color(0xFFFF6B6B)
                    : LensColors.primary,
                size: 16,
              ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                staged.uploading
                    ? LensLocalizations.text(
                        'Uploading {percent}%',
                      ).replaceAll(
                        '{percent}',
                        '${(staged.progress * 100).clamp(0, 100).floor()}',
                      )
                    : staged.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: staged.error != null
                      ? const Color(0xFFFF6B6B)
                      : LensColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              key: Key('remove-project-file-$index'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _removeProjectFile(project, index),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.close_rounded,
                  color: staged.error != null
                      ? const Color(0xFFFF6B6B)
                      : LensColors.primary,
                  size: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _existingChip(_ProjectDraft project, int index) {
    final file = project.existing[index];
    return GestureDetector(
      onTap: () => setState(() {
        project.existing.removeAt(index);
        project.ids.remove(file.id);
        if (project.coverId == file.id) {
          project.coverId = null;
          project.coverFileIndex = null;
          _selectFirstProjectCover(project);
        }
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1A120C),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: LensColors.primary),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              switch (file.kind) {
                'video' => Icons.videocam_outlined,
                'audio' => Icons.mic_none_rounded,
                _ => Icons.image_outlined,
              },
              color: LensColors.primary,
              size: 16,
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                file.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: LensColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.close_rounded,
              color: LensColors.primary,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickProjectFiles(_ProjectDraft project) async {
    final picked = widget.pickProjectMedia != null
        ? await widget.pickProjectMedia!()
        : await _pickMultipleProjectMedia();
    if (picked.isEmpty) {
      return;
    }

    setState(() => _error = null);
    final failures = <String>[];
    for (final file in picked) {
      final staged = _StagedMedia(file);
      setState(() {
        project.files.add(staged);
        if (_isImageFile(file) &&
            project.coverId == null &&
            project.coverFileIndex == null) {
          _selectFirstProjectCover(project);
        }
        _syncProjectType(project);
      });
      final failure = await _uploadStaged(project, staged);
      if (failure != null) {
        failures.add(
          LensLocalizations.text('Could not upload {file}: {reason}')
              .replaceAll('{file}', staged.name)
              .replaceAll('{reason}', LensLocalizations.text(failure)),
        );
      }
    }
    if (failures.isNotEmpty && mounted) {
      await _showValidationError(failures.join('\n'));
    }
  }

  Future<List<XFile>> _pickMultipleProjectMedia() async {
    try {
      return await ImagePicker().pickMultipleMedia(imageQuality: 85);
    } catch (_) {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.media,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) {
        return const [];
      }
      final picked = <XFile>[];
      for (final file in result.files) {
        if (file.path != null && file.path!.isNotEmpty) {
          picked.add(
            XFile(
              file.path!,
              mimeType: file.extension == null
                  ? null
                  : _mimeForExtension(file.extension!),
              name: file.name,
            ),
          );
        } else if (file.bytes != null) {
          picked.add(
            XFile.fromData(
              file.bytes!,
              name: file.name,
              mimeType: file.extension == null
                  ? null
                  : _mimeForExtension(file.extension!),
            ),
          );
        }
      }
      return picked;
    }
  }

  String _mimeForExtension(String extension) {
    final ext = extension.toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      'gif' => 'image/gif',
      'mp4' => 'video/mp4',
      'mov' => 'video/quicktime',
      'm4v' => 'video/x-m4v',
      'webm' => 'video/webm',
      'avi' => 'video/x-msvideo',
      'mkv' => 'video/x-matroska',
      '3gp' => 'video/3gpp',
      'mp3' => 'audio/mpeg',
      'm4a' => 'audio/mp4',
      'wav' => 'audio/wav',
      'aac' => 'audio/aac',
      'ogg' => 'audio/ogg',
      'caf' => 'audio/x-caf',
      _ => 'application/octet-stream',
    };
  }

  void _removeProjectFile(_ProjectDraft project, int index) {
    if (index < 0 || index >= project.files.length) {
      return;
    }
    setState(() {
      final removed = project.files.removeAt(index);
      removed.cancelled = true;
      final coverIndex = project.coverFileIndex;
      if (coverIndex == index) {
        project.coverFileIndex = null;
        _selectFirstProjectCover(project);
      } else if (coverIndex != null && coverIndex > index) {
        project.coverFileIndex = coverIndex - 1;
      }
      _syncProjectType(project);
    });
  }

  void _removeStagedFile(_ProjectDraft project, _StagedMedia staged) {
    final index = project.files.indexOf(staged);
    if (index >= 0) {
      _removeProjectFile(project, index);
    }
  }

  void _selectFirstProjectCover(_ProjectDraft project) {
    final existingImage = project.existing.where(
      (file) => file.kind == 'image',
    );
    if (existingImage.isNotEmpty) {
      project.coverId = existingImage.first.id;
      return;
    }

    final imageIndex = project.files.indexWhere(
      (file) => file.error == null && _isImageFile(file.file),
    );
    project.coverId = null;
    project.coverFileIndex = imageIndex >= 0 ? imageIndex : null;
  }

  Widget _projectUploadMeter(_ProjectDraft project) {
    final uploading = project.files.where((file) => file.uploading).toList();
    final progress = uploading.isEmpty
        ? 0.0
        : uploading
                .map((file) => file.progress.clamp(0.0, 1.0))
                .reduce((a, b) => a + b) /
            uploading.length;
    final percent = (progress * 100).clamp(0, 100).floor();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            key: const Key('project-upload-progress'),
            value: progress > 0 ? progress : null,
            minHeight: 8,
            color: LensColors.primary,
            backgroundColor: const Color(0xFF2A2A2E),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          LensLocalizations.text(
            'Uploading {percent}%',
          ).replaceAll('{percent}', '$percent'),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Future<String?> _uploadStaged(
    _ProjectDraft project,
    _StagedMedia staged,
  ) async {
    if (!LensConfig.useNetwork) {
      setState(() {
        staged.uploading = true;
        staged.progress = 0;
        staged.error = null;
      });
      for (var step = 1; step <= 10; step++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        if (!mounted || staged.cancelled || !project.files.contains(staged)) {
          return null;
        }
        setState(() => staged.progress = step / 10);
      }
      if (!mounted || staged.cancelled || !project.files.contains(staged)) {
        return null;
      }
      setState(() {
        staged.uploading = false;
        staged.progress = 1;
        staged.error = null;
      });
      return null;
    }
    setState(() {
      staged.uploading = true;
      staged.progress = 0;
      staged.error = null;
    });
    var lastPercent = -1;
    try {
      var path = staged.file.path;
      if (path.isEmpty || !File(path).existsSync()) {
        final dir = await Directory.systemTemp.createTemp('lens-up');
        final safeName = staged.name.split(RegExp(r'[/\\]')).last.trim();
        path = '${dir.path}/${safeName.isEmpty ? 'upload' : safeName}';
        await staged.file.saveTo(path);
      }
      final result = await _api.uploadFile(
        '/app/auth/register-media',
        filePath: path,
        filename: staged.name,
        fields: {'kind': _detectedProjectType(project)},
        onProgress: (sent, total) {
          if (!mounted ||
              staged.cancelled ||
              !project.files.contains(staged) ||
              total <= 0) {
            return;
          }
          final percent = ((sent / total) * 100).floor();
          if (percent == lastPercent) {
            return;
          }
          lastPercent = percent;
          setState(() => staged.progress = (sent / total).clamp(0, 1));
        },
      );
      if (!mounted || staged.cancelled || !project.files.contains(staged)) {
        return null;
      }
      final token = result['token']?.toString();
      if (token == null || token.isEmpty) {
        staged.uploading = false;
        staged.error = 'Upload failed';
        _removeStagedFile(project, staged);
        return 'Upload failed';
      }
      setState(() {
        staged.token = token;
        staged.uploading = false;
        staged.progress = 1;
        staged.error = null;
      });
      return null;
    } catch (error) {
      if (!mounted || staged.cancelled || !project.files.contains(staged)) {
        return null;
      }
      final message = error
          .toString()
          .replaceFirst('Exception: ', '')
          .replaceFirst('ApiException: ', '')
          .trim();
      final reason = message.isEmpty ? 'Upload failed' : message;
      staged.uploading = false;
      staged.error = reason;
      _removeStagedFile(project, staged);
      return reason;
    }
  }

  List<CatalogOption> _optionsFor(RegisterFieldSpec field) {
    // Egyptian Cities / UGC cities: always use full governorates from API bootstrap.
    if (field.key == 'filter.food_cities' || field.key == 'filter.ugc_cities') {
      final cities = _catalog.cityChoices;
      if (cities.isNotEmpty) {
        final prefix = field.key == 'filter.ugc_cities'
            ? 'ugc-city-'
            : 'food-city-';
        return [
          for (final city in cities)
            CatalogOption(
              id: '$prefix${_optionSlug(city.label)}',
              label: city.label,
            ),
        ];
      }
    }
    if (field.key == 'filter.model_age') {
      return RegisterCatalog.agesForGender(
        _selectedGenderId(),
        source: field.options,
      );
    }
    if (field.key == 'filter.ugc_age') {
      return RegisterCatalog.agesForGender(
        _selectedUgcGenderId(),
        source: field.options,
      );
    }
    if (field.key == 'filter.model_height') {
      return RegisterCatalog.heightsForAge(
        genderId: _selectedGenderId(),
        ageId: _selectedAgeId(),
        source: field.options,
      );
    }
    if (field.key == 'filter.model_shoes') {
      return RegisterCatalog.shoesForAge(
        genderId: _selectedGenderId(),
        ageId: _selectedAgeId(),
        source: field.options,
      );
    }
    return field.options;
  }

  String? _selectedGenderId() {
    final values = _list('filter.model_identity');
    return values.isEmpty ? null : values.first;
  }

  String? _selectedUgcGenderId() {
    final values = _list('filter.ugc_gender');
    return values.isEmpty ? null : values.first;
  }

  String? _selectedAgeId() {
    final values = _list('filter.model_age');
    return values.isEmpty ? null : values.first;
  }

  void _clearIfNotAllowed(String key, Set<String> allowed) {
    final current = _list(key);
    if (current.isNotEmpty && !allowed.contains(current.first)) {
      _lists[key] = [];
    }
  }

  void _syncModelSizeChoices() {
    final gender = _selectedGenderId();
    final age = _selectedAgeId();
    _clearIfNotAllowed(
      'filter.model_height',
      RegisterCatalog.heightsForAge(
        genderId: gender,
        ageId: age,
      ).map((item) => item.id).toSet(),
    );
    _clearIfNotAllowed(
      'filter.model_shoes',
      RegisterCatalog.shoesForAge(
        genderId: gender,
        ageId: age,
      ).map((item) => item.id).toSet(),
    );
  }

  void _onGenderSelected(String value) {
    setState(() {
      _lists['filter.model_identity'] = [value];
      final ages = RegisterCatalog.agesForGender(value);
      final allowed = ages.map((item) => item.id).toSet();
      final currentAge = _list('filter.model_age');
      if (currentAge.isNotEmpty && !allowed.contains(currentAge.first)) {
        _lists['filter.model_age'] = [];
      }
      _syncModelSizeChoices();
    });
  }

  void _onUgcGenderSelected(String value) {
    setState(() {
      _lists['filter.ugc_gender'] = [value];
      final source = _spec.fields
          .where((field) => field.key == 'filter.ugc_age')
          .expand((field) => field.options)
          .toList();
      final allowed = RegisterCatalog.agesForGender(
        value,
        source: source.isEmpty ? null : source,
      ).map((item) => item.id).toSet();
      final currentAge = _list('filter.ugc_age');
      if (currentAge.isNotEmpty && !allowed.contains(currentAge.first)) {
        _lists['filter.ugc_age'] = [];
      }
    });
  }

  void _onAgeSelected(String value) {
    setState(() {
      _lists['filter.model_age'] = [value];
      _syncModelSizeChoices();
    });
  }

  String _optionSlug(String label) {
    return label
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  Widget _dynamicField(RegisterFieldSpec field) {
    return switch (field.type) {
      'choice' => RegisterChoiceChips(
        options: _optionsFor(field),
        selected: _list(field.key).isEmpty ? null : _list(field.key).first,
        hint: field.label,
        onSelect: (value) {
          if (field.key == 'filter.model_identity') {
            _onGenderSelected(value);
            return;
          }
          if (field.key == 'filter.ugc_gender') {
            _onUgcGenderSelected(value);
            return;
          }
          if (field.key == 'filter.model_age') {
            _onAgeSelected(value);
            return;
          }
          setState(() => _lists[field.key] = [value]);
        },
      ),
      'select' => RegisterDropdown(
        value: _list(field.key).isEmpty ? null : _list(field.key).first,
        options: _optionsFor(field),
        hint: field.label,
        onChanged: (value) {
          if (value == null) {
            return;
          }
          setState(() => _lists[field.key] = [value]);
        },
      ),
      'multi' => RegisterMultiChips(
        options: _optionsFor(field),
        selected: _list(field.key),
        hint: field.label,
        onChanged: (value) => setState(() => _lists[field.key] = value),
      ),
      'tags' => RegisterTagField(
        values: _list(field.key),
        hint: field.placeholder ?? field.label,
        onChanged: (value) => setState(() => _lists[field.key] = value),
      ),
      'textarea' => RegisterField(
        controller: _text(field.key),
        hint: field.placeholder ?? field.label,
        maxLines: 4,
      ),
      'number' => RegisterField(
        controller: _text(field.key),
        hint: field.prefix == null
            ? (field.placeholder ?? field.label)
            : '${field.prefix} ${field.label}',
        keyboard: const TextInputType.numberWithOptions(decimal: true),
      ),
      'url' => RegisterField(
        controller: _text(field.key),
        hint: field.placeholder ?? field.label,
        keyboard: TextInputType.url,
      ),
      _ => RegisterField(
        controller: _text(field.key),
        hint: field.placeholder ?? field.label,
      ),
    };
  }

  Widget _calendarStep() {
    final openCount = _weekDays.where((day) => day.open).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Open each weekday and set the available time. Clients can book inside these windows for the next 4 weeks.',
          style: TextStyle(
            color: Color(0xFF8E8B84),
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '$openCount open day${openCount == 1 ? '' : 's'} · publishes $_weeksAhead weeks ahead',
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 14),
        for (final day in _weekDays) ...[
          _weekDayCard(day),
          const SizedBox(height: 10),
        ],
        if (_slots.any((slot) => slot.locked)) ...[
          const SizedBox(height: 8),
          const Text(
            'Booked slots stay locked and are kept with your weekly hours.',
            style: TextStyle(
              color: Color(0xFF8E8B84),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ],
    );
  }

  Widget _weekDayCard(_WeekDayDraft day) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141416),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: day.open
              ? LensColors.primary.withValues(alpha: 0.55)
              : const Color(0xFF2A2A2E),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      day.full,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      day.open ? 'Open for booking' : 'Closed',
                      style: TextStyle(
                        color: day.open
                            ? const Color(0xFF7DCE9A)
                            : const Color(0xFF8E8B84),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: () => setState(() {
                  day.open = !day.open;
                  if (day.open && day.windows.isEmpty) {
                    day.windows.add(_TimeWindow(start: '10:00', end: '18:00'));
                  }
                }),
                style: FilledButton.styleFrom(
                  backgroundColor: day.open
                      ? const Color(0xFF1A120C)
                      : LensColors.primary,
                  foregroundColor: day.open ? LensColors.primary : Colors.white,
                  side: day.open
                      ? const BorderSide(color: LensColors.primary)
                      : BorderSide.none,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                child: Text(
                  day.open ? 'Close day' : 'Open day',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          if (day.open) ...[
            const SizedBox(height: 12),
            const Text(
              'Available times',
              style: TextStyle(
                color: Color(0xFFB0ABA3),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < day.windows.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: RegisterDropdown(
                      value: day.windows[i].start,
                      options: _timeChoices,
                      hint: 'From',
                      onChanged: (value) => setState(
                        () => day.windows[i].start =
                            value ?? day.windows[i].start,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      '→',
                      style: TextStyle(
                        color: Color(0xFF8E8B84),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: RegisterDropdown(
                      value: day.windows[i].end,
                      options: _timeChoices,
                      hint: 'To',
                      onChanged: (value) => setState(
                        () => day.windows[i].end = value ?? day.windows[i].end,
                      ),
                    ),
                  ),
                  if (day.windows.length > 1) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => setState(() => day.windows.removeAt(i)),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Color(0xFF8E8B84),
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => setState(
                () =>
                    day.windows.add(_TimeWindow(start: '14:00', end: '18:00')),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text(
                'Add From → To',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: LensColors.primary,
                side: const BorderSide(color: LensColors.primary),
                shape: const StadiumBorder(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _payout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LensLocalizations.text('Payout method *'),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        RegisterChoiceChips(
          options: const [
            CatalogOption(id: 'bank', label: 'Bank account'),
            CatalogOption(id: 'wallet', label: 'Mobile wallet'),
            CatalogOption(id: 'paypal', label: 'PayPal'),
          ],
          selected: _payoutMethod,
          hint: 'Payout method',
          onSelect: (value) => setState(() => _payoutMethod = value),
        ),
        const SizedBox(height: 16),
        if (_payoutMethod == 'bank') ...[
          RegisterDropdown(
            value: _bankName,
            options: _catalog.bankChoices,
            hint: 'Bank',
            onChanged: (value) => setState(() => _bankName = value),
          ),
          const SizedBox(height: 12),
          RegisterDropdown(
            value: _accountType,
            options: const [
              CatalogOption(id: 'current', label: 'Current'),
              CatalogOption(id: 'savings', label: 'Savings'),
            ],
            hint: 'Account type',
            onChanged: (value) => setState(() => _accountType = value),
          ),
          const SizedBox(height: 12),
          RegisterField(controller: _holder, hint: 'Account holder name'),
          const SizedBox(height: 12),
          RegisterField(
            controller: _accountNumber,
            hint: 'Account number',
            keyboard: TextInputType.number,
          ),
          const SizedBox(height: 12),
          RegisterField(controller: _iban, hint: 'IBAN'),
          const SizedBox(height: 12),
          RegisterField(controller: _swift, hint: 'SWIFT / BIC'),
          const SizedBox(height: 12),
          RegisterField(controller: _branch, hint: 'Branch name'),
          const SizedBox(height: 12),
          RegisterField(controller: _branchCode, hint: 'Branch code'),
        ] else if (_payoutMethod == 'wallet') ...[
          RegisterField(
            controller: _walletPhone,
            hint: 'Wallet phone 010 / 011 / 012 / 015',
            keyboard: TextInputType.phone,
            digitsOnly: true,
            maxLength: 11,
          ),
          const SizedBox(height: 12),
          const Text(
            'Wallet issued by',
            style: TextStyle(
              color: Color(0xFFB0ABA3),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          RegisterChoiceChips(
            options: const [
              CatalogOption(id: 'telecom', label: 'Egyptian telecom company'),
              CatalogOption(id: 'bank', label: 'Bank'),
            ],
            selected: _walletNetwork,
            hint: 'Wallet issued by',
            onSelect: (value) => setState(() => _walletNetwork = value),
          ),
          const SizedBox(height: 12),
          if (_walletNetwork == 'telecom')
            RegisterDropdown(
              value: _walletTelecom,
              options: _catalog.telecomChoices,
              hint: 'Telecom company',
              onChanged: (value) => setState(() => _walletTelecom = value),
            ),
          if (_walletNetwork == 'bank')
            RegisterDropdown(
              value: _walletBank,
              options: _catalog.bankChoices,
              hint: 'Bank',
              onChanged: (value) => setState(() => _walletBank = value),
            ),
        ] else if (_payoutMethod == 'paypal') ...[
          RegisterField(
            controller: _paypalEmail,
            hint: 'PayPal email',
            keyboard: TextInputType.emailAddress,
          ),
          const SizedBox(height: 12),
          RegisterField(controller: _paypalName, hint: 'PayPal account name'),
        ],
        if (_payoutMethod != null) ...[
          const SizedBox(height: 12),
          RegisterField(
            controller: _transferNotes,
            hint: 'Other transfer details',
            maxLines: 3,
          ),
        ],
      ],
    );
  }

  int _ageYears() {
    final dob = _dob;
    if (dob == null) {
      return 0;
    }
    final now = DateTime.now();
    var years = now.year - dob.year;
    if (DateTime(now.year, dob.month, dob.day).isAfter(now)) {
      years -= 1;
    }
    return years;
  }

  Future<void> _pickMapAddress() async {
    final pin = await Navigator.of(context).push<PickedMapLocation>(
      MaterialPageRoute(
        builder: (_) => BookMapPickerPage(
          initial: _latitude != null && _longitude != null
              ? PickedMapLocation(
                  label: _address.text.trim().isEmpty
                      ? 'Pinned location'
                      : _address.text.trim(),
                  latitude: _latitude!,
                  longitude: _longitude!,
                )
              : null,
        ),
      ),
    );
    if (pin == null || !mounted) {
      return;
    }
    setState(() {
      _address.text = pin.label;
      _latitude = pin.latitude;
      _longitude = pin.longitude;
    });
  }

  Future<void> _pickIdentityImage(ValueChanged<XFile> onPicked) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF141416),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Add photo',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: LensColors.primary,
                ),
                title: const Text(
                  'Take a photo',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: LensColors.primary,
                ),
                title: const Text(
                  'Choose from gallery',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        );
      },
    );
    if (source == null) {
      return;
    }
    try {
      // Keep under server upload limits so National ID / Cover actually persist.
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 65,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) {
        return;
      }
      onPicked(picked);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open the photo picker on this device.',
        );
      }
    }
  }

  Widget _mapAddressTile() {
    final hasPin = _latitude != null && _longitude != null;
    return Material(
      color: const Color(0xE6121214),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: _pickMapAddress,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              const Icon(Icons.map_outlined, color: LensColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasPin
                          ? (_address.text.trim().isEmpty
                                ? 'Pinned location'
                                : _address.text.trim())
                          : 'Pin address on Google Maps (optional)',
                      style: TextStyle(
                        color: hasPin ? Colors.white : const Color(0xFF8E8B84),
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _latitude == null || _longitude == null
                          ? 'Optional: pin your address on Google Maps instead.'
                          : '${_latitude!.toStringAsFixed(5)}, ${_longitude!.toStringAsFixed(5)}',
                      style: const TextStyle(
                        color: Color(0xFF8E8B84),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF8E8B84)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageField({
    required String label,
    required String hint,
    required IconData icon,
    required XFile? file,
    required String? url,
    required ValueChanged<XFile> onPick,
    required double height,
  }) {
    ImageProvider? image;
    if (file != null) {
      image = FileImage(File(file.path));
    } else if (url != null && url.isNotEmpty && LensConfig.useNetwork) {
      image = NetworkImage(url);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          LensLocalizations.text(label),
          style: const TextStyle(
            color: Color(0xFFB0ABA3),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hint,
          style: const TextStyle(
            color: Color(0xFF8E8B84),
            fontSize: 12.5,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => _pickIdentityImage(onPick),
          child: Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xE6121214),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFF2A2A2E)),
              image: image == null
                  ? null
                  : DecorationImage(image: image, fit: BoxFit.cover),
            ),
            child: image == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, color: LensColors.primary),
                      const SizedBox(height: 8),
                      Text(
                        'Add $label',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                : Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC121214),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          'Change',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _dateField() {
    final label = _dob == null
        ? 'Date of birth *'
        : '${_dob!.day.toString().padLeft(2, '0')}/${_dob!.month.toString().padLeft(2, '0')}/${_dob!.year}';
    return GestureDetector(
      onTap: _pickDob,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: const Color(0xE6121214),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFF2A2A2E)),
        ),
        child: Row(
          children: [
            const Icon(Icons.cake_outlined, color: Color(0xFF8E8B84)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: _dob == null ? const Color(0xFF8E8B84) : Colors.white,
                  fontSize: 15,
                ),
              ),
            ),
            const Icon(Icons.expand_more_rounded, color: Color(0xFF8E8B84)),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDob() async {
    final first = DateTime(1950);
    final last = DateTime.now().subtract(const Duration(days: 365 * 16));
    var temp = _dob ?? DateTime(1995, 1, 1);
    if (temp.isAfter(last)) {
      temp = last;
    }
    if (temp.isBefore(first)) {
      temp = first;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF1A1816),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                child: Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Color(0xFF8E8B84)),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Date of birth',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => _dob = temp);
                        Navigator.pop(ctx);
                      },
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          color: LensColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Text(
                'Scroll day · month · year',
                style: TextStyle(color: Color(0xFF8E8B84), fontSize: 13),
              ),
              SizedBox(
                height: 240,
                child: CupertinoTheme(
                  data: const CupertinoThemeData(
                    brightness: Brightness.dark,
                    textTheme: CupertinoTextThemeData(
                      dateTimePickerTextStyle: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.date,
                    initialDateTime: temp,
                    minimumDate: first,
                    maximumDate: last,
                    onDateTimeChanged: (value) => temp = value,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ExistingFile {
  const _ExistingFile({
    required this.id,
    required this.name,
    required this.kind,
  });

  final int id;
  final String name;
  final String kind;
}

class _TimeWindow {
  _TimeWindow({required this.start, required this.end});

  String start;
  String end;
}

class _WeekDayDraft {
  _WeekDayDraft({
    required this.jsWeekday,
    required this.full,
    this.open = false,
  }) : windows = [_TimeWindow(start: '10:00', end: '18:00')];

  /// JS-style weekday: 0 Sunday … 6 Saturday.
  final int jsWeekday;
  final String full;
  bool open;
  final List<_TimeWindow> windows;

  static List<_WeekDayDraft> defaults() => [
    _WeekDayDraft(jsWeekday: 0, full: 'Sunday', open: true),
    _WeekDayDraft(jsWeekday: 1, full: 'Monday', open: true),
    _WeekDayDraft(jsWeekday: 2, full: 'Tuesday', open: true),
    _WeekDayDraft(jsWeekday: 3, full: 'Wednesday', open: true),
    _WeekDayDraft(jsWeekday: 4, full: 'Thursday', open: true),
    _WeekDayDraft(jsWeekday: 5, full: 'Friday'),
    _WeekDayDraft(jsWeekday: 6, full: 'Saturday', open: true),
  ];
}

class _SlotDraft {
  _SlotDraft();

  factory _SlotDraft.fromJson(Map<String, dynamic> json) {
    final draft = _SlotDraft()
      ..id = json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}')
      ..status = json['status']?.toString() == 'blocked'
          ? 'blocked'
          : (json['status']?.toString() == 'booked' ? 'booked' : 'open')
      ..locked =
          json['locked'] == true || json['status']?.toString() == 'booked'
      ..startsAt = DateTime.tryParse(json['starts_at']?.toString() ?? '')
      ..endsAt = DateTime.tryParse(json['ends_at']?.toString() ?? '');
    draft.notes.text = json['notes']?.toString() ?? '';
    return draft;
  }

  int? id;
  DateTime? startsAt;
  DateTime? endsAt;
  String status = 'open';
  bool locked = false;
  final notes = TextEditingController();

  void dispose() {
    notes.dispose();
  }
}

class _StagedMedia {
  _StagedMedia(this.file);

  final XFile file;
  String? token;
  bool uploading = false;
  bool cancelled = false;
  double progress = 0;
  String? error;

  String get name => file.name;
}

class _ProjectDraft {
  _ProjectDraft();

  factory _ProjectDraft.fromJson(Map<String, dynamic> json) {
    final rawType = json['type']?.toString() ?? 'image';
    final coverIdRaw = json['cover_id'];
    final coverId = coverIdRaw is int
        ? coverIdRaw
        : int.tryParse('$coverIdRaw');
    final draft = _ProjectDraft()
      ..type = switch (rawType) {
        'video' => 'video',
        'audio' => 'audio',
        _ => 'image',
      }
      ..featured = json['is_featured'] == true
      ..location = json['location']?.toString()
      ..coverId = (coverId ?? 0) > 0 ? coverId : null;
    draft.title.text = json['title']?.toString() ?? '';
    draft.url.text = json['external_url']?.toString() ?? '';
    if ((draft.location ?? '').trim().isEmpty) {
      draft.location = null;
    }
    draft.ids = (json['ids'] as List<dynamic>? ?? const [])
        .map((item) => item is int ? item : int.tryParse('$item') ?? 0)
        .where((id) => id > 0)
        .toList();
    draft.existing = (json['files'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) {
          final map = Map<String, dynamic>.from(item);
          final id = map['id'] is int
              ? map['id'] as int
              : int.tryParse('${map['id']}') ?? 0;
          final fallbackKind = switch (rawType) {
            'video' => 'video',
            'audio' => 'audio',
            _ => 'image',
          };
          return _ExistingFile(
            id: id,
            name: map['name']?.toString() ?? 'File',
            kind:
                map['kind']?.toString() ??
                map['type']?.toString() ??
                fallbackKind,
          );
        })
        .where((item) => item.id > 0)
        .toList();
    if (draft.coverId != null && !draft.ids.contains(draft.coverId)) {
      draft.ids = [draft.coverId!, ...draft.ids];
    }
    if (draft.coverId == null) {
      final firstImage = draft.existing.where((file) => file.kind == 'image');
      if (firstImage.isNotEmpty) {
        draft.coverId = firstImage.first.id;
      }
    }
    return draft;
  }

  final title = TextEditingController();
  final url = TextEditingController();
  final files = <_StagedMedia>[];
  int? coverId;
  int? coverFileIndex;
  String? location;
  List<int> ids = [];
  List<_ExistingFile> existing = [];
  String type = 'image';
  bool featured = false;

  void dispose() {
    title.dispose();
    url.dispose();
  }
}
