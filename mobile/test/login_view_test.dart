import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/features/auth/login_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('guest action is visible without scrolling on a phone screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 667);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SafeArea(child: LoginView())),
      ),
    );
    await tester.pump();

    final guestAction = find.text('Continue as a guest');
    final createAccountAction = find.text('Create an Account');
    expect(guestAction, findsOneWidget);
    expect(
      tester.getRect(createAccountAction).bottom,
      lessThan(tester.getRect(guestAction).top),
    );
    expect(tester.getRect(guestAction).bottom, lessThan(667));
  });

  testWidgets('guest action opens the home route', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: LoginView(
              onGuest: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const Scaffold(body: Center(child: Text('Home'))),
                ),
                (route) => false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Continue as a guest'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
  });
}
