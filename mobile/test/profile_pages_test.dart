import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/demo_bootstrap.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/features/profile/addresses_page.dart';
import 'package:lens/features/profile/app_settings_page.dart';
import 'package:lens/features/profile/edit_profile_page.dart';
import 'package:lens/features/profile/messages_page.dart';
import 'package:lens/features/profile/payment_methods_page.dart';
import 'package:lens/features/profile/profile_scaffold.dart';
import 'package:lens/features/profile/report_issue_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LensConfig.useNetwork = false;
    await SessionStore.instance.reset();
  });

  HomeData home() => HomeData.fromJson(DemoBootstrap.payload());

  testWidgets('payment methods lists saved cards and add actions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: PaymentMethodsPage(home: home()),
      ),
    );
    expect(find.text('Payment Methods'), findsOneWidget);
    expect(find.textContaining('Visa'), findsOneWidget);
    expect(find.text('Add bank card'), findsOneWidget);
    expect(find.text('Add mobile wallet'), findsOneWidget);
    expect(find.text('Add PayPal'), findsOneWidget);
  });

  testWidgets('addresses can add a pin from the map picker', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: LensTheme.dark(), home: const AddressesPage()),
    );
    expect(find.text('Addresses'), findsOneWidget);
    expect(find.text('Zamalek, Cairo'), findsOneWidget);
    await tester.tap(find.text('Add address from map'));
    await tester.pumpAndSettle();
    expect(find.text('Pin on Google Maps'), findsOneWidget);
  });

  testWidgets('tapping a project opens its in-app chat immediately', (
    tester,
  ) async {
    LensConfig.useNetwork = true;
    addTearDown(() => LensConfig.useNetwork = false);
    await SessionStore.instance.applyAccount(
      const SessionAccount(
        name: 'Client',
        email: 'client@lens.app',
        role: 'client',
      ),
    );
    final api = ApiClient(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'projects': [
              {
                'id': 42,
                'title': 'Yasmin Hall wedding',
                'when': 'Today',
                'location': 'Cairo',
                'status_label': 'Confirmed',
                'vendor': {
                  'id': 7,
                  'display_name': 'Lana Mostafa',
                  'vendor_type': 'photographer',
                  'vendor_type_name': 'Photographer',
                },
              },
            ],
          }),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: MessagesPage(home: home(), api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Yasmin Hall wedding'), findsOneWidget);
    expect(find.text('Call Now'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Chat in App'), findsNothing);
    await tester.tap(find.text('Yasmin Hall wedding'));
    await tester.pumpAndSettle();
    expect(find.text('Type a message...'), findsOneWidget);
  });

  testWidgets('app settings exposes alerts, display, and about the app', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppSettingsPage(home: home()),
      ),
    );
    expect(find.text('App Settings'), findsOneWidget);
    expect(find.text('Push notifications'), findsOneWidget);
    expect(find.text('Privacy'), findsNothing);
    expect(find.text('Read receipts'), findsNothing);
    expect(find.text('Hide activity'), findsNothing);
    expect(find.text('Checkout'), findsNothing);
    expect(find.text('Available in this build'), findsNothing);
    expect(find.text('App language'), findsNothing);
    expect(find.text('English'), findsNothing);
    await tester.scrollUntilVisible(find.text('What is Lens?'), 240);
    await tester.pumpAndSettle();
    expect(find.text('About App'), findsOneWidget);
    expect(find.textContaining('Lens 1.0.0'), findsOneWidget);
    expect(find.text('What is Lens?'), findsOneWidget);
    await tester.ensureVisible(find.text('What is Lens?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('What is Lens?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('find, book, and chat'), findsOneWidget);
  });

  testWidgets('profile header keeps the English layout in Arabic', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ProfileScaffold(
            title: 'Settings',
            showBrand: true,
            embedded: true,
            action: const SizedBox(
              key: Key('header-action'),
              width: 40,
              height: 40,
            ),
            child: const SizedBox.shrink(),
          ),
        ),
      ),
    );

    final brandLeft = tester.getTopLeft(find.byType(BrandHeader)).dx;
    final actionLeft = tester
        .getTopLeft(find.byKey(const Key('header-action')))
        .dx;
    expect(brandLeft, lessThan(actionLeft));
  });

  testWidgets('edit profile shows admin account fields and saves them', (
    tester,
  ) async {
    await SessionStore.instance.login(
      email: 'client@lens.app',
      password: 'password',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: EditProfilePage(home: home()),
      ),
    );
    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.text('Sarah Bennett'), findsWidgets);
    expect(find.textContaining('Cairo'), findsWidgets);
    expect(find.text('Active account'), findsOneWidget);
    expect(find.text('Personal details'), findsOneWidget);
    expect(find.text('Payment methods'), findsOneWidget);
    expect(find.text('Addresses'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Nora Adel');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(SessionStore.instance.account?.name, 'Nora Adel');
  });

  testWidgets('vendor edit profile shows the same admin vendor tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await SessionStore.instance.login(
      email: 'vendor@lens.app',
      password: 'password',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: EditProfilePage(home: home()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Edit Profile'), findsOneWidget);
    expect(find.text('Identity'), findsWidgets);
    expect(find.text('Type profile'), findsOneWidget);
    expect(find.text('Previous projects'), findsOneWidget);
    expect(find.text('Pricing'), findsOneWidget);
    expect(find.text('Bank & payouts'), findsOneWidget);
    expect(find.text('Fahad Photography'), findsWidgets);
    expect(find.text('Vendor type *'), findsOneWidget);
    await tester.ensureVisible(find.text('National ID card'));
    expect(find.text('National ID card'), findsOneWidget);
    await tester.ensureVisible(find.text('Cover image'));
    expect(find.text('Cover image'), findsOneWidget);
    expect(find.text('Pin address on Google Maps'), findsNothing);
    expect(find.text('Zamalek, Cairo'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Display name'),
      'Fahad Light Desk',
    );
    await tester.tap(find.text('Type profile'));
    await tester.pumpAndSettle();
    expect(find.text('Camera type'), findsOneWidget);
    expect(find.text('Primary specialties'), findsOneWidget);
    await tester.tap(find.text('Previous projects'));
    await tester.pumpAndSettle();
    expect(find.text('Add previous project'), findsOneWidget);
    await tester.tap(find.text('Pricing'));
    await tester.pumpAndSettle();
    expect(find.text('Pricing model'), findsWidgets);
    await tester.tap(find.text('Bank & payouts'));
    await tester.pumpAndSettle();
    expect(find.text('Payout method'), findsOneWidget);
    expect(find.text('Bank account'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(SessionStore.instance.account?.vendorName, 'Fahad Light Desk');
  });

  testWidgets('report an issue sends a ticket to support', (tester) async {
    await SessionStore.instance.login(
      email: 'client@lens.app',
      password: 'password',
    );
    await tester.pumpWidget(
      MaterialApp(theme: LensTheme.dark(), home: const ReportIssuePage()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Report an issue'), findsOneWidget);
    expect(find.text('My tickets'), findsOneWidget);
    expect(find.text('New report'), findsOneWidget);
    expect(find.text('Lens support'), findsOneWidget);
    expect(find.text('Send report'), findsOneWidget);
    await tester.tap(find.text('Payment'));
    await tester.pump();
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'Escrow is stuck');
    await tester.enterText(fields.at(1), 'Paid last night and still pending.');
    await tester.pump();
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();
    expect(find.text('Ticket sent.'), findsOneWidget);
    expect(find.textContaining('ISS-'), findsWidgets);
    expect(find.text('Back to profile'), findsOneWidget);
  });
}
