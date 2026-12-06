import 'package:flutter/material.dart';
import 'package:lens/core/support_shortcut.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/profile/report_issue_page.dart';

/// Headset icon in app headers — opens the Support (Report an Issue) screen.
class SupportHeaderButton extends StatelessWidget {
  const SupportHeaderButton({
    super.key,
    this.size = 26,
    this.reserveSpace = false,
  });

  final double size;

  /// Keep a 48px slot when the shortcut is hidden (centered headers stay balanced).
  final bool reserveSpace;

  @override
  Widget build(BuildContext context) {
    if (!SupportShortcut.enabled) {
      return reserveSpace ? const SizedBox(width: 48) : const SizedBox.shrink();
    }
    return IconButton(
      tooltip: LensLocalizations.text('Support'),
      onPressed: () => openReportIssue(context),
      visualDensity: VisualDensity.compact,
      icon: Icon(
        Icons.headset_mic_outlined,
        color: LensColors.cream,
        size: size,
      ),
    );
  }
}
