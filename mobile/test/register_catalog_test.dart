import 'package:flutter_test/flutter_test.dart';
import 'package:lens/features/auth/register_catalog.dart';

void main() {
  test('voice and AI motion skip Type profile during registration', () {
    expect(RegisterCatalog.skipsTypeProfileStep('voice'), isTrue);
    expect(RegisterCatalog.skipsTypeProfileStep('ai_motion'), isTrue);
    expect(RegisterCatalog.skipsTypeProfileStep('photographer'), isFalse);
    expect(RegisterCatalog.skipsTypeProfileStep('bloggers'), isTrue);
  });
}
