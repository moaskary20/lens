import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/meta_events.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(channelName), (
      call,
    ) async {
      calls.add(call);
      return null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(channelName), null);
  });

  test('MetaEvents bootstrap activates app and enables auto logging', () async {
    await MetaEvents.instance.bootstrap();

    expect(
      calls.map((c) => c.method),
      [
        'setAutoLogAppEventsEnabled',
        'setAdvertiserIdCollectionEnabled',
        'activateApp',
      ],
    );
  });

  test('MetaEvents logs registration, checkout, and booking purchase', () async {
    await MetaEvents.instance.logRegistration(role: 'client');
    await MetaEvents.instance.logInitiatedCheckout(
      vendorId: 7,
      vendorType: 'voice',
      amount: 600,
    );
    await MetaEvents.instance.logBookingPurchase(
      amount: 660,
      bookingId: 42,
      vendorId: 7,
      vendorType: 'voice',
    );

    expect(calls.map((c) => c.method), [
      'logEvent',
      'logEvent',
      'logPurchase',
    ]);
    expect(
      (calls[0].arguments as Map)['name'],
      FacebookAppEvents.eventNameCompletedRegistration,
    );
    expect(
      (calls[1].arguments as Map)['name'],
      FacebookAppEvents.eventNameInitiatedCheckout,
    );
    expect((calls[2].arguments as Map)['amount'], 660.0);
    expect((calls[2].arguments as Map)['currency'], 'EGP');
  });
}
