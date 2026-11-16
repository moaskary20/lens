import 'package:flutter/material.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/features/shell/app_shell.dart';

class ProfileScaffold extends StatelessWidget {
  const ProfileScaffold({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.embedded = false,
    this.navIndex,
    this.showBrand = false,
  });

  final String title;
  final Widget child;
  final Widget? action;
  /// When true, used as an AppShell tab — no nested Scaffold / bottom bar / back button.
  final bool embedded;
  final int? navIndex;
  /// Shows the Lens logo in the top bar (like Home / Profile).
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(embedded || showBrand ? 20 : 4, 4, 8, showBrand ? 4 : 8),
            child: Row(
              children: [
                if (!embedded)
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.chevron_left_rounded, color: LensColors.cream, size: 30),
                  ),
                Expanded(
                  child: showBrand
                      ? const Align(
                          alignment: Alignment.centerLeft,
                          child: BrandHeader(),
                        )
                      : Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
                ?action,
              ],
            ),
          ),
          if (showBrand)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          Expanded(child: child),
        ],
      ),
    );

    // Embedded tabs already sit inside AppShell's Scaffold — nesting another one
    // can push content into the status-bar area above the app chrome.
    if (embedded) {
      return ColoredBox(color: LensColors.charcoal, child: body);
    }

    return Scaffold(
      backgroundColor: LensColors.charcoal,
      bottomNavigationBar: AppShell.navBar(context, index: navIndex ?? AppShell.profileIndex),
      body: body,
    );
  }
}
