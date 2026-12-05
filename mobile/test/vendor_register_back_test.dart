import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/auth/vendor_register_page.dart';

void main() {
  testWidgets('Android back returns to the previous vendor registration step', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: VendorRegisterPage(bootstrap: const {}, initialStep: 2),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Previous projects'), findsOneWidget);

    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(handled, isTrue);
    expect(find.text('Photographer profile'), findsOneWidget);
    expect(find.byType(VendorRegisterPage), findsOneWidget);
  });
}
