import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/app_password.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/auth/vendor_register_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('vendor signup blocks the next step and shows a popup on errors', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: const {}),
      ),
    );

    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Check your data'), findsOneWidget);
    expect(find.text('Verify your email before continuing.'), findsOneWidget);
    expect(find.byType(VendorRegisterPage), findsOneWidget);
    expect(find.text('Select vendor type *'), findsWidgets);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(VendorRegisterPage), findsOneWidget);
  });

  testWidgets('vendor signup detects a registered phone early on step 1', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final previousUseNetwork = LensConfig.useNetwork;
    LensConfig.useNetwork = true;
    await SessionStore.instance.reset();
    addTearDown(() async {
      LensConfig.useNetwork = previousUseNetwork;
      await SessionStore.instance.reset();
    });

    final checkedPhones = <String>[];
    SessionStore.instance.setApiClient(
      ApiClient(
        baseUrl: 'https://lens.test/api',
        client: MockClient((request) async {
          final body = request.body.isEmpty
              ? const <String, dynamic>{}
              : Map<String, dynamic>.from(jsonDecode(request.body) as Map);
          if (request.url.path == '/api/app/auth/register-email') {
            return http.Response(
              jsonEncode({'sent': true, 'message': 'Code sent.'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/app/auth/register-email/verify') {
            return http.Response(
              jsonEncode({'verified': true, 'email_token': 'tok-123'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path == '/api/app/auth/register-phone') {
            final phone = body['phone']?.toString() ?? '';
            checkedPhones.add(phone);
            if (phone == '01011112233') {
              return http.Response(
                jsonEncode({
                  'message': 'This mobile number is already registered.',
                  'errors': {
                    'phone': ['This mobile number is already registered.'],
                  },
                }),
                422,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.Response(
              jsonEncode({'available': true}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 404);
        }),
      ),
    );

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: const {}),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Full name *'),
      'Omar Lens',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Email *'),
      'omar@lens.app',
    );
    await tester.tap(find.byKey(const Key('register-email-verify')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'OTP code *'),
      '123456',
    );
    await tester.tap(find.byKey(const Key('register-email-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Email verified'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Phone 010 / 011 / 012 / 015 *'),
      '01011112233',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(checkedPhones, ['01011112233']);
    expect(find.byKey(const Key('register-phone-error')), findsOneWidget);
    expect(
      find.text('This mobile number is already registered.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Password * (${AppPassword.hintDetail})'),
      'Password1!',
    );
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('This mobile number is already registered.'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Phone 010 / 011 / 012 / 015 *'),
      '01099998888',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(checkedPhones, ['01011112233', '01099998888']);
    expect(find.byKey(const Key('register-phone-error')), findsNothing);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });
}
