import 'package:flutter/material.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/theme/lens_colors.dart';

String uploadPercentLabel(double progress) {
  return LensLocalizations.text('Uploading {percent}%').replaceAll(
    '{percent}',
    '${(progress * 100).clamp(0, 100).floor()}',
  );
}

void Function(int sent, int total) throttleUploadProgress(
  void Function(double progress) onProgress,
) {
  var lastPercent = -1;
  return (sent, total) {
    if (total <= 0) {
      return;
    }
    final percent = ((sent / total) * 100).floor();
    if (percent == lastPercent) {
      return;
    }
    lastPercent = percent;
    onProgress((sent / total).clamp(0, 1));
  };
}

class UploadProgressMeter extends StatelessWidget {
  const UploadProgressMeter({
    super.key,
    required this.progress,
    this.padding = const EdgeInsets.only(bottom: 10),
  });

  final double progress;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress > 0 ? progress.clamp(0, 1) : null,
              minHeight: 8,
              color: LensColors.primary,
              backgroundColor: const Color(0xFF2A2A2E),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            uploadPercentLabel(progress),
            style: const TextStyle(
              color: Color(0xFFB0ABA3),
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
