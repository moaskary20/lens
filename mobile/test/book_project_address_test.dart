import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/home/book_draft.dart';
import 'package:lens/features/home/book_project_page.dart';
import 'package:lens/features/home/book_review_page.dart';

void main() {
  late bool previousUseNetwork;

  setUp(() {
    previousUseNetwork = LensConfig.useNetwork;
    LensConfig.useNetwork = false;
  });

  tearDown(() {
    LensConfig.useNetwork = previousUseNetwork;
  });

  testWidgets('customer can continue booking with a typed address only', (
    WidgetTester tester,
  ) async {
    final home = HomeData.fromJson({});
    final vendor = VendorCard.fromJson({
      'id': 1,
      'display_name': 'Cairo Studio',
      'vendor_type': 'photographer',
      'vendor_type_name': 'Photographer',
      'city': 'Cairo',
      'half_day_price': 1800,
    });
    final draft = BookDraft(
      vendor: vendor,
      home: home,
      dateLabel: 'Saturday',
      time: '10:00 AM',
      projectType: 'Wedding',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: BookProjectPage(draft: draft),
      ),
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'E.g. Summer Menu Campaign'),
      'Wedding shoot',
    );
    await tester.tap(find.text('Half-day price (6 hours)'));
    await tester.pump();
    final projectScroll = find
        .descendant(
          of: find.byType(BookProjectPage),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('booking-address')),
      240,
      scrollable: projectScroll,
    );
    expect(find.text('Address *'), findsOneWidget);
    expect(find.text('Location (optional)'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('booking-address')),
      'Apt 5, Zamalek, Cairo',
    );
    expect(draft.location, isEmpty);
    expect(draft.latitude, isNull);
    expect(draft.longitude, isNull);
    await tester.scrollUntilVisible(
      find.widgetWithText(
        TextField,
        'Tell us about your project, goals, and what you have in mind...',
      ),
      240,
      scrollable: projectScroll,
    );
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Tell us about your project, goals, and what you have in mind...',
      ),
      'Wedding portraits.',
    );

    await tester.ensureVisible(find.text('Review Booking'));
    await tester.tap(find.text('Review Booking'));
    await tester.pumpAndSettle();

    expect(find.byType(BookReviewPage), findsOneWidget);
    expect(find.text('Apt 5, Zamalek, Cairo'), findsOneWidget);
    expect(find.text('Manually entered address'), findsOneWidget);
  });
}
