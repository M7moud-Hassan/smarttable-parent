import 'package:smartble_parent/core/services/app_icon_service.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// كل أيام سنة ميلادية مع المناسبة التي تقع فيها.
Map<String, List<DateTime>> _scanYear(int year) {
  final found = <String, List<DateTime>>{};
  var day = DateTime(year, 1, 1);
  while (day.year == year) {
    final key = AppIconService.occasionFor(day);
    if (key != null) (found[key] ??= []).add(day);
    day = day.add(const Duration(days: 1));
  }
  return found;
}

void main() {
  group('occasionFor', () {
    test('المناسبات الميلادية تقع في مواضعها', () {
      expect(AppIconService.occasionFor(DateTime(2027, 8, 20)), 'school_start');
      expect(AppIconService.occasionFor(DateTime(2027, 8, 15)), 'school_start');
      expect(AppIconService.occasionFor(DateTime(2027, 8, 31)), 'school_start');
      expect(AppIconService.occasionFor(DateTime(2027, 8, 14)), isNot('school_start'));

      expect(AppIconService.occasionFor(DateTime(2027, 9, 23)), 'national_day');
      expect(AppIconService.occasionFor(DateTime(2027, 9, 22)), 'national_day');
      expect(AppIconService.occasionFor(DateTime(2027, 9, 24)), 'national_day');
    });

    test('أغلب أيام السنة بلا مناسبة -- فالأيقونة الأصلية هي الأصل', () {
      final occasionDays =
          _scanYear(2027).values.fold<int>(0, (sum, days) => sum + days.length);
      // رمضان ٣٠ + عيدان ٩ + رأس السنة ٣ + دراسي ١٧ + وطني ٣ = نحو ٦٢ يومًا،
      // وقد تتداخل فتقلّ. ما يهمّ أن تبقى الأيقونة الأصلية أغلب السنة.
      expect(occasionDays, lessThan(90));
      expect(occasionDays, greaterThan(40));
    });

    test('كل مناسبة تظهر مرة واحدة على الأقل في سنتين متتاليتين', () {
      final keys = <String>{};
      for (final year in [2027, 2028]) {
        keys.addAll(_scanYear(year).keys);
      }
      expect(
        keys,
        containsAll(<String>[
          'ramadan',
          'eid',
          'hijri_new_year',
          'school_start',
          'national_day',
        ]),
      );
    });

    test('رمضان متّصل ويغطّي الشهر الهجري كاملًا', () {
      final ramadan = _scanYear(2027)['ramadan']!;
      expect(ramadan.length, greaterThanOrEqualTo(28));
      for (var i = 1; i < ramadan.length; i++) {
        expect(
          ramadan[i].difference(ramadan[i - 1]).inDays,
          1,
          reason: 'انقطاع في رمضان عند ${ramadan[i]}',
        );
      }
      // كل يوم فيه شهره الهجري ٩ فعلًا -- لا مجرّد تسلسل أيام.
      for (final day in ramadan) {
        expect(HijriCalendar.fromDate(day).hMonth, 9);
      }
    });

    test('العيد يسبق رمضان في الأولوية عند التداخل', () {
      // أول شوّال: لو عُدَّ رمضانًا لظهرت أيقونة الصيام يوم العيد.
      final eidDays = _scanYear(2027)['eid']!;
      for (final day in eidDays) {
        final hijri = HijriCalendar.fromDate(day);
        expect(hijri.hMonth, anyOf(10, 12));
      }
    });
  });

  group('readResponse', () {
    // الحالات الثلاث: أجاب بمناسبة، أجاب بلا مناسبة، لم يُجب.
    test('مفتاحٌ صريح يُقرأ مناسبةً', () {
      expect(
        AppIconService.readResponse(200, {'success': true, 'icon_key': 'ramadan'}),
        (true, 'ramadan'),
      );
    });

    test('null صريحة من الخادم جوابٌ يُطاع: لا مناسبة', () {
      expect(
        AppIconService.readResponse(200, {'success': true, 'icon_key': null}),
        (true, null),
      );
    });

    test('العطل لا يُقرأ «لا مناسبة» بل «لم يُجب»', () {
      // لو قُرئ أيٌّ من هذه خلعًا للأيقونة لخلعها انقطاعُ شبكةٍ عابر، ثم
      // أعادها الفتحُ التالي -- تنبيهُ نظامٍ على iOS مع كل تذبذب.
      const broken = <(int?, Object?)>[
        (500, {'success': true, 'icon_key': 'ramadan'}),
        (200, {'success': false, 'icon_key': 'ramadan'}),
        (200, 'not a map'),
        (200, null),
        (null, {'success': true, 'icon_key': 'eid'}),
        (200, {'success': true, 'icon_key': ''}),
        (200, {'success': true, 'icon_key': 7}),
        (200, <String, Object?>{}),
      ];
      for (final (status, body) in broken) {
        expect(
          AppIconService.readResponse(status, body),
          (false, null),
          reason: 'status=$status body=$body',
        );
      }
    });
  });

  // ─────────────────────────────────────────────────────────────────────────

  /// خلعُ أيقونة التنبيه عند العودة إلى المقدّمة.
  ///
  /// التنبيه يصل بثًّا صامتًا من الخادم ويطبّقه كوتلن والتطبيق مغلقٌ أو في
  /// الخلفية حيّ. وهذه هي الحالة الثانية: التطبيق لم يُقلِع من جديد، فلا شيء
  /// يخلع الأيقونة سوى مراقبةِ `attach` للعودة.
  group('clearNudgeIfShowing', () {
    // القناة تُستعمل في هذه المجموعة وحدها، فالتهيئة هنا لا في رأس الملف.
    TestWidgetsFlutterBinding.ensureInitialized();

    const channel = MethodChannel('smartble_parent/app_icon');
    late List<MethodCall> calls;
    late String current;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      calls = [];
      current = AppIconService.defaultKey;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'isSupported' => true,
          'getIcon' => current,
          'setIcon' => true,
          _ => null,
        };
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    List<MethodCall> setIconCalls() =>
        calls.where((c) => c.method == 'setIcon').toList();

    for (final key in AppIconService.nudgeKeys) {
      test('يخلع $key فيعود إلى الأصلية', () async {
        current = key;
        await AppIconService.instance.clearNudgeIfShowing();
        // الميزة مطفأةٌ في هذا الاختبار (SharedPreferences فارغة)، فالمطلوب
        // اليوم هو الأصلية لا مناسبةٌ -- ولا يُسأل الخادم أصلًا.
        expect(setIconCalls(), hasLength(1));
        expect(setIconCalls().single.arguments,
            {'key': AppIconService.defaultKey});
      });
    }

    // ما ليس تنبيهًا لا يُمَسّ: العودة إلى المقدّمة تقع عشرات المرّات في
    // اليوم، فلو بدّلت الأيقونةَ في كل مرّة لرأى مستخدمُ أندرويد اختصارَه
    // يُنزع من شاشته طوال النهار.
    for (final key in const ['default', 'ramadan', 'eid', 'national_day']) {
      test('لا يمسّ $key', () async {
        current = key;
        await AppIconService.instance.clearNudgeIfShowing();
        expect(setIconCalls(), isEmpty);
      });
    }

    test('مفاتيح التنبيه ليست مناسبات في التقويم', () {
      // لو تقاطعت المجموعتان لخُلعت أيقونةُ المناسبة عند كل عودةٍ إلى
      // المقدّمة ثم لُبست من جديد -- تبديلان في كل مرّة.
      final year = _scanYear(2027).keys.toSet();
      expect(year.intersection(AppIconService.nudgeKeys), isEmpty);
    });
  });

  group('الحال الافتراضية', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('مفعّلة على أندرويد، مطفأة على iOS', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(AppIconService.defaultEnabled, isTrue);

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(AppIconService.defaultEnabled, isFalse);
    });

    test('بلا إعدادٍ محفوظ تُقرأ الميزة مفعّلة على أندرويد', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({});
      expect(await AppIconService.instance.isEnabled(), isTrue);
    });

    // أهمُّ اختبارٍ في المجموعة: قلبُ الافتراضي لا يصحّ أن يُعيد تشغيل الميزة
    // عند من أطفأها بنفسه.
    test('إطفاءُ المستخدم الصريح يعلو على الافتراضي', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({
        'flutter.occasion_icon_enabled': false,
      });
      expect(await AppIconService.instance.isEnabled(), isFalse);
    });
  });
}
