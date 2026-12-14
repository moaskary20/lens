import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/booked_vendors_store.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/demo_bootstrap.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/home/vendor_chat_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SessionStore.instance.reset();
    LensConfig.useNetwork = false;
    BookedVendorsStore.instance.clear();
  });

  testWidgets('in-app chat matches the booked conversation layout', (
    tester,
  ) async {
    final home = HomeData.fromJson(DemoBootstrap.payload());
    final vendor = home.popular.first.vendors.first;
    BookedVendorsStore.instance.remember(vendor.id);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorChatPage(
          vendor: vendor,
          projectName: 'Food Photography Session',
          dateLabel: 'Saturday, 19 September 2026',
          time: '2:00 PM',
          location: 'Zamalek, Cairo',
        ),
      ),
    );

    expect(find.text(vendor.displayName), findsOneWidget);
    expect(find.text('Food Photography Session'), findsWidgets);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('Zamalek, Cairo'), findsOneWidget);
    expect(find.text('No messages yet.'), findsOneWidget);
    expect(
      find.text('Send a message to start this conversation.'),
      findsOneWidget,
    );
    expect(find.text('Share Reference'), findsOneWidget);
    expect(find.text('Send Location'), findsOneWidget);
    expect(find.text('Project Details'), findsOneWidget);
    expect(find.text('Type a message...'), findsOneWidget);
    expect(
      find.textContaining('looking forward to the session'),
      findsNothing,
    );
    expect(find.textContaining('Shot List'), findsNothing);
    await tester.enterText(find.byType(TextField), 'See you then');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    expect(find.text('See you then'), findsOneWidget);

    await tester.tap(find.text('Project Details'));
    await tester.pumpAndSettle();
    expect(find.text('Saturday, 19 September 2026 • 2:00 PM'), findsWidgets);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    expect(find.text('Voice note'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Call vendor'), findsOneWidget);
    expect(find.text('WhatsApp vendor'), findsOneWidget);
  });

  testWidgets('guest messages are not shown as sent and prompt sign-in', (
    tester,
  ) async {
    LensConfig.useNetwork = true;
    final home = HomeData.fromJson(DemoBootstrap.payload());
    final vendor = home.popular.first.vendors.first;

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorChatPage(vendor: vendor),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Message from a guest');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();

    expect(find.text('No messages yet.'), findsOneWidget);
    expect(find.text('Sign in to send a message.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Message from a guest',
    );
  });

  testWidgets('message is sent after opening an empty conversation', (
    tester,
  ) async {
    LensConfig.useNetwork = true;
    await SessionStore.instance.applyAccount(
      const SessionAccount(
        name: 'Client',
        email: 'client@lens.app',
        role: 'client',
      ),
    );
    final home = HomeData.fromJson(DemoBootstrap.payload());
    final vendor = home.popular.first.vendors.first;
    final api = ApiClient(
      baseUrl: 'https://lens.test/api',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/app/conversations')) {
          return http.Response(
            jsonEncode({
              'id': 42,
              'session': {'title': 'Test chat', 'status': 'Confirmed'},
              'messages': [],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/messages')) {
          return http.Response(
            jsonEncode({
              'id': 42,
              'session': {'title': 'Test chat', 'status': 'Confirmed'},
              'messages': [
                {
                  'id': 1,
                  'mine': true,
                  'type': 'text',
                  'body': 'Message from a client',
                  'time': '10:00 AM',
                },
              ],
            }),
            201,
          );
        }
        return http.Response('{}', 404);
      }),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorChatPage(vendor: vendor, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No messages yet.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Message from a client');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Message from a client'), findsOneWidget);
    expect(find.text('No messages yet.'), findsNothing);
  });

  testWidgets('chat uses a black person icon when the client has no photo', (
    tester,
  ) async {
    const client = VendorCard(
      id: 41,
      displayName: 'Mona Client',
      vendorTypeName: 'Client',
      vendorType: 'photographer',
      city: 'Cairo',
      location: 'Cairo',
      ratingAvg: 0,
      ratingCount: 0,
      badges: [],
      coverUrl: null,
      profilePhotoUrl: null,
      initials: 'MC',
      tags: [],
      startingFrom: null,
      verified: false,
      latitude: null,
      longitude: null,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorChatPage(
          vendor: client,
          clientId: 41,
          bookingId: 12,
          projectName: 'Yasmin Hall wedding',
        ),
      ),
    );

    expect(find.byKey(const Key('client-default-avatar')), findsWidgets);
    expect(find.byIcon(Icons.person_rounded), findsWidgets);
    expect(find.text('MC'), findsNothing);
  });

  testWidgets('in-app chat localizes its interface in Arabic', (tester) async {
    final home = HomeData.fromJson(DemoBootstrap.payload());
    final vendor = home.popular.first.vendors.first;
    await SessionStore.instance.setLocale('ar');

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: LensTheme.dark(locale: 'ar'),
        home: VendorChatPage(vendor: vendor),
      ),
    );

    expect(find.text('لا توجد رسائل بعد.'), findsOneWidget);
    expect(find.text('اكتب رسالة...'), findsOneWidget);
    expect(find.text('مشاركة صورة مرجعية'), findsOneWidget);
    expect(find.text('إرسال الموقع'), findsOneWidget);
    expect(find.text('تفاصيل المشروع'), findsOneWidget);
  });
}
