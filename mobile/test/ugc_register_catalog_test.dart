import 'package:flutter_test/flutter_test.dart';
import 'package:lens/features/auth/register_catalog.dart';

void main() {
  test('ugc type profile does not repeat identity experience and about', () {
    final spec = RegisterCatalog.fromBootstrap(const {}).specFor('ugc');
    final keys = spec.fields.map((field) => field.key).toList();
    final labels = spec.fields.map((field) => field.label).toList();

    expect(keys, contains('filter.ugc_niche'));
    expect(keys, isNot(contains('extras.ugc_experience')));
    expect(keys, isNot(contains('extras.ugc_about')));
    expect(labels, isNot(contains('Experience')));
    expect(labels, isNot(contains('About')));
  });
}
