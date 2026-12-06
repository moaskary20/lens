import 'package:flutter/material.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/features/shell/app_shell.dart';

class ProfileScaffold extends StatelessWidget {
  const ProfileScaffold({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.showBrand = false,
    this.embedded = false,
    this.navIndex,
  });

  final String title;
  final Widget child;
  final Widget? action;
  final bool showBrand;
  final bool embedded;
  final int? navIndex;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      bottomNavigationBar: embedded
          ? null
          : AppShell.navBar(context, index: navIndex ?? AppShell.profileIndex),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  if (embedded)
                    const SizedBox(width: 48)
                  else
                    IconButton(
                      tooltip: LensLocalizations.text('Back'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: LensColors.cream,
                        size: 30,
                      ),
                    ),
                  Expanded(
                    child: showBrand
                        ? Row(
                            textDirection: TextDirection.ltr,
                            children: [
                              const BrandHeader(height: 28),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  LensLocalizations.text(title),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Text(
                            LensLocalizations.text(title),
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
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
