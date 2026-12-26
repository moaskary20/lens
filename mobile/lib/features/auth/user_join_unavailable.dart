import 'package:flutter/material.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/theme/lens_colors.dart';

Future<void> showUserJoinUnavailableDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF191A1F),
      title: Text(
        LensLocalizations.text('Not available right now'),
        style: const TextStyle(color: Colors.white),
      ),
      content: Text(
        LensLocalizations.text(
          'Joining as a user is not available at the moment.',
        ),
        style: const TextStyle(color: Color(0xFFD0CBC3), height: 1.4),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: FilledButton.styleFrom(backgroundColor: LensColors.primary),
          child: Text(LensLocalizations.text('OK')),
        ),
      ],
    ),
  );
}
