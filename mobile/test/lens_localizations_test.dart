import 'package:flutter_test/flutter_test.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/theme/lens_theme.dart';

void main() {
  test('translates role labels as requested', () {
    expect(LensLocalizations.text('Vendor', locale: 'ar'), 'مقدم خدمة');
    expect(LensLocalizations.text('User', locale: 'ar'), 'مستخدم');
    expect(LensLocalizations.text('vendor', locale: 'ar'), 'مقدم خدمة');
    expect(
      LensLocalizations.text(
        'This mobile number is already registered.',
        locale: 'ar',
      ),
      'رقم الهاتف هذا مسجل بالفعل.',
    );
  });

  test('translates field labels and retains required marker', () {
    expect(
      LensLocalizations.text('Full name *', locale: 'ar'),
      'الاسم بالكامل *',
    );
    expect(
      LensLocalizations.text('Select package *', locale: 'ar'),
      'اختر الباقة *',
    );
  });

  test('translates homepage content', () {
    expect(LensLocalizations.text('Categories', locale: 'ar'), 'التصنيفات');
    expect(
      LensLocalizations.text('What will you create today?', locale: 'ar'),
      'ماذا ستنشئ اليوم؟',
    );
    expect(
      LensLocalizations.text(
        'Find the Perfect Photographer or Videographer',
        locale: 'ar',
      ),
      'اعثر على المصور أو مصور الفيديو المناسب',
    );
  });

  test('translates dynamic booking text without losing values', () {
    expect(
      LensLocalizations.text('5 hours notice · refund 80%', locale: 'ar'),
      'الإشعار قبل الموعد بـ 5 ساعة · استرداد 80٪',
    );
    expect(
      LensLocalizations.text('Client refund: EGP 100.00', locale: 'ar'),
      'المبلغ المسترد للمستخدم: EGP 100.00',
    );
  });

  test('translates dynamic creation steps and issue status labels', () {
    expect(
      LensLocalizations.text('STEP 2 OF 5', locale: 'ar'),
      'الخطوة 2 من 5',
    );
    expect(LensLocalizations.text('Open ticket status', locale: 'ar'), 'مفتوح');
  });

  test('translates search, notifications, and messages screens', () {
    expect(
      LensLocalizations.text('Explore near you', locale: 'ar'),
      'استكشف بالقرب منك',
    );
    expect(
      LensLocalizations.text(
        'Discover amazing creatives in Cairo.',
        locale: 'ar',
      ),
      'اكتشف مبدعين رائعين في Cairo.',
    );
    expect(
      LensLocalizations.text('From EGP 1,200', locale: 'ar'),
      'يبدأ من 1,200 جنيه',
    );
    expect(
      LensLocalizations.text('Request accepted', locale: 'ar'),
      'تم قبول الطلب',
    );
    expect(
      LensLocalizations.text(
        'Fahad Studio Light accepted LN-1001.',
        locale: 'ar',
      ),
      'وافق Fahad Studio Light على الطلب LN-1001.',
    );
    expect(
      LensLocalizations.text(
        'Tap a project to open its in-app chat.',
        locale: 'ar',
      ),
      'اضغط على المشروع لفتح المحادثة داخل التطبيق.',
    );
    expect(
      LensLocalizations.text('Type a message...', locale: 'ar'),
      'اكتب رسالة...',
    );
  });

  test('uses Tajawal only for Arabic locale', () {
    expect(
      LensTheme.dark(locale: 'ar').textTheme.bodyMedium?.fontFamily,
      'Tajawal',
    );
    expect(
      LensTheme.dark(locale: 'en').textTheme.bodyMedium?.fontFamily,
      'Roboto',
    );
  });

  test('keeps entered content and English labels unchanged', () {
    expect(
      LensLocalizations.text('Sample project', locale: 'ar'),
      'Sample project',
    );
    expect(LensLocalizations.text('Full name *', locale: 'en'), 'Full name *');
  });
}
