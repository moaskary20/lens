import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';

/// Thin, crash-safe wrapper around Meta's Facebook App Events SDK
/// for install, app-open, registration, content view, checkout, and booking attribution.
class MetaEvents {
  MetaEvents._();

  static final MetaEvents instance = MetaEvents._();

  final FacebookAppEvents _sdk = FacebookAppEvents();

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> bootstrap() async {
    if (!_supported) {
      return;
    }
    try {
      await _sdk.setAutoLogAppEventsEnabled(true);
      await _sdk.setAdvertiserIdCollectionEnabled(true);
      await _sdk.activateApp();
    } catch (_) {
      // Never block app launch if Meta SDK fails to initialize.
    }
  }

  Future<void> logRegistration({
    required String role,
    String method = 'email',
  }) async {
    if (!_supported) {
      return;
    }
    try {
      await _sdk.logCompletedRegistration(
        registrationMethod: '$method:$role',
      );
    } catch (_) {}
  }

  Future<void> logViewVendor({
    required int vendorId,
    required String vendorType,
    double? price,
    String currency = 'EGP',
  }) async {
    if (!_supported) {
      return;
    }
    try {
      await _sdk.logViewContent(
        id: '$vendorId',
        type: vendorType.isEmpty ? 'vendor' : vendorType,
        currency: price != null && price > 0 ? currency : null,
        price: price != null && price > 0 ? price : null,
      );
    } catch (_) {}
  }

  Future<void> logInitiatedCheckout({
    required int vendorId,
    required String vendorType,
    required double amount,
    String currency = 'EGP',
  }) async {
    if (!_supported || amount <= 0) {
      return;
    }
    try {
      await _sdk.logInitiatedCheckout(
        totalPrice: amount,
        currency: currency,
        contentType: vendorType.isEmpty ? 'vendor' : vendorType,
        contentId: '$vendorId',
        numItems: 1,
      );
    } catch (_) {}
  }

  Future<void> logBookingPurchase({
    required double amount,
    String currency = 'EGP',
    int? bookingId,
    int? vendorId,
    String? vendorType,
  }) async {
    if (!_supported || amount <= 0) {
      return;
    }
    try {
      await _sdk.logPurchase(
        amount: amount,
        currency: currency,
        parameters: {
          if (bookingId != null) FacebookAppEvents.paramNameOrderId: '$bookingId',
          if (vendorId != null) FacebookAppEvents.paramNameContentId: '$vendorId',
          if ((vendorType ?? '').isNotEmpty)
            FacebookAppEvents.paramNameContentType: vendorType!,
        },
      );
    } catch (_) {}
  }

  Future<void> clearUser() async {
    if (!_supported) {
      return;
    }
    try {
      await _sdk.clearUserData();
      await _sdk.clearUserID();
    } catch (_) {}
  }
}
