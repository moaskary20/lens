import 'package:flutter/material.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/auth/login_view.dart';
import 'package:lens/features/shell/app_shell.dart';

class AuthNav {
  const AuthNav._();

  static Future<void> openLogin(
    BuildContext context, {
    required Map<String, dynamic> bootstrap,
    bool clearStack = false,
  }) async {
    final payload = Map<String, dynamic>.from(bootstrap);
    final route = MaterialPageRoute<void>(
      builder: (routeContext) => Scaffold(
        backgroundColor: LensColors.charcoal,
        body: SafeArea(
          child: LoginView(
            bootstrap: payload,
            onSuccess: () {
              Navigator.of(routeContext).pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) => AppShell(bootstrap: payload),
                ),
                (route) => false,
              );
            },
            onGuest: () {
              Navigator.of(routeContext).pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) => AppShell(bootstrap: payload),
                ),
                (route) => false,
              );
            },
          ),
        ),
      ),
    );

    if (!context.mounted) {
      return;
    }
    if (clearStack) {
      await Navigator.of(context).pushAndRemoveUntil(route, (route) => false);
      return;
    }
    await Navigator.of(context).push(route);
  }
}
