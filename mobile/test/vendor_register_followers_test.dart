import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/auth/vendor_register_page.dart';

void main() {
  testWidgets('blogger signup clarifies follower number fields', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(
          bootstrap: {
            'vendor_types': [
              {'slug': 'bloggers', 'label': 'Bloggers & Influencers'},
            ],
          },
        ),
      ),
    );

    await tester.tap(find.text('Select vendor type *').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloggers & Influencers'));
    await tester.pumpAndSettle();

    expect(find.text('Number of Instagram followers *'), findsOneWidget);
    expect(find.text('Number of followers *'), findsNWidgets(2));
    expect(find.textContaining('Followers Numbers'), findsNothing);
    expect(find.text('Followers *'), findsNothing);
    expect(
      tester.getCenter(find.text('Number of Instagram followers *')).dy,
      lessThan(tester.getCenter(find.text('Instagram link *')).dy),
    );
  });
}
