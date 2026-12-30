import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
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

  testWidgets(
    'failed project upload is removed with an error and never re-uploaded',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final previousUseNetwork = LensConfig.useNetwork;
      LensConfig.useNetwork = true;
      await SessionStore.instance.reset();
      addTearDown(() async {
        LensConfig.useNetwork = previousUseNetwork;
        await SessionStore.instance.reset();
      });

      final tempDir = Directory.systemTemp.createTempSync('lens-test-upload');
      final goodFile = File('${tempDir.path}/good.jpg')
        ..writeAsBytesSync([1, 2, 3]);
      final badFile = File('${tempDir.path}/model answer.jpg')
        ..writeAsBytesSync([4, 5, 6]);
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      var uploadCalls = 0;
      final api = ApiClient(
        baseUrl: 'https://lens.test/api',
        client: MockClient.streaming((request, bodyStream) async {
          final bytes = await bodyStream.toBytes();
          final bodyText = utf8.decode(bytes, allowMalformed: true);
          if (request.url.path == '/api/app/auth/register-media') {
            uploadCalls += 1;
            if (bodyText.contains('model answer.jpg')) {
              return http.StreamedResponse(
                Stream.value(
                  utf8.encode(
                    jsonEncode({
                      'message': 'Upload a video, photo, or audio file.',
                      'errors': {
                        'file': ['Upload a video, photo, or audio file.'],
                      },
                    }),
                  ),
                ),
                422,
                headers: {'content-type': 'application/json'},
              );
            }
            return http.StreamedResponse(
              Stream.value(
                utf8.encode(
                  jsonEncode({
                    'token': '1234567890123456789012345678901234567890',
                    'kind': 'image',
                    'name': 'good.jpg',
                  }),
                ),
              ),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.StreamedResponse(Stream.value(utf8.encode('{}')), 404);
        }),
      );

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: LensTheme.dark(),
          home: VendorRegisterPage(
            bootstrap: const {},
            initialStep: 2,
            apiClient: api,
            pickProjectMedia: () async => [
              XFile(
                goodFile.path,
                name: 'good.jpg',
                mimeType: 'image/jpeg',
              ),
              XFile(
                badFile.path,
                name: 'model answer.jpg',
                mimeType: 'image/jpeg',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add previous project'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add file'));
      for (var i = 0; i < 60 && find.byType(AlertDialog).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(uploadCalls, 2);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text(
          'Could not upload model answer.jpg: Upload a video, photo, or audio file.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Tap to retry'), findsNothing);
      expect(find.textContaining('model answer.jpg'), findsNothing);
      expect(find.text('good.jpg'), findsWidgets);

      await tester.tap(find.byKey(const Key('remove-project-file-0')));
      await tester.pumpAndSettle();

      expect(find.text('good.jpg'), findsNothing);
      expect(uploadCalls, 2);
    },
  );

  testWidgets(
    'tapping X while a project file is uploading cancels and removes it without re-uploading',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final previousUseNetwork = LensConfig.useNetwork;
      LensConfig.useNetwork = true;
      await SessionStore.instance.reset();
      addTearDown(() async {
        LensConfig.useNetwork = previousUseNetwork;
        await SessionStore.instance.reset();
      });

      final tempDir = Directory.systemTemp.createTempSync('lens-test-cancel');
      final badFile = File('${tempDir.path}/model answer.jpg')
        ..writeAsBytesSync([7, 8, 9]);
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      var uploadCalls = 0;
      final uploadStarted = Completer<void>();
      final uploadGate = Completer<void>();
      final api = ApiClient(
        baseUrl: 'https://lens.test/api',
        client: MockClient.streaming((request, bodyStream) async {
          await bodyStream.toBytes();
          if (request.url.path == '/api/app/auth/register-media') {
            uploadCalls += 1;
            if (!uploadStarted.isCompleted) {
              uploadStarted.complete();
            }
            await uploadGate.future;
            return http.StreamedResponse(
              Stream.value(
                utf8.encode(jsonEncode({'message': 'Upload failed'})),
              ),
              422,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.StreamedResponse(Stream.value(utf8.encode('{}')), 404);
        }),
      );

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: LensTheme.dark(),
          home: VendorRegisterPage(
            bootstrap: const {},
            initialStep: 2,
            apiClient: api,
            pickProjectMedia: () async => [
              XFile(
                badFile.path,
                name: 'model answer.jpg',
                mimeType: 'image/jpeg',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add previous project'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add file'));
      for (var i = 0; i < 60 && !uploadStarted.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }

      expect(uploadCalls, 1);
      expect(find.byKey(const Key('remove-project-file-0')), findsOneWidget);

      await tester.tap(find.byKey(const Key('remove-project-file-0')));
      await tester.pump();

      uploadGate.complete();
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(uploadCalls, 1);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('model answer.jpg'), findsNothing);
      expect(find.textContaining('Tap to retry'), findsNothing);
    },
  );
}
