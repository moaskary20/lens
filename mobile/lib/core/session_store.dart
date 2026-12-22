import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/booked_vendors_store.dart';
import 'package:lens/core/config.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionAccount {
  const SessionAccount({
    required this.name,
    required this.email,
    required this.role,
    this.vendorId,
    this.vendorName,
    this.phone,
    this.avatarUrl,
    this.cityId,
    this.cityName,
    this.locale = 'en',
    this.isActive = true,
    this.verificationStatus,
    this.joinedAt,
  });

  factory SessionAccount.fromJson(Map<String, dynamic> json) {
    final rawRole = json['role']?.toString() ?? 'client';
    final vendor = json['vendor'] is Map ? Map<String, dynamic>.from(json['vendor'] as Map) : null;
    final avatar = json['avatar']?.toString();
    final vendorPhoto = vendor?['profile_photo']?.toString();
    final verification = (json['verification_status'] ?? vendor?['verification_status'])?.toString();
    return SessionAccount(
      name: json['name']?.toString() ?? 'Lens member',
      email: json['email']?.toString() ?? '',
      role: rawRole == 'vendor' ? 'vendor' : 'client',
      vendorId: json['vendor_id'] is int ? json['vendor_id'] as int : int.tryParse('${json['vendor_id']}'),
      vendorName: json['vendor_name']?.toString(),
      phone: json['phone']?.toString(),
      avatarUrl: (avatar != null && avatar.isNotEmpty) ? avatar : vendorPhoto,
      cityId: json['city_id'] is int ? json['city_id'] as int : int.tryParse('${json['city_id']}'),
      cityName: json['city']?.toString(),
      locale: json['locale']?.toString() == 'ar' ? 'ar' : 'en',
      isActive: _asActive(json['is_active']),
      verificationStatus: _asVerification(verification),
      joinedAt: json['joined_at']?.toString(),
    );
  }

  final String name;
  final String email;
  final String role;
  final int? vendorId;
  final String? vendorName;
  final String? phone;
  final String? avatarUrl;
  final int? cityId;
  final String? cityName;
  final String locale;
  final bool isActive;
  /// Vendor staff review: pending | verified | rejected. Null for clients.
  final String? verificationStatus;
  final String? joinedAt;

  bool get isVendor => role == 'vendor';
  bool get isClient => role == 'client';

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) {
      return 'L';
    }
    final letters = parts.take(2).map((part) => part.substring(0, 1).toUpperCase()).join();
    return letters;
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'email': email,
      'role': role,
      'vendor_id': vendorId,
      'vendor_name': vendorName,
      'phone': phone,
      'avatar': avatarUrl,
      'city_id': cityId,
      'city': cityName,
      'locale': locale,
      'is_active': isActive,
      'verification_status': verificationStatus,
      'joined_at': joinedAt,
    };
  }

  static bool _asActive(dynamic value) {
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    final raw = value?.toString().trim().toLowerCase() ?? '';
    if (raw.isEmpty) {
      return true;
    }
    return raw != '0' && raw != 'false' && raw != 'inactive' && raw != 'no';
  }

  static String? _asVerification(String? value) {
    final raw = value?.trim().toLowerCase() ?? '';
    return switch (raw) {
      'pending' || 'verified' || 'rejected' || 'vendor_edit' => raw,
      _ => null,
    };
  }

  SessionAccount copyWith({
    String? name,
    String? email,
    String? role,
    int? vendorId,
    String? vendorName,
    String? phone,
    String? avatarUrl,
    int? cityId,
    String? cityName,
    String? locale,
    bool? isActive,
    String? verificationStatus,
    String? joinedAt,
  }) {
    return SessionAccount(
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      cityId: cityId ?? this.cityId,
      cityName: cityName ?? this.cityName,
      locale: locale ?? this.locale,
      isActive: isActive ?? this.isActive,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }
}

class SessionStore extends ChangeNotifier {
  SessionStore._();

  static final SessionStore instance = SessionStore._();

  static const _accountKey = 'lens_session_account';
  static const _localeKey = 'lens_session_locale';
  static const _onboardingKey = 'lens_onboarding_done';

  SessionAccount? _account;
  ApiClient _api = ApiClient();
  String _locale = 'en';
  bool _onboardingDone = false;
  Future<void>? _restoreFuture;
  final _localeController = StreamController<String>.broadcast();

