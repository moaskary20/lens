import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/config.dart';
import 'package:lens/features/home/vendor_project_page.dart';

void main() {
  testWidgets('project photo gallery arrows navigate all photos', (
    tester,
  ) async {
    final useNetwork = LensConfig.useNetwork;
    LensConfig.useNetwork = false;
    addTearDown(() => LensConfig.useNetwork = useNetwork);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => openProjectPhotoGallery(
                context,
                urls: const ['one.jpg', 'two.jpg', 'three.jpg'],
              ),
              child: const Text('Open photos'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open photos'));
    await tester.pumpAndSettle();

    expect(find.text('1/3'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_left_rounded),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Next photo'));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);

    await tester.tap(find.byTooltip('Next photo'));
    await tester.pumpAndSettle();
    expect(find.text('3/3'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right_rounded),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.byTooltip('Previous photo'));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
  });
}
