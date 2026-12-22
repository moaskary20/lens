import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/demo_bootstrap.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/shell/app_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LensConfig.useNetwork = false;
    await SessionStore.instance.reset();
  });

  testWidgets('guest side menu has no delete account', (tester) async {
    tester.view.physicalSize = const Size(767, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: DemoBootstrap.payload()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Delete account'), findsNothing);
  });

  testWidgets('logged-in side menu ends with delete account', (tester) async {
    tester.view.physicalSize = const Size(767, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await SessionStore.instance.login(
      email: 'client@lens.app',
      password: 'password',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LensTheme.dark(),
        home: AppShell(bootstrap: DemoBootstrap.payload()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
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
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Delete account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(SessionStore.instance.account, isNotNull);
  });
}
