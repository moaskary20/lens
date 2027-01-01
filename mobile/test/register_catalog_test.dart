import 'package:flutter_test/flutter_test.dart';
import 'package:lens/features/auth/register_catalog.dart';

void main() {
  test('voice and AI motion skip Type profile during registration', () {
    expect(RegisterCatalog.skipsTypeProfileStep('voice'), isTrue);
    expect(RegisterCatalog.skipsTypeProfileStep('ai_motion'), isTrue);
    expect(RegisterCatalog.skipsTypeProfileStep('photographer'), isFalse);
    expect(RegisterCatalog.skipsTypeProfileStep('bloggers'), isTrue);
  });

  test('voice over supports choosing between Per minute and Per video', () {
    final spec = const RegisterCatalog().specFor('voice');

    expect(spec.pricingModelName, 'Per minute');
    expect(spec.pricing, hasLength(1));
    expect(spec.pricing.first.key, 'per_minute_price');
    expect(spec.pricing.first.label, 'Price per minute');
    expect(spec.resolvedModels.map((model) => model.name).toList(), [
      'Per minute',
      'Per video',
    ]);
    expect(spec.resolvedModels[0].fields.single.key, 'per_minute_price');
    expect(spec.resolvedModels[0].fields.single.label, 'Price per minute');
    expect(spec.resolvedModels[1].fields.single.key, 'per_video_price');
    expect(spec.resolvedModels[1].fields.single.label, 'Price per video');
  });

  test('mobile reels profile does not include a standalone TikTok link', () {
    final fields = const RegisterCatalog().specFor('reels').fields;

    expect(
      fields.map((field) => field.key),
      isNot(contains('extras.tiktok_url')),
    );
    expect(fields.map((field) => field.key), contains('extras.instagram_url'));
    expect(fields.map((field) => field.key), contains('specialties'));
    expect(fields.last.key, 'extras.primary_extras');
    expect(fields.last.label, 'Primary extras');
    expect(fields.last.options.map((option) => option.label), [
      'Cinematic Video',
      'Drone Photography',
      'Wedding Services',
      'RAW unedited photos',
      'High-end retouching',
      'Fast delivery 24-48h',
    ]);
  });

  test('videographer profile includes primary specialties and extras', () {
    final fields = const RegisterCatalog().specFor('videographer').fields;
    final specialties = fields.singleWhere(
      (field) => field.key == 'specialties',
    );
    final primaryExtras = fields.last;

    expect(specialties.label, 'Primary specialties');
    expect(specialties.type, 'multi');
    expect(specialties.options, isNotEmpty);
    expect(primaryExtras.key, 'extras.primary_extras');
    expect(primaryExtras.label, 'Primary extras');
    expect(primaryExtras.type, 'multi');
    expect(primaryExtras.options.map((option) => option.label), [
      'Cinematic Video',
      'Drone Photography',
      'Wedding Services',
      'RAW unedited photos',
      'High-end retouching',
      'Fast delivery 24-48h',
    ]);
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
            {
              'key': 'specialties',
              'type': 'multi',
              'label': 'Primary specialties',
              'options': [
                {'id': 'wedding', 'label': 'Wedding'},
              ],
            },
            {
              'key': 'extras.primary_extras',
              'type': 'multi',
              'label': 'Primary extras',
              'options': [
                {'id': 'cinematic_video', 'label': 'Cinematic Video'},
                {'id': 'drone_photography', 'label': 'Drone Photography'},
                {'id': 'wedding_services', 'label': 'Wedding Services'},
                {'id': 'raw-included', 'label': 'RAW unedited photos'},
                {'id': 'retouching', 'label': 'High-end retouching'},
                {'id': 'fast-delivery', 'label': 'Fast delivery 24-48h'},
              ],
            },
          ],
        },
      ],
    });

    final fields = catalog.specFor('reels').fields;

    expect(
      fields.map((field) => field.key),
      isNot(contains('extras.tiktok_url')),
    );
    expect(
      fields.map((field) => field.label),
      isNot(contains('TikTok sample link')),
    );
    expect(fields.map((field) => field.key), contains('extras.instagram_url'));
    expect(fields.map((field) => field.key), contains('specialties'));
    expect(fields.last.key, 'extras.primary_extras');
  });
}
