import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/app.dart';
import 'package:lens/core/app_password.dart';
import 'package:lens/core/booked_vendors_store.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/favorites_store.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/notifications_store.dart';
import 'package:lens/core/push_alerts.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/features/home/filter_page.dart';
import 'package:lens/features/home/favorite_heart.dart';
import 'package:lens/features/home/book_checkout_page.dart';
import 'package:lens/features/home/book_project_page.dart';
import 'package:lens/features/home/book_review_page.dart';
import 'package:lens/features/bookings/bookings_page.dart';
import 'package:lens/features/home/vendor_chat_page.dart';
import 'package:lens/features/home/category_list_page.dart';
import 'package:lens/features/auth/login_view.dart';
import 'package:lens/features/home/home_page.dart';
import 'package:lens/features/home/search_page.dart';
import 'package:lens/features/home/vendor_profile_page.dart';
import 'package:lens/features/auth/user_register_page.dart';
import 'package:lens/features/auth/vendor_register_page.dart';
import 'package:lens/features/onboarding/onboarding_page.dart';
import 'package:lens/features/profile/profile_page.dart';
import 'package:lens/features/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  test('API defaults to the production service', () {
    expect(LensConfig.apiBaseUrl, 'https://lensapp.org/api');
  });

  testWidgets('search selects its governorate from the current location', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: Scaffold(
          body: SearchPage(
            data: HomeData.fromJson(_bootstrap()),
            currentGovernorateResolver: () async => 'Giza Governorate',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final governorate = tester.widget<Text>(
      find.byKey(const Key('search-current-governorate')),
    );
    expect(governorate.data, 'Giza');
  });

  testWidgets('search shows English governorates with vendors', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: Scaffold(
          body: SearchPage(
            data: HomeData.fromJson(
              _bootstrap()
                ..['cities'] = [
                  {
                    'id': 1,
                    'name': 'Cairo',
                    'name_en': 'Cairo',
                    'name_ar': 'القاهرة',
                  },
                  {
                    'id': 2,
                    'name': 'Giza',
                    'name_en': 'Giza',
                    'name_ar': 'الجيزة',
                  },
                  {
                    'id': 3,
                    'name': 'Matrouh',
                    'name_en': 'Matrouh',
                    'name_ar': 'مطروح',
                  },
                ],
            ),
            currentGovernorateResolver: () async => 'الجيزة',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const Key('search-current-governorate')))
          .data,
      'Giza',
    );

    expect(find.text('Also available in'), findsNothing);

    await tester.tap(find.byKey(const Key('search-current-governorate')));
    await tester.pumpAndSettle();
    expect(find.text('Cairo'), findsWidgets);
    expect(find.text('Giza'), findsWidgets);
    expect(find.text('Matrouh'), findsNothing);
    expect(find.text('القاهرة'), findsNothing);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LensConfig.useNetwork = false;
    FavoritesStore.instance.reset();
    NotificationsStore.instance.reset();
    BookedVendorsStore.instance.clear();
    PushAlerts.instance.reset();
    await SessionStore.instance.reset();
  });

  testWidgets('splash plays the video contained on black', (
    WidgetTester tester,
  ) async {
    final platform = VideoPlayerPlatform.instance;
    final fakePlatform = _FakeSplashVideoPlatform();
    VideoPlayerPlatform.instance = fakePlatform;
    addTearDown(() => VideoPlayerPlatform.instance = platform);

    await tester.pumpWidget(const LensApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(find.byKey(const Key('splash-black-background')), findsOneWidget);
    expect(find.byKey(const Key('splash-video')), findsOneWidget);
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(fakePlatform.sources.single.asset, 'assit/splash.mp4');
    expect(fakePlatform.looping, isFalse);
  });

  testWidgets('onboarding introduces the idea flow', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: OnboardingPage(bootstrap: _bootstrap()),
      ),
    );

    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(
      find.image(const AssetImage('lib/assits/onboard1.png')),
      findsOneWidget,
    );
    expect(find.textContaining('an idea.'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining('confidence.'), findsOneWidget);
    expect(
      find.image(const AssetImage('lib/assits/onboard2.png')),
      findsOneWidget,
    );
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.byType(BrandLogo), findsWidgets);
  });

  testWidgets('onboarding role step continues as guest', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: OnboardingPage(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining('How will you use'), findsOneWidget);
    expect(find.text('Join as User'), findsOneWidget);
    expect(find.text('Join as Vendor'), findsOneWidget);
    await tester.tap(find.text('Join as Vendor'));
    await tester.pump();
    await tester.tap(find.text('Continue as a guest'));
    await tester.pumpAndSettle();
    expect(find.byType(BrandLogo), findsWidgets);
  });

  testWidgets('system back returns to the previous tab', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(BottomAppBar),
        matching: find.text('Search'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);

    final blocked = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(SearchPage), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('system back on home asks before exiting', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    final blocked = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(find.byKey(const Key('exit-app-dialog')), findsOneWidget);
    expect(find.text('Exit Lens?'), findsOneWidget);
    expect(find.byType(AppShell), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exit-app-dialog')), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('system back from last tab goes home then asks to exit', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(BottomAppBar),
        matching: find.text('Profile'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);

    var blocked = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byKey(const Key('exit-app-dialog')), findsNothing);

    blocked = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(blocked, isTrue);
    expect(find.byKey(const Key('exit-app-dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('exit-app-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exit-app-dialog')), findsNothing);
  });

  testWidgets('navbar plus asks guests to sign in before creating', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(
      find.descendant(
        of: find.byType(BottomAppBar),
        matching: find.byIcon(Icons.add),
      ),
      findsOneWidget,
    );
    expect(find.text('Create'), findsNothing);
    expect(
      tester.getSize(
        find
            .ancestor(
              of: find.byIcon(Icons.add),
              matching: find.byType(Container),
            )
            .first,
      ),
      const Size(44, 44),
    );

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(
      find.text('Sign in to book photographers, studios, models and more.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).at(0), 'client@lens.app');
    await tester.enterText(find.byType(TextField).at(1), 'password');
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('What are you creating?'), findsOneWidget);
  });

  testWidgets('navbar plus opens the create flow for signed-in clients', (
    WidgetTester tester,
  ) async {
    await SessionStore.instance.login(
      email: 'client@lens.app',
      password: 'password',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    expect(find.text('What are you creating?'), findsOneWidget);
  });

  testWidgets('client plus guides category choices into recommendations', (
    WidgetTester tester,
  ) async {
    await SessionStore.instance.login(
      email: 'client@lens.app',
      password: 'password',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('What are you creating?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-category-photographer')));
    await tester.pumpAndSettle();
    expect(find.text('STEP 1 OF 4'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-option-service-portrait')));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-option-location-cairo')));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('create-option-budget-under-egp-1-000')),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-option-rating-4-0-')));
    await tester.tap(find.text('Show my recommendations'));
    await tester.pumpAndSettle();

    expect(find.text('Recommended for you'), findsOneWidget);
  });

  testWidgets('home view all opens the matching category', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.ensureVisible(find.byKey(const Key('view-all-photographer')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('view-all-photographer')));
    await tester.pumpAndSettle();
    expect(find.text('Photographers'), findsWidgets);
    expect(find.text('F•••• L••••'), findsWidgets);
    expect(find.text('Fahad Studio Light'), findsNothing);
    expect(find.text('Sort'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('view-all-studio')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('view-all-studio')));
    await tester.pumpAndSettle();
    expect(find.text('Studios'), findsWidgets);
    expect(find.text('N•••• S••••'), findsWidgets);
    expect(find.text('Nile Loft Studio'), findsNothing);
    expect(find.text('Sort'), findsOneWidget);
  });

  testWidgets('client bookings show project under vendor and contact menu', (
    WidgetTester tester,
  ) async {
    await SessionStore.instance.login(
      email: 'client@lens.app',
      password: 'password',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(find.text('My Bookings'), findsOneWidget);
    expect(find.text('Lana Mostafa'), findsOneWidget);
    expect(find.text('Yasmin Hall wedding'), findsOneWidget);
    await tester.tap(find.text('Yasmin Hall wedding'));
    await tester.pumpAndSettle();
    expect(find.text('Available after approval'), findsOneWidget);
    expect(find.text('Pasta_Shot_01.jpg'), findsOneWidget);
    expect(find.text('Refuse'), findsOneWidget);
    expect(find.text('Approve Delivery'), findsOneWidget);
    expect(find.text('Request Edit'), findsOneWidget);
    expect(find.text('1 / 24'), findsOneWidget);
    expect(find.byKey(const Key('deliverables-slider')), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('deliverables-slider')),
      const Offset(-420, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('deliverable-play-1')), findsOneWidget);
    expect(find.text('Highlight_Reel.mp4'), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('deliverables-slider')),
      const Offset(420, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text('Pasta_Shot_01.jpg'), findsOneWidget);
    await tester.tap(find.byKey(const Key('deliverable-thumbnail-0')));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('Approve this delivery?'), findsOneWidget);
    expect(find.text('Approve & Release Funds'), findsOneWidget);
    expect(find.text('Keep Reviewing'), findsOneWidget);
    expect(find.textContaining('EGP 1,980'), findsOneWidget);
    await tester.ensureVisible(find.text('Keep Reviewing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep Reviewing'));
    await tester.pumpAndSettle();
    expect(find.text('Download all files'), findsNothing);
    expect(find.text('Download this file'), findsNothing);
    await tester.tap(find.text('Refuse'));
    await tester.pumpAndSettle();
    expect(
      find.text('Are you sure you want to refuse this project?'),
      findsOneWidget,
    );
    expect(find.textContaining('You can\'t undo this action'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Request Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Request an Edit'), findsOneWidget);
    expect(find.text('What would you like to change?'), findsOneWidget);
    expect(find.text('Send Revision Request'), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve Delivery'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Approve & Release Funds'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve & Release Funds'));
    await tester.pumpAndSettle();
    expect(find.text('Download all files'), findsOneWidget);
    expect(find.text('Download this file'), findsOneWidget);
    expect(find.text('Approve Delivery'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Booking actions').first);
    await tester.pumpAndSettle();
    expect(find.text('Deliverables'), findsOneWidget);
    expect(find.text('Request edit'), findsOneWidget);
    expect(find.text('Approve delivery'), findsOneWidget);
    await tester.tap(find.text('Deliverables'));
    await tester.pumpAndSettle();
    expect(find.text('Approve Delivery'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lana Mostafa'));
    await tester.pumpAndSettle();
    expect(find.byType(VendorProfilePage), findsOneWidget);
    expect(find.text('Call Now'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('Chat in App'), findsOneWidget);
  });

  testWidgets('guest vendor profile masks the name and asks to log in', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.text('Photographers'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(CategoryListPage),
        matching: find.text('F•••• L••••'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(VendorProfilePage), findsOneWidget);
    expect(find.bySemanticsLabel('Create'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(VendorProfilePage),
        matching: find.text('Fahad Studio Light'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(VendorProfilePage),
        matching: find.text('F•••• L••••'),
      ),
      findsOneWidget,
    );
    expect(find.text('Book Now'), findsNothing);
    expect(find.text('Log In'), findsOneWidget);
    await tester.ensureVisible(find.text('Log In'));
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Email'), findsOneWidget);
  });

  testWidgets('home categories show on home without view all', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    expect(find.byKey(const Key('view-all-categories')), findsNothing);
    expect(find.byKey(const Key('home-category-photographer')), findsOneWidget);
    expect(find.byKey(const Key('home-category-videographer')), findsOneWidget);
    expect(find.byKey(const Key('home-category-food_stylist')), findsOneWidget);
    expect(find.text('Photographers'), findsWidgets);
    expect(find.text('Videographers'), findsWidgets);
    expect(find.text('Food Stylists'), findsWidgets);
    await tester.tap(find.byKey(const Key('home-category-videographer')));
    await tester.pumpAndSettle();
    expect(find.text('Sort'), findsOneWidget);
    expect(find.text('Videographers'), findsWidgets);
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('What are you looking to create?'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(BrandLogo), findsWidgets);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('My Bookings'), findsOneWidget);
  });

  testWidgets('home ai search opens the assistant and asks location', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final bootstrap = _bootstrap()..['popular'] = [];
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: bootstrap),
      ),
    );

    expect(
      tester.getSize(find.byKey(const Key('home-ai-search-banner'))).width,
      closeTo(350, 1),
    );
    expect(
      tester.getSize(find.byKey(const Key('home-ai-search-banner'))).height,
      closeTo(62, 1),
    );
    expect(
      tester.getSize(find.byKey(const Key('home-ai-search-button'))),
      const Size(196, 52) * (390 / 767),
    );
    await tester.tap(find.text('AI Search'));
    await tester.pumpAndSettle();
    expect(find.text('AI Search'), findsWidgets);
    expect(find.text('What will you create today?'), findsWidgets);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Voice'), findsOneWidget);
    await tester.tap(find.text('Wedding photographer next month, mid budget'));
    await tester.pumpAndSettle();
    expect(find.textContaining('governorate'), findsOneWidget);
  });

  testWidgets('home follows enabled admin features', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(767, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    expect(find.byType(BrandLogo), findsWidgets);
    expect(
      find.image(const AssetImage('lib/assits/lenslogo_mark.png')),
      findsWidgets,
    );
    expect(find.byType(BrandLogo), findsWidgets);
    expect(find.text('AI Search'), findsOneWidget);
    expect(find.text('Photographers'), findsOneWidget);
    final aiBannerSize = tester.getSize(
      find.byKey(const Key('home-ai-search-banner')),
    );
    expect(aiBannerSize.width, closeTo(689, 1));
    expect(aiBannerSize.height, 122);
    expect(
      tester.getSize(find.byKey(const Key('home-ai-search-button'))),
      const Size(196, 52),
    );
    expect(find.byKey(const Key('home-category-videographer')), findsOneWidget);
    expect(find.byKey(const Key('home-category-reels')), findsOneWidget);
    expect(find.byKey(const Key('home-category-model')), findsOneWidget);
    expect(find.byKey(const Key('home-category-studio')), findsOneWidget);
    expect(find.byKey(const Key('home-category-ugc')), findsOneWidget);
    expect(find.byKey(const Key('home-category-food_stylist')), findsOneWidget);
    expect(find.byKey(const Key('home-category-ai_video')), findsNothing);
    expect(find.byKey(const Key('home-category-voiceover')), findsNothing);
    expect(find.text('F•••• L••••', skipOffstage: false), findsOneWidget);
    expect(find.text('Fahad Studio Light', skipOffstage: false), findsNothing);
    expect(find.text('Featured Studios', skipOffstage: false), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsWidgets);
    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
    await tester.tap(find.byTooltip('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginView), findsOneWidget);
    expect(find.textContaining('Welcome'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FavoriteHeart).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guest-favorite-dialog')), findsOneWidget);
    expect(find.text("You're not signed in"), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    // Guests must not get fake Favorites / Notifications badge counts.
    expect(find.text('1'), findsNothing);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginView), findsOneWidget);
    expect(find.textContaining('Welcome'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Bookings'), findsOneWidget);
    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome'), findsOneWidget);
    expect(find.text('Create an Account'), findsOneWidget);
    expect(
      find.image(const AssetImage('lib/assits/login.png')),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'client@lens.app',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('My Bookings'), findsOneWidget);
    expect(find.text('Lana Mostafa'), findsOneWidget);
    expect(find.text('Yasmin Hall wedding'), findsOneWidget);
    expect(find.text('Cancel Booking'), findsWidgets);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('What are you looking to create?'), findsOneWidget);
    expect(find.text('Explore near you'), findsOneWidget);
    expect(find.text('Recommended for you'), findsOneWidget);
    expect(find.text('View Map'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search photographers, studios, models...'));
    await tester.pumpAndSettle();
    expect(find.text('What are you looking to create?'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    final menuAfterEntry = tester.getRect(
      find.byKey(const Key('lens-side-menu'), skipOffstage: false),
    );
    expect(menuAfterEntry.left, closeTo(419, 1));
    expect(find.byTooltip('Close'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color ==
                const Color(0xFF111216),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('lens-side-menu')),
        matching: find.byType(BrandLogo),
      ),
      findsOneWidget,
    );
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Favorites'), findsWidgets);
    expect(find.text('Bookings'), findsWidgets);
    expect(find.text('Search'), findsWidgets);
    expect(find.text('Profile'), findsWidgets);
    expect(find.text('Notifications'), findsWidgets);
    expect(find.text('Messages'), findsWidgets);
    expect(find.text('Report an Issue'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('App Settings', skipOffstage: false),
      120,
      scrollable: find.descendant(
        of: find.byKey(const Key('lens-side-menu')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('App Settings'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Delete account', skipOffstage: false),
      120,
      scrollable: find.descendant(
        of: find.byKey(const Key('lens-side-menu')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Log Out'), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('App Settings', skipOffstage: false),
      -120,
      scrollable: find.descendant(
        of: find.byKey(const Key('lens-side-menu')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('App Settings'));
    await tester.pumpAndSettle();
    expect(find.text('App Settings'), findsWidgets);
    expect(find.text('Push notifications'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Photographers'));
    await tester.pumpAndSettle();
    expect(find.text('Sort'), findsOneWidget);
    expect(find.text('Filter'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('F•••• L••••'), findsOneWidget);
    expect(find.text('Fahad Studio Light'), findsNothing);
    await tester.tap(find.text('F•••• L••••'));
    await tester.pumpAndSettle();
    expect(find.text('Book Now'), findsOneWidget);
    await tester.ensureVisible(find.text('Book Now'));
    await tester.tap(find.text('Book Now'));
    await tester.pumpAndSettle();
    expect(find.text('Choose Your Date'), findsOneWidget);
    final now = DateTime.now();
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    expect(find.text('${months[now.month - 1]} ${now.year}'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Tell them about your project'), findsOneWidget);
    expect(find.text('Shoot type *'), findsOneWidget);
    final projectScroll = find
        .descendant(
          of: find.byType(BookProjectPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.enterText(
      find.widgetWithText(TextField, 'E.g. Summer Menu Campaign'),
      'Summer Menu Campaign',
    );
    await tester.tap(find.text('Select Shoot type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wedding'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Half-day price (6 hours)'),
      240,
      scrollable: projectScroll,
    );
    await tester.tap(find.text('Half-day price (6 hours)'));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('Pin on Google Maps'),
      240,
      scrollable: projectScroll,
    );
    await tester.tap(find.text('Pin on Google Maps'));
    await tester.pumpAndSettle();
    expect(find.text('Pin on Google Maps'), findsWidgets);
    await tester.tap(find.text('Zamalek, Cairo'));
    await tester.pump();
    await tester.tap(find.text('Use this location'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.widgetWithText(
        TextField,
        'Tell us about your project, goals, and what you have in mind...',
      ),
      240,
      scrollable: find
          .descendant(
            of: find.byType(BookProjectPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Tell us about your project, goals, and what you have in mind...',
      ),
      'Lifestyle plates and close-ups of the new summer menu.',
    );
    expect(find.text('Review Booking'), findsOneWidget);
    await tester.ensureVisible(find.text('Review Booking'));
    await tester.tap(find.text('Review Booking'));
    await tester.pumpAndSettle();
    expect(find.text('Review Your Booking'), findsOneWidget);
    final reviewScroll = find
        .descendant(
          of: find.byType(BookReviewPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Zamalek, Cairo'),
      240,
      scrollable: reviewScroll,
    );
    expect(find.text('Zamalek, Cairo'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Summer Menu Campaign'),
      240,
      scrollable: reviewScroll,
    );
    expect(find.text('Summer Menu Campaign'), findsOneWidget);
    expect(find.text('Wedding'), findsOneWidget);
    expect(find.text('Half-day price (6 hours)'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Lifestyle plates'),
      240,
      scrollable: reviewScroll,
    );
    expect(find.textContaining('Lifestyle plates'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Lens platform fee (10%)'),
      240,
      scrollable: reviewScroll,
    );
    expect(find.text('Lens platform fee (10%)'), findsOneWidget);
    expect(find.text('Continue to Payment'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue to Payment'));
    await tester.tap(find.text('Continue to Payment'));
    await tester.pumpAndSettle();
    expect(find.text('Secure Checkout'), findsOneWidget);
    expect(find.text('Summer Menu Campaign'), findsOneWidget);
    expect(find.textContaining('Zamalek'), findsWidgets);
    final checkoutScroll = find
        .descendant(
          of: find.byType(BookCheckoutPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Bank card'),
      280,
      scrollable: checkoutScroll,
    );
    expect(find.text('Bank card'), findsOneWidget);
    expect(find.text('Mobile wallet'), findsOneWidget);
    expect(find.text('PayPal'), findsWidgets);
    await tester.tap(find.text('Bank card'));
    await tester.pumpAndSettle();
    expect(find.text('Cardholder name'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('card-holder')),
      'Sarah Bennett',
    );
    await tester.enterText(
      find.byKey(const Key('card-number')),
      '4242424242424242',
    );
    await tester.enterText(find.byKey(const Key('card-expiry')), '1228');
    await tester.enterText(find.byKey(const Key('card-cvv')), '123');
    await tester.ensureVisible(find.text('Save Bank card'));
    await tester.tap(find.text('Save Bank card'));
    await tester.pumpAndSettle();
    expect(find.byType(BookCheckoutPage), findsOneWidget);
    expect(find.textContaining('Visa'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Promo code'),
      240,
      scrollable: find
          .descendant(
            of: find.byType(BookCheckoutPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Promo code'), findsOneWidget);
    expect(find.text('Confirm & Pay'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirm & Pay'));
    await tester.tap(find.text('Confirm & Pay'));
    await tester.pumpAndSettle();
    expect(find.text("You're booked."), findsOneWidget);
    expect(find.text('View Booking'), findsOneWidget);
    expect(find.text('Message Creator'), findsOneWidget);
    await tester.tap(find.text('Message Creator'));
    await tester.pumpAndSettle();
    expect(find.byType(VendorChatPage), findsOneWidget);
    expect(find.text('Type a message...'), findsOneWidget);
    Navigator.of(tester.element(find.byType(VendorChatPage))).pop();
    await tester.pumpAndSettle();
    expect(find.text("You're booked."), findsOneWidget);
    await tester.tap(find.text('View Booking'));
    await tester.pumpAndSettle();
    expect(find.byType(BookingsPage), findsOneWidget);
    expect(find.text('My Bookings'), findsOneWidget);
    expect(find.text("You're booked."), findsNothing);
    expect(find.byType(VendorChatPage), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(BookingsPage),
        matching: find.byIcon(Icons.chevron_left_rounded),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Photographers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fahad Studio Light'));
    await tester.pumpAndSettle();
    expect(find.text('Watch Showreel'), findsOneWidget);
    expect(find.text('Portfolio'), findsOneWidget);
    expect(find.text('Available this weekend'), findsOneWidget);
    expect(find.text('Book Now'), findsOneWidget);
    expect(find.text('Call Now'), findsNothing);
    expect(find.text('WhatsApp'), findsNothing);
    expect(find.text('Chat in App'), findsNothing);
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sort'));
    await tester.pumpAndSettle();
    expect(find.text('Top Rated'), findsOneWidget);
    expect(find.text('Best Review'), findsOneWidget);
    expect(find.text('Lowest to Highest'), findsOneWidget);
    expect(find.text('Highest to Lowest'), findsOneWidget);
    expect(find.text('Apply'), findsOneWidget);
    expect(find.text('Clear All'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    expect(find.text('Filter Photographers'), findsOneWidget);
    expect(find.text('Reset All'), findsOneWidget);
    expect(find.text('Service Type'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Price Range (EGP)', skipOffstage: false), findsOneWidget);
    expect(find.text('Minimum Rating', skipOffstage: false), findsOneWidget);
    expect(find.text('Availability', skipOffstage: false), findsOneWidget);
    expect(find.text('Apply Filters'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(find.text('Search in this area'), findsOneWidget);
    expect(find.text('List'), findsOneWidget);
    expect(find.text('All Types'), findsOneWidget);
    expect(find.textContaining('Sort by'), findsOneWidget);
  });

  testWidgets('home categories mirror every bootstrap vendor type from admin', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    expect(find.byKey(const Key('home-category-photographer')), findsOneWidget);
    expect(find.byKey(const Key('home-category-videographer')), findsOneWidget);
    expect(find.byKey(const Key('home-category-reels')), findsOneWidget);
    expect(find.byKey(const Key('home-category-model')), findsOneWidget);
    expect(find.byKey(const Key('home-category-studio')), findsOneWidget);
    expect(find.byKey(const Key('home-category-ugc')), findsOneWidget);
    expect(find.byKey(const Key('home-category-food_stylist')), findsOneWidget);
    expect(find.byKey(const Key('home-category-ai_video')), findsNothing);
    expect(find.byKey(const Key('home-category-voiceover')), findsNothing);

    await tester.tap(find.byKey(const Key('home-category-food_stylist')));
    await tester.pumpAndSettle();
    expect(find.text('Food Stylists'), findsWidgets);
  });

  testWidgets('home hides AI and bookings when features are off', (
    WidgetTester tester,
  ) async {
    final payload = _bootstrap();
    (payload['features'] as Map<String, bool>)
      ..['ai_assistant'] = false
      ..['bookings'] = false
      ..['notifications'] = false
      ..['filters'] = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: payload),
      ),
    );

    expect(find.text('AI Search'), findsNothing);
    expect(find.text('Bookings'), findsNothing);
    expect(find.text('Photographers'), findsOneWidget);
  });

  testWidgets('profile tab matches the user account screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Guest'), findsOneWidget);
    expect(find.text('Not signed in'), findsOneWidget);
    expect(find.text('Sign in to manage bookings'), findsOneWidget);
    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Canceled'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(3));
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Arabic'), findsOneWidget);
    expect(find.text('My Bookings'), findsOneWidget);
    expect(find.text('Saved Vendors'), findsOneWidget);
    expect(find.text('Payment Methods'), findsOneWidget);
    expect(find.text('Addresses'), findsOneWidget);
    await tester.tap(find.text('Payment Methods'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Payment Methods'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Register'), 240);
    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('App Settings'), findsWidgets);
    expect(find.text('Log Out'), findsNothing);
    expect(find.text('Delete account'), findsNothing);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Register'), findsOneWidget);
  });

  testWidgets('bookings tab shows incoming list after vendor sign in', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.text('Bookings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'vendor@lens.app',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Incoming bookings'), findsOneWidget);
    expect(find.text('Sarah Bennett'), findsWidgets);
    expect(find.text('LN-1003'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('incoming-accept')));
    expect(find.byKey(const Key('incoming-accept')), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('incoming-accept'))).dy,
      lessThan(tester.getTopLeft(find.text('Decline')).dy),
    );
  });

  testWidgets('onboarding continue opens registration for the chosen role', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: OnboardingPage(bootstrap: _bootstrap()),
      ),
    );

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join as Vendor'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Identity'), findsOneWidget);
    expect(find.text('Vendor type *'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    await tester.ensureVisible(find.text('National ID card *'));
    expect(find.text('National ID card *'), findsOneWidget);
    await tester.ensureVisible(find.text('Cover image *'));
    expect(find.text('Cover image *'), findsOneWidget);
    expect(find.text('Pin address on Google Maps (optional)'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join as User'));
    await tester.pumpAndSettle();
    expect(find.text('Not available right now'), findsOneWidget);
    expect(
      find.text('Joining as a user is not available at the moment.'),
      findsOneWidget,
    );
    expect(find.text('Create your account'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  });

  testWidgets('vendor register continues through numbered admin steps', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: _bootstrap()),
      ),
    );

    expect(find.text('Identity'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Full name *'),
      'Yasmin Lens',
    );
    expect(find.text('Gender *'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Email *'),
      'yasmin@lens.app',
    );
    await tester.ensureVisible(find.byKey(const Key('register-email-verify')));
    await tester.tap(find.byKey(const Key('register-email-verify')));
    await tester.pumpAndSettle();
    expect(find.text('Email verified'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Phone 010 / 011 / 012 / 015 *'),
      '01055550011',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password * (${AppPassword.hintDetail})'),
      'Password1!',
    );
    expect(find.text('Select vendor type *'), findsWidgets);
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();
    expect(find.text('Identity'), findsOneWidget);
    expect(find.text('Photographer profile'), findsNothing);
  });

  testWidgets('vendor can type an address or choose a map pin', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: _bootstrap()),
      ),
    );

    final addressField = find.widgetWithText(TextField, 'Address *');
    expect(addressField, findsOneWidget);
    await tester.enterText(addressField, 'Zamalek, Cairo');
    expect(
      tester.widget<TextField>(addressField).controller!.text,
      'Zamalek, Cairo',
    );
    expect(find.text('Pin address on Google Maps (optional)'), findsOneWidget);
  });

  testWidgets('vendor type loads the matching type profile', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: _bootstrap(), editing: true),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.text('Photographers').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Studios'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Type profile'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Previous locations next.'), findsOneWidget);
    expect(find.text('Studio Type'), findsWidgets);
    expect(find.textContaining('Features & equipment *'), findsOneWidget);
    expect(find.textContaining('Camera type *'), findsNothing);

    await tester.tap(find.text('Previous locations'));
    await tester.pumpAndSettle();
    expect(find.text('Add previous Location'), findsOneWidget);
    await tester.tap(find.text('Add previous Location'));
    await tester.pump();
    expect(find.text('Location 1'), findsOneWidget);
    expect(find.text('Location name'), findsOneWidget);
    expect(find.text('Project 1'), findsNothing);
    expect(find.text('Project title'), findsNothing);
  });

  testWidgets('voice over projects offer video and voice samples only', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final bootstrap = _bootstrap();
    (bootstrap['vendor_types'] as List<dynamic>).add({
      'slug': 'voice',
      'label': 'Voice Over',
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: bootstrap, editing: true),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Photographers').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voice Over'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Previous projects').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add previous project'));
    await tester.pumpAndSettle();

    expect(find.text('Item type'), findsNothing);
    expect(find.text('Photo'), findsNothing);
    expect(find.text('Add photos / gallery'), findsNothing);
    expect(find.text('Add videos'), findsNothing);
    expect(find.text('Add file'), findsOneWidget);
  });

  testWidgets('user register continues through numbered admin steps', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: UserRegisterPage(bootstrap: _bootstrap()),
      ),
    );

    expect(find.text('Create your account'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Full name *'),
      'Mona Client',
    );
    expect(find.text('Gender *'), findsOneWidget);
    await tester.tap(find.byKey(const Key('register-gender-female')));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'Email *'),
      'mona@lens.app',
    );
    await tester.ensureVisible(find.byKey(const Key('register-email-verify')));
    await tester.tap(find.byKey(const Key('register-email-verify')));
    await tester.pumpAndSettle();
    expect(find.text('Email verified'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Password * (${AppPassword.hintDetail})'),
      'Password1!',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirm password *'),
      'Password1!',
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Governorate *'), findsWidgets);
    expect(find.text('Language *'), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextField, 'Phone 010 / 011 / 012 / 015 *'),
      '01234567890',
    );
    await tester.tap(find.text('Governorate *').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cairo').last);
    await tester.pumpAndSettle();
    expect(find.text('Personal photo *'), findsOneWidget);
    await tester.tap(find.byKey(const Key('client-register-avatar')));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(SessionStore.instance.isClient, isTrue);
  });

  testWidgets('user register requires an egyptian mobile number', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: UserRegisterPage(bootstrap: _bootstrap()),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Full name *'),
      'Mona Client',
    );
    await tester.tap(find.byKey(const Key('register-gender-female')));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextField, 'Email *'),
      'mona2@lens.app',
    );
    await tester.ensureVisible(find.byKey(const Key('register-email-verify')));
    await tester.tap(find.byKey(const Key('register-email-verify')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Password * (${AppPassword.hintDetail})'),
      'Password1!',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Confirm password *'),
      'Password1!',
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Phone 010 / 011 / 012 / 015 *'),
      '01912345678',
    );
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.textContaining('Egyptian mobile number'), findsOneWidget);
    expect(SessionStore.instance.isGuest, isTrue);
  });

  testWidgets('home search filter opens a professional filter studio', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: _bootstrap()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-filter-button')));
    await tester.pumpAndSettle();

    expect(find.text('Filter Photographers'), findsOneWidget);
    expect(find.text('Creator type'), findsOneWidget);
    expect(find.text('Refine results'), findsOneWidget);
    expect(find.text('Videographers'), findsWidgets);
    expect(find.text('Service Type'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Reset All'), findsOneWidget);
    expect(find.text('Apply Filters'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.text('Studios').last);
    await tester.pumpAndSettle();
    expect(find.text('Filter Studios'), findsOneWidget);
    expect(find.text('Studio Type'), findsOneWidget);

    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Studios'), findsWidgets);
    expect(find.text('Filter'), findsOneWidget);
  });

  testWidgets('models filter shows the admin catalog', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    CategoryFilters? resetResult;
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    resetResult = await Navigator.of(context)
                        .push<CategoryFilters>(
                          MaterialPageRoute(
                            builder: (_) => const FilterPage(
                              title: 'Models',
                              vendorTypeSlug: 'model',
                            ),
                          ),
                        );
                  },
                  child: const Text('Open Filters'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open Filters'));
    await tester.pumpAndSettle();

    expect(find.text('Filter Models'), findsOneWidget);
    expect(find.text('Reset All'), findsOneWidget);
    expect(find.text('Women'), findsOneWidget);
    expect(find.text('Kids'), findsOneWidget);
    expect(find.text('18 - 50 years'), findsOneWidget);
    await tester.tap(find.text('Kids'));
    await tester.pumpAndSettle();
    expect(find.text('Filter Models (Kids)'), findsOneWidget);
    expect(find.text('1 - 6 years'), findsOneWidget);
    expect(find.text('7 - 12'), findsOneWidget);
    expect(find.text('6 years'), findsOneWidget);
    expect(find.text('1 - 6'), findsOneWidget);
    await tester.ensureVisible(find.text('Fashion'));
    await tester.tap(find.text('Fashion'));
    await tester.pumpAndSettle();
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Educational'), findsOneWidget);
    expect(find.text('Social Media'), findsOneWidget);
    expect(find.text('Age Range'), findsOneWidget);
    expect(find.text('Height (cm)'), findsOneWidget);
    expect(find.text('70 - 90'), findsOneWidget);
    expect(find.text('110 - 130'), findsOneWidget);
    expect(find.text('T-Shirt / Tops'), findsNothing);
    expect(find.text('Pants / Bottoms (Waist)'), findsNothing);
    expect(find.text('Shoes (EU)'), findsOneWidget);
    expect(find.text('45+'), findsOneWidget);
    expect(find.text('Search city or area'), findsOneWidget);
    expect(find.text('Cairo'), findsOneWidget);
    expect(find.text('6th of October'), findsOneWidget);
    expect(find.text('10th of Ramadan'), findsOneWidget);
    expect(find.text('EGP 500'), findsWidgets);
    expect(find.text('4.0+'), findsOneWidget);
    expect(find.text('Any Date'), findsOneWidget);
    expect(find.text('Apply Filters'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    await tester.tap(find.byKey(const Key('filter-reset-all')));
    await tester.pumpAndSettle();
    expect(find.text('Open Filters'), findsOneWidget);
    expect(resetResult, isNotNull);
    expect(resetResult!.isClearedFor('model'), isTrue);
    expect(resetResult!.services, isEmpty);
    expect(resetResult!.gender, 'All');
  });

  testWidgets('studios filter shows the admin catalog', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: const FilterPage(title: 'Studios', vendorTypeSlug: 'studio'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Filter Studios'), findsOneWidget);
    expect(find.text('Studio Type'), findsOneWidget);
    expect(find.text('All Types'), findsOneWidget);
    expect(find.text('Photo Studio'), findsOneWidget);
    expect(find.text('Podcast Studio'), findsOneWidget);
    expect(find.text('Event Space'), findsOneWidget);
    expect(find.text('Search city or area'), findsOneWidget);
    expect(find.text('New Cairo'), findsOneWidget);
    expect(find.text('Zamalek'), findsOneWidget);
    expect(find.text('Sheikh Zayed'), findsOneWidget);
    expect(find.text('Nasr City'), findsOneWidget);
    expect(find.text('Price Range (EGP/hour)'), findsOneWidget);
    expect(find.text('Under 100'), findsOneWidget);
    expect(find.text('2,000+'), findsWidgets);
    expect(find.textContaining('EGP '), findsWidgets);
    expect(find.text('Studio Size (m²)'), findsOneWidget);
    expect(find.text('Under 50'), findsOneWidget);
    expect(find.text('Features & Equipment'), findsOneWidget);
    expect(find.text('All Equipment'), findsOneWidget);
    expect(find.text('Podcast Setup'), findsOneWidget);
    expect(find.text('Makeup Room'), findsOneWidget);
    expect(find.text('Natural Light'), findsOneWidget);
    expect(find.text('Any Rating'), findsOneWidget);
    expect(find.text('3.5+'), findsOneWidget);
    expect(find.text('Verified Only'), findsOneWidget);
    expect(find.text('Show only verified studios'), findsOneWidget);
    expect(find.text('Apply Filters'), findsOneWidget);
  });

  testWidgets('ugc filter shows the admin catalog', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: const FilterPage(title: 'UGC Creators', vendorTypeSlug: 'ugc'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Filter UGC Creators'), findsOneWidget);
    expect(find.text('Category / Niche'), findsOneWidget);
    expect(find.text('All Categories'), findsOneWidget);
    expect(find.text('Beauty'), findsOneWidget);
    expect(find.text('Food & Beverages'), findsOneWidget);
    expect(find.text('Home & Living'), findsOneWidget);
    expect(find.text('City (Egypt)'), findsOneWidget);
    expect(find.text('All Cities'), findsOneWidget);
    expect(find.text('Sharm El Sheikh'), findsOneWidget);
    expect(find.text('Accent'), findsOneWidget);
    expect(find.text('Egyptian'), findsOneWidget);
    expect(find.text('Shami (Levantine)'), findsOneWidget);
    expect(find.text('Followers Count'), findsOneWidget);
    expect(find.text('Under 1K'), findsOneWidget);
    expect(find.text('500K - 1M+'), findsOneWidget);
    expect(find.text('Price Range (EGP / video)'), findsOneWidget);
    expect(find.text('Content Type'), findsOneWidget);
    expect(find.text('Unboxing'), findsOneWidget);
    expect(find.text('Trend / Challenge'), findsOneWidget);
    expect(find.text('UGC Ads'), findsOneWidget);
    expect(find.text('Non-binary'), findsOneWidget);
    expect(find.text('Age range'), findsOneWidget);
    expect(find.text('18 - 24'), findsOneWidget);
    expect(find.text('All Languages'), findsOneWidget);
    expect(find.text('Bilingual'), findsOneWidget);
    expect(find.text('Any Time'), findsOneWidget);
    expect(find.text('Apply Filters'), findsOneWidget);
  });

  testWidgets('food stylists filter shows the admin catalog', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: const FilterPage(
          title: 'Food Stylists',
          vendorTypeSlug: 'food_stylist',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Filter Food Stylists'), findsOneWidget);
    expect(find.text('Category / Expertise'), findsOneWidget);
    expect(find.text('All Expertise'), findsOneWidget);
    expect(find.text('Recipe Development'), findsOneWidget);
    expect(find.text('Food Photography'), findsOneWidget);
    expect(find.text('Props Styling'), findsOneWidget);
    expect(find.text('Cuisine / Food Type'), findsOneWidget);
    expect(find.text('All Cuisines'), findsOneWidget);
    expect(find.text('Middle Eastern'), findsOneWidget);
    expect(find.text('Desserts & Bakery'), findsOneWidget);
    expect(find.text('Fine Dining'), findsOneWidget);
    expect(find.text('Egyptian Cities'), findsOneWidget);
    expect(find.text('Sharm El Sheikh'), findsOneWidget);
    expect(find.text('Beni Suef'), findsOneWidget);
    expect(find.text('Price Range (EGP / video)'), findsOneWidget);
    expect(find.text('Under 500'), findsOneWidget);
    expect(find.text('Content Type'), findsOneWidget);
    expect(find.text('Recipe Video'), findsOneWidget);
    expect(find.text('Product Shoot'), findsOneWidget);
    expect(find.text('Social Media Content'), findsOneWidget);
    expect(find.text('Apply Filters'), findsOneWidget);
  });
}

Map<String, dynamic> _bootstrap() {
  return {
    'tagline': 'Find. Book. Create.',
    'ai_prompt': 'What will you create today?',
    'ai_helper':
        'Describe your idea and let AI find the right creatives for you.',
    'search_placeholder': 'Search photographers, studios, models...',
    'unread_notifications': 0,
    'features': {
      'ai_assistant': true,
      'bookings': true,
      'notifications': true,
      'filters': true,
      'badges': true,
      'reviews': true,
      'vendor_photographers': true,
      'favorites': true,
      'chat': true,
      'issue_reports': true,
    },
    'vendor_types': [
      {'slug': 'photographer', 'label': 'Photographers'},
      {'slug': 'videographer', 'label': 'Videographers'},
      {'slug': 'reels', 'label': 'Reels Creators'},
      {'slug': 'model', 'label': 'Models'},
      {'slug': 'studio', 'label': 'Studios'},
      {'slug': 'ugc', 'label': 'UGC Creators'},
      {'slug': 'food_stylist', 'label': 'Food Stylists'},
    ],
    'categories': [
      {'slug': 'fnb', 'label': 'Food & Drinks'},
      {'slug': 'wedding', 'label': 'Weddings & Parties'},
      {'slug': 'events', 'label': 'Events'},
      {'slug': 'product', 'label': 'Products & E-Commerce'},
      {'slug': 'photosession', 'label': 'Personal Photoshoot'},
      {'slug': 'corporate', 'label': 'Corporate & Business'},
    ],
    'cities': [
      {'id': 1, 'name': 'Cairo'},
      {'id': 2, 'name': 'Giza'},
    ],
    'banks': [
      {'id': 'Banque Misr', 'label': 'Banque Misr'},
    ],
    'telecom_wallets': [
      {'id': 'vodafone', 'label': 'Vodafone Cash'},
    ],
    'popular': [
      {
        'slug': 'photographer',
        'title': 'Popular Photographer',
        'vendors': [
          {
            'id': 1,
            'display_name': 'Fahad Studio Light',
            'vendor_type': 'photographer',
            'vendor_type_name': 'Photographer',
            'city': 'Cairo',
            'location': 'Cairo, Egypt',
            'rating_avg': '4.90',
            'rating_count': '37',
            'badges': ['top-rated', 'verified'],
            'initials': 'FL',
            'tags': ['F&B', 'Events', 'Product'],
            'starting_from': 2500,
            'hourly_price': 900,
            'half_day_price': 2500,
            'full_day_price': 4250,
            'verified': true,
          },
        ],
      },
      {
        'slug': 'studio',
        'title': 'Featured Studios',
        'vendors': [
          {
            'id': 2,
            'display_name': 'Nile Loft Studio',
            'vendor_type': 'studio',
            'vendor_type_name': 'Studio',
            'city': 'Cairo',
            'location': 'Cairo, Egypt',
            'rating_avg': 4.7,
            'rating_count': 28,
            'badges': [],
            'initials': 'NS',
          },
        ],
      },
    ],
  };
}

class _FakeSplashVideoPlatform extends VideoPlayerPlatform {
  int _nextPlayerId = 0;
  final Map<int, StreamController<VideoEvent>> _streams = {};
  final List<DataSource> sources = [];
  bool looping = true;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = _nextPlayerId++;
    sources.add(options.dataSource);
    _streams[id] = StreamController<VideoEvent>.broadcast(
      onListen: () {
        _streams[id]!.add(
          VideoEvent(
            eventType: VideoEventType.initialized,
            duration: const Duration(milliseconds: 4938),
            size: const Size(2160, 3840),
          ),
        );
      },
    );
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _streams[playerId]!.stream;

  @override
  Future<void> setLooping(int playerId, bool looping) async {
    this.looping = looping;
  }

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();

  @override
  Future<void> dispose(int playerId) async {
    await _streams.remove(playerId)?.close();
  }
}