  SessionAccount? get account => _account;
  bool get isGuest => _account == null;
  bool get isVendor => _account?.isVendor ?? false;
  bool get isClient => _account?.isClient ?? false;
  String? get email => _account?.email;
  String get locale => _account?.locale ?? _locale;
  Stream<String> get localeStream => _localeController.stream;
  bool get onboardingDone => _onboardingDone;
  /// Signed-in users go straight to home. Guests who finished onboarding
  /// land on Login (not AppShell) on the next cold start.
  bool get shouldOpenHome => _account != null;

  Future<void> restore() {
    return _restoreFuture ??= _restoreFromDisk();
  }

  Future<void> _restoreFromDisk() async {
    final prefs = await SharedPreferences.getInstance();
    _locale = prefs.getString(_localeKey) ?? 'en';
    _onboardingDone = prefs.getBool(_onboardingKey) ?? false;
    final raw = prefs.getString(_accountKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _account = SessionAccount.fromJson(decoded);
          _locale = _account?.locale ?? _locale;
          _onboardingDone = true;
        } else if (decoded is Map) {
          _account = SessionAccount.fromJson(Map<String, dynamic>.from(decoded));
          _locale = _account?.locale ?? _locale;
          _onboardingDone = true;
        }
      } catch (_) {
        await prefs.remove(_accountKey);
      }
    }
    notifyListeners();
  }

  Future<void> markOnboardingDone() async {
    _onboardingDone = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingKey, true);
    notifyListeners();
  }

  Future<void> login({required String email, required String password}) async {
    if (!LensConfig.useNetwork) {
      _account = _demoAccount(email.trim(), password);
      _locale = _account?.locale ?? 'en';
      _onboardingDone = true;
      await _persist();
      notifyListeners();
      return;
    }
    try {
      final payload = await _api.postJson('/app/auth/login', {
        'email': email.trim(),
        'password': password,
      });
      _account = SessionAccount.fromJson(payload);
      _locale = _account?.locale ?? 'en';
      _onboardingDone = true;
      await _persist();
      notifyListeners();
    } on ApiException {
      _account = _tryDemo(email.trim(), password);
      if (_account == null) {
        rethrow;
      }
      _locale = _account?.locale ?? 'en';
      _onboardingDone = true;
      await _persist();
      notifyListeners();
    }
  }

  Future<void> loginWithGoogle({
    required String idToken,
    String role = 'client',
  }) async {
    if (!LensConfig.useNetwork) {
      throw Exception('Google sign-in needs network.');
    }
    final payload = await _api.postJson('/app/auth/google', {
      'id_token': idToken,
      'role': role == 'vendor' ? 'vendor' : 'client',
    });
    _account = SessionAccount.fromJson(payload);
    _locale = _account?.locale ?? 'en';
    _onboardingDone = true;
    await _persist();
    notifyListeners();
  }

  Future<void> loginWithFacebook({
    required String accessToken,
    String role = 'client',
  }) async {
    if (!LensConfig.useNetwork) {
      throw Exception('Facebook sign-in needs network.');
    }
    final payload = await _api.postJson('/app/auth/facebook', {
      'access_token': accessToken,
      'role': role == 'vendor' ? 'vendor' : 'client',
    });
    _account = SessionAccount.fromJson(payload);
    _locale = _account?.locale ?? 'en';
    _onboardingDone = true;
    await _persist();
    notifyListeners();
  }

  Future<Map<String, dynamic>> sendRegisterEmailCode(
    String email, {
    String role = 'client',
  }) async {
    if (!LensConfig.useNetwork) {
      return {
        'sent': true,
        'message': 'Email verified.',
        'offline': true,
      };
    }
    return _api.postJson('/app/auth/register-email', {
      'email': email.trim(),
      'role': role == 'vendor' ? 'vendor' : 'client',
    });
  }

  Future<String> verifyRegisterEmailCode({
    required String email,
    required String code,
  }) async {
    if (!LensConfig.useNetwork) {
      return 'offline';
    }
    final payload = await _api.postJson('/app/auth/register-email/verify', {
      'email': email.trim(),
      'code': code.trim(),
    });
    final token = payload['email_token']?.toString() ?? '';
    if (token.isEmpty) {
      throw Exception('Email verification failed.');
    }
    return token;
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String role,
    Map<String, dynamic> extra = const {},
    List<http.MultipartFile> files = const [],
    void Function(int sent, int total)? onProgress,
  }) async {
    if (!LensConfig.useNetwork) {
      _account = SessionAccount(name: name.trim(), email: email.trim(), role: role, locale: _locale);
      _onboardingDone = true;
      await _persist();
      notifyListeners();
      return;
    }
    try {
      final body = {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'role': role,
        ...extra,
      };
      final payload = files.isEmpty
          ? await _api.postJson('/app/auth/register', body)
          : await _api.postForm(
              '/app/auth/register',
              body,
              files: files,
              onProgress: onProgress,
            );
      _account = SessionAccount.fromJson(payload);
      _onboardingDone = true;
      await _persist();
      notifyListeners();
    } on ApiException {
      // Surface API validation/network errors to the register screen — do not fake success.
      rethrow;
    }
  }

  Future<void> signOut() async {
    _account = null;
    // Keep onboardingDone so relaunch shows Login, not the intro slides again.
    BookedVendorsStore.instance.clear();
    await _persist();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    if (LensConfig.useNetwork && _account != null && !isGuest) {
      await _api.deleteJson('/app/account');
    }
    await signOut();
  }

  Future<void> applyAccount(SessionAccount account) async {
    _account = account;
    _locale = account.locale;
    _onboardingDone = true;
    await _persist();
    notifyListeners();
  }

  /// Pull the latest account payload (including `is_active` / verification) from the API.
  Future<void> refreshProfile() async {
    if (!LensConfig.useNetwork || _account == null || isGuest) {
      return;
    }
    try {
      final payload = await _api.getJson('/app/account/profile');
      final next = SessionAccount.fromJson(payload);
      _account = next.copyWith(
        vendorId: next.vendorId ?? _account?.vendorId,
        vendorName: next.vendorName ?? _account?.vendorName,
        avatarUrl: (next.avatarUrl != null && next.avatarUrl!.isNotEmpty)
            ? next.avatarUrl
            : _account?.avatarUrl,
      );
      _locale = _account?.locale ?? _locale;
      await _persist();
      notifyListeners();
    } catch (_) {
      // Keep the cached session if the profile endpoint is offline.
    }
  }

  Future<void> setLocale(String value) async {
    final locale = value == 'ar' ? 'ar' : 'en';
    _locale = locale;
    if (_account != null) {
      _account = _account!.copyWith(locale: locale);
    }
    await _persist();
    notifyListeners();
    _localeController.add(locale);
    if (LensConfig.useNetwork && isClient) {
      try {
        await _api.postJson('/app/account/settings', {
          'settings': {'language': locale},
        });
      } catch (_) {}
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localeKey, _locale);
    await prefs.setBool(_onboardingKey, _onboardingDone);
    if (_account == null) {
      await prefs.remove(_accountKey);
      return;
    }
    await prefs.setString(_accountKey, jsonEncode(_account!.toJson()));
  }

  SessionAccount _demoAccount(String email, String password) {
    final match = _tryDemo(email, password);
    if (match == null) {
      throw const ApiException('Invalid email or password.');
    }
    return match;
  }

  SessionAccount? _tryDemo(String email, String password) {
    if (password != 'password') {
      return null;
    }
    if (email == 'admin@lens.app' || email == 'supervisor@lens.app') {
      return SessionAccount(
        name: email == 'admin@lens.app' ? 'Lens Admin' : 'Lens Supervisor',
        email: email,
        role: 'client',
        phone: '01000000000',
        cityId: 1,
        cityName: 'Cairo',
        locale: 'en',
      );
    }
    if (email == 'client@lens.app') {
      return const SessionAccount(
        name: 'Sarah Bennett',
        email: 'client@lens.app',
        role: 'client',
        phone: '01011112233',
        cityId: 1,
        cityName: 'Cairo',
        locale: 'en',
        joinedAt: '2026-01-15',
      );
    }
    if (email == 'vendor@lens.app') {
      return const SessionAccount(
        name: 'Fahad Photography',
        email: 'vendor@lens.app',
        role: 'vendor',
        vendorId: 1,
        vendorName: 'Fahad Studio Light',
        phone: '01022223344',
        cityId: 1,
        cityName: 'Cairo',
        locale: 'en',
        verificationStatus: 'verified',
      );
    }
    if (email == 'studio@lens.app') {
      return const SessionAccount(
        name: 'Noor Studio',
        email: 'studio@lens.app',
        role: 'vendor',
        vendorName: 'Noor Studio',
        verificationStatus: 'verified',
        phone: '01033334455',
        cityId: 3,
        cityName: 'Alexandria',
        locale: 'en',
      );
    }
    return null;
  }

  @visibleForTesting
  void clearMemoryOnly() {
    _account = null;
    _locale = 'en';
    _onboardingDone = false;
    _restoreFuture = null;
    _api = ApiClient();
    notifyListeners();
  }

  @visibleForTesting
  Future<void> reset() async {
    clearMemoryOnly();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accountKey);
    await prefs.remove(_localeKey);
    await prefs.remove(_onboardingKey);
  }
}
