import 'package:flutter_test/flutter_test.dart';
import 'package:lens/features/auth/register_catalog.dart';

void main() {
  test('voice and AI motion skip Type profile during registration', () {
    expect(RegisterCatalog.skipsTypeProfileStep('voice'), isTrue);
    expect(RegisterCatalog.skipsTypeProfileStep('ai_motion'), isTrue);
    expect(RegisterCatalog.skipsTypeProfileStep('photographer'), isFalse);
    expect(RegisterCatalog.skipsTypeProfileStep('bloggers'), isTrue);
  });

  test('mobile reels profile does not include a standalone TikTok link', () {
    final fields = const RegisterCatalog().specFor('reels').fields;

    expect(fields.map((field) => field.key), isNot(contains('extras.tiktok_url')));
    expect(fields.map((field) => field.key), contains('extras.instagram_url'));
  });

  test('mobile reels profile ignores a TikTok sample link from the API', () {
    final catalog = RegisterCatalog.fromBootstrap({
      'vendor_register': [
        {
          'slug': 'reels',
          'fields': [
            {
              'key': 'extras.tiktok_url',
              'type': 'url',
              'label': 'TikTok sample link',
            },
            {
              'key': 'extras.instagram_url',
              'type': 'url',
              'label': 'Instagram / Reels sample link',
            },
          ],
        },
      ],
    });

    final fields = catalog.specFor('reels').fields;

    expect(fields.map((field) => field.key), isNot(contains('extras.tiktok_url')));
    expect(fields.map((field) => field.label), isNot(contains('TikTok sample link')));
    expect(fields.map((field) => field.key), contains('extras.instagram_url'));
  });
}
