import 'package:flutter/material.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:url_launcher/url_launcher.dart';

class ContactLaunch {
  const ContactLaunch._();

  static String digits(String? raw) {
    final value = (raw ?? '').replaceAll(RegExp(r'\D'), '');
    if (value.isEmpty || value.toLowerCase() == 'null') {
      return '';
    }
    return value;
  }

  static bool hasNumber(String? raw) => digits(raw).isNotEmpty;

  /// Egyptian mobiles are stored as 01XXXXXXXXX. WhatsApp needs country code 20.
  static String internationalEgypt(String? raw) {
    var number = digits(raw);
    if (number.isEmpty) {
      return '';
    }
    if (number.startsWith('00')) {
      number = number.substring(2);
    }
    if (number.startsWith('0') && number.length == 11) {
      number = '20${number.substring(1)}';
    } else if (!number.startsWith('20') && number.length == 10) {
      number = '20$number';
    }
    return number;
  }

  static String display(String? raw) {
    final number = digits(raw);
    if (number.length == 11 && number.startsWith('01')) {
      return '${number.substring(0, 3)} ${number.substring(3, 7)} ${number.substring(7)}';
    }
    return number;
  }

  static Future<bool> open(Uri uri) async {
    try {
      if (await canLaunchUrl(uri)) {
        return launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Uri tel(String raw) {
    final number = digits(raw);
    return Uri.parse('tel:$number');
  }

  static Uri whatsapp(String raw) {
    final number = internationalEgypt(raw);
    return Uri.parse('https://wa.me/$number');
  }

  /// Shows the phone number and asks for confirmation before opening the dialer.
  /// Returns `true` if opened, `false` if the dialer failed, `null` if cancelled / no number.
  static Future<bool?> confirmAndCall(
    BuildContext context,
    String? raw, {
    String title = 'Confirm call',
  }) async {
    final number = digits(raw);
    if (number.isEmpty) {
      return null;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1816),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Do you want to call this number?',
                style: TextStyle(color: Color(0xFFB0ABA3), fontSize: 14, height: 1.35),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF121214),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2A2A2E)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.call_outlined, color: LensColors.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        display(number),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF8E8B84), fontWeight: FontWeight.w700)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: LensColors.primary,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: const Text('Call', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return null;
    }
    return open(tel(number));
  }
}
