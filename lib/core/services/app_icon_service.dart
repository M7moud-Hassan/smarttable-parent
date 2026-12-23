import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:hijri/hijri_calendar.dart';
import 'package:logger/logger.dart' show Level;
import 'package:shared_preferences/shared_preferences.dart';

import '../conts/api.dart';
import '../utils/app_utils.dart';

/// أيقونة التطبيق تتبدّل في المناسبات -- بموافقة المستخدم وحده.
///
/// الميزة **مطفأة افتراضيًا**، وهذا قرار لا تحسينٌ تجميلي: على iOS يعرض
/// النظام تنبيهًا إجباريًا «لقد غيّرت أيقونة smartble P» عند كل تبديل، ولا
/// سبيل رسميًا إلى كتمه. فوليُّ أمرٍ يفتح التطبيق صباحًا ليرى غياب ابنه
/// فيُسأل عن تغييرٍ لم يطلبه يقرؤها عُطلًا لا هديّة. ومن فعّلها بنفسه
/// يتوقّع التنبيه فلا يفاجئه. وعلى أندرويد للتبديل ثمنٌ آخر: اختصار التطبيق
/// قد يُنزع من الشاشة الرئيسية عند بعض اللانشرات -- وهو ثمنٌ لا يصحّ أن
/// يدفعه من لم يختر.
///
/// التبديل يقع عند فتح التطبيق فقط، لأن التطبيق لا ينفّذ شيئًا وهو مغلق:
/// على iOS لا ينجح `setAlternateIconName` إلا والتطبيق في المقدّمة.
///
/// ومواعيدُ المناسبات تأتي من الخادم (`common/app-icon/`) لا من هذا الملف:
/// بدايةُ رمضان تُعلَن ولا تُحسب، وبدايةُ العام الدراسي قرارُ وزارة يتغيّر كل
/// سنة -- وكلاهما لا يصحّ أن يستلزم نشرةً جديدة على المتجر. والجدول المحليّ
/// في [occasionFor] باقٍ احتياطًا لأول فتحٍ بلا شبكة.
///
/// وهو نسخةٌ مطابقة لما في تطبيق المدير (adary)، عدا اسم القناة ومفتاح
/// التطبيق عند الخادم: الجدول واحدٌ في اللوحة، والصفّان `app=parent`
/// و`app=manager` منه مستقلّان، فتُلبَس أيقونةٌ للآباء وأخرى للمديرين.
class AppIconService with WidgetsBindingObserver {
  AppIconService._({Dio? dio}) : _dio = dio ?? Dio();

  static final AppIconService instance = AppIconService._();

  final Dio _dio;

  /// اسم هذا التطبيق عند الخادم — نفسه الذي يرسله فحص الإصدار.
  static const String appKey = 'parent';

  static const MethodChannel _channel =
      MethodChannel('smartble_parent/app_icon');

  /// المفتاح في SharedPreferences. تغييره يُطفئ الميزة عند من فعّلها.
  static const String _prefKey = 'occasion_icon_enabled';

  /// الأيقونة الأصلية. القيمة نفسها متّفق عليها في Kotlin و Swift.
  static const String defaultKey = 'default';

  /// مفاتيحُ التنبيه -- لا المناسبات.
  ///
  /// تأتي بأمرٍ من الخادم لا بتاريخٍ في التقويم، فلا تظهر في [occasionFor]
  /// ولا يُرجعها `common/app-icon/`. ومعرفتُها هنا لأجل [clearNudgeIfShowing]
  /// وحدها: بها يُعرَف أنّ ما على الشاشة تنبيهٌ قُضيت حاجته.
  /// وهي مطابقةٌ لما في `AppIconSwitcher.ALIASES` و`AppIconNudgePolicy`.
  static const Set<String> nudgeKeys = {'behavior_alert', 'inactivity'};

  bool? _supportedCache;
  AppLifecycleState? _lifecycle;
  bool _attached = false;

  // ─── المناسبات ───────────────────────────────────────────────────────────

  /// بداية العام الدراسي بالميلادي (شهر، يوم) -- أوّله وآخره.
  ///
  /// تقريبيّة بطبعها: موعد بداية العام يتغيّر كل سنة بقرار الوزارة، فالمدى
  /// واسعٌ عمدًا. لتضبيطه سنةً بعد سنة يُعدَّل هذان السطران وحدهما.
  static const _schoolStart = (month: 8, from: 15, to: 31);

  /// اليوم الوطني السعودي: ٢٣ سبتمبر، ويومٌ قبله ويومٌ بعده.
  static const _nationalDay = (month: 9, from: 22, to: 24);

  /// المناسبة التي يقع فيها هذا التاريخ، أو null فالأيقونة الأصلية.
  ///
  /// **احتياطٌ لا مرجع.** المرجع جدولُ اللوحة، وهذا ما يُلبَس حين لا يُجيب
  /// الخادم -- فيَفتح وليُّ الأمر التطبيق في رمضان بلا تغطية فيجد أيقونته.
  /// ولهذا بقيت المُدد واسعةً متسامحة: تقريبٌ قريبٌ خيرٌ من لا شيء.
  ///
  /// الترتيب هو الأولوية: أول مطابقة تفوز. والعيد قبل رمضان عمدًا، لأن
  /// التاريخ الهجري المحسوب هنا قد يسبق المُعلَن أو يتأخّر عنه يومًا، فيقع
  /// أول شوّال أحيانًا داخل ذيل رمضان المحسوب.
  static String? occasionFor(DateTime date) {
    final hijri = HijriCalendar.fromDate(date);

    // عيد الفطر: ١-٤ شوّال. وعيد الأضحى: ٩-١٣ ذو الحجة (يوم عرفة وأيام
    // التشريق معه).
    if (hijri.hMonth == 10 && hijri.hDay <= 4) return 'eid';
    if (hijri.hMonth == 12 && hijri.hDay >= 9 && hijri.hDay <= 13) return 'eid';

    if (hijri.hMonth == 9) return 'ramadan';

    // رأس السنة الهجرية: ١-٣ محرّم.
    if (hijri.hMonth == 1 && hijri.hDay <= 3) return 'hijri_new_year';

    if (date.month == _schoolStart.month &&
        date.day >= _schoolStart.from &&
        date.day <= _schoolStart.to) {
      return 'school_start';
    }

    if (date.month == _nationalDay.month &&
        date.day >= _nationalDay.from &&
        date.day <= _nationalDay.to) {
      return 'national_day';
    }

    return null;
  }

  // ─── ما تنادِيه الشاشات ──────────────────────────────────────────────────

  /// هل تدعم المنصّة التبديل أصلًا؟ على iOS تردّ `supportsAlternateIcons`،
  /// وهي false على الأجهزة القديمة وداخل بعض بيئات الاختبار.
  Future<bool> isSupported() async {
    if (_supportedCache != null) return _supportedCache!;
    try {
      _supportedCache =
          await _channel.invokeMethod<bool>('isSupported') ?? false;
    } on Object catch (error) {
      // MissingPluginException على الويب أو في اختبارٍ بلا منصّة.
      AppUtils.log('أيقونة المناسبات غير مدعومة: $error',
          levelLog: Level.warning);
      _supportedCache = false;
    }
    return _supportedCache!;
  }

  /// حال الميزة قبل أن يختار المستخدم شيئًا: مفعّلةٌ على أندرويد، مطفأةٌ
  /// على iOS.
  ///
  /// الفرق ليس مزاجًا: على iOS يعرض النظام تنبيهًا إجباريًا عند كل تبديل،
  /// فتفعيلُها بلا طلبٍ يُقحم على وليّ الأمر تنبيهًا لم يسأل عنه. وعلى
  /// أندرويد يقع التبديل صامتًا، فأسوأ ما قد يحدث نزعُ الاختصار من الشاشة
  /// الرئيسية عند بعض اللانشرات -- وهو احتمالٌ يحتمله أن تعمل الميزة أصلًا.
  ///
  /// ومطفأةً افتراضيًا على الطرفين كانت الميزة لا تعمل عند أحد: تُضبط
  /// المناسبة في لوحة الإدارة العامة فلا يراها أحد، إذ لا أحد يعلم بمفتاحٍ
  /// في الإعدادات ليشغّله. وهذا ما وقع فعلًا في تطبيق المدير: بقيت الأيقونة
  /// لا تتبدّل عند أحد حتى قُلب الافتراض.
  ///
  /// وتنبيهُ الانقطاع يزيد الأمر حسمًا: لا شاشةَ فيه ولا رسالة، فإن كانت
  /// الميزة مطفأةً ردّ [IconNudgeReceiver] الأمرَ صامتًا ولم يبقَ من الحملة
  /// كلّها أثر.
  @visibleForTesting
  static bool get defaultEnabled =>
      defaultTargetPlatform == TargetPlatform.android;

  /// هل الميزة مفعّلة؟ غيابُ المفتاح ليس «مطفأة» بل [defaultEnabled]؛ ومن
  /// أطفأها بنفسه كُتبت له `false` صريحةً فتُحترَم.
  Future<bool> isEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_prefKey) ?? defaultEnabled;
    } on Object catch (error) {
      AppUtils.log('تعذّرت قراءة إعداد الأيقونة: $error',
          levelLog: Level.warning);
      return false;
    }
  }

  /// يحفظ اختيار المستخدم ثم يطبّقه فورًا.
  ///
  /// يُرجع الأيقونة التي استقرّ عليها (أو null إن تعذّر التبديل) كي تعرض
  /// الشاشة ما حدث فعلًا لا ما طُلب.
  Future<String?> setEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } on Object catch (error) {
      AppUtils.log('تعذّر حفظ إعداد الأيقونة: $error', levelLog: Level.error);
      return null;
    }
    return _sync();
  }

  /// يوفّق الأيقونة عند الإقلاع، ويراقب العودةَ إلى المقدّمة بعده.
  ///
  /// يُنادى مرّة واحدة بعد أول إطار. وموضعه ذاك لازمٌ لا تنظيميّ: على iOS لا
  /// ينجح `setAlternateIconName` إلا والتطبيق في المقدّمة.
  ///
  /// المراقبة لأجل التنبيهات وحدها (أندرويد): أمرُ التبديل يصل من الخادم بثًّا
  /// صامتًا، ومستقبِلُه الأصليّ يتجاهله والتطبيق في المقدّمة -- لكنه يُطيعه
  /// والتطبيق في الخلفية حيًّا، وهي الحال الغالبة لمن ترك التطبيق مفتوحًا
  /// وخرج. فلو لم يُراقَب شيء لعاد وليُّ الأمر إلى التطبيق، وقرأ الملاحظة،
  /// وخرج -- وأيقونةُ التنبيه باقية على شاشته حتى إقلاعٍ باردٍ قد لا يأتي
  /// اليوم ولا غدًا.
  void attach() {
    if (_attached) return;
    _attached = true;
    _lifecycle = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_sync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final returning = _lifecycle != AppLifecycleState.resumed &&
        state == AppLifecycleState.resumed;
    _lifecycle = state;
    if (returning) unawaited(clearNudgeIfShowing());
  }

  /// يخلع أيقونةَ التنبيه إن كانت مُلبَسةً الآن، ولا يفعل شيئًا سواها.
  ///
  /// الفحص يبدأ بقراءة الأيقونة الحالية لا بسؤال الخادم، وهذا هو بيت
  /// القصيد: العودةُ إلى المقدّمة تقع عشرات المرّات في اليوم، ولا يصحّ أن
  /// يُنفَق على كلٍّ منها نداءٌ شبكيّ. فإن لم تكن الأيقونةُ تنبيهًا -- وهي
  /// الحال في كل مرّةٍ تقريبًا -- انتهى الأمر عند نداءِ قناةٍ واحد.
  ///
  /// ولا يُكتفى بالعودة إلى الأصلية: قد يكون اليومُ رمضان، فالتوفيق الكامل
  /// هو الصواب، وهو وحده ما يستدعي الخادم.
  @visibleForTesting
  Future<void> clearNudgeIfShowing() async {
    if (!await isSupported()) return;
    try {
      final current = await _channel.invokeMethod<String>('getIcon');
      if (current == null || !nudgeKeys.contains(current)) return;
    } on Object catch (error) {
      AppUtils.log('تعذّرت قراءة أيقونة التطبيق: $error');
      return;
    }
    await _sync();
  }

  // ─── التنفيذ ─────────────────────────────────────────────────────────────

  /// مناسبة اليوم كما يراها الخادم.
  ///
  /// ثلاثُ نتائج لا اثنتان، والفرق بينها هو كل الفائدة:
  ///   `(true, 'ramadan')`  أجاب الخادم بمناسبة.
  ///   `(true, null)`       أجاب الخادم: لا مناسبة اليوم — وهذا جوابٌ يُطاع.
  ///   `(false, null)`      لم يُجب — فيُرجَع إلى الجدول المحليّ.
  ///
  /// التمييز ضروري: لو عُومل انقطاعُ الشبكة معاملةَ «لا مناسبة» لخلع التطبيق
  /// أيقونةَ رمضان عند أول فتحٍ بلا تغطية، ثم لبسها عند الفتح التالي — تنبيهُ
  /// نظامٍ على iOS في كل مرة.
  Future<(bool, String?)> _serverOccasion() async {
    try {
      final response = await _dio.get(
        Api.appIconToday,
        queryParameters: {'app': appKey},
        options: Options(
          // الأيقونة تُضبَط أثناء الإقلاع، فالانتظار الطويل يؤخّره بلا طائل.
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
          // 4xx لا يُرمى: يُقرأ ويُعامَل معاملةَ «لم يُجب».
          validateStatus: (_) => true,
        ),
      );
      return readResponse(response.statusCode, response.data);
    } on Object catch (error) {
      AppUtils.log('تعذّر سؤال الخادم عن أيقونة اليوم: $error');
      return (false, null);
    }
  }

  /// قراءة جواب الخادم -- منفصلةٌ عن النداء لتُختبَر بلا شبكة.
  ///
  /// كل ما ليس جوابًا صريحًا يُقرأ «لم يُجب» لا «لا مناسبة»: جسمٌ ليس خريطة،
  /// أو `success` غير صحيحة، أو مفتاحٌ من نوعٍ غريب -- كلها أعطالٌ يُرجَع
  /// عندها إلى الجدول المحليّ، لا أوامرُ خلعٍ للأيقونة.
  @visibleForTesting
  static (bool, String?) readResponse(int? statusCode, Object? data) {
    if (statusCode != 200 || data is! Map) return (false, null);
    if (data['success'] != true) return (false, null);

    final key = data['icon_key'];
    // `null` صريحةٌ من الخادم جوابٌ يُطاع: لا مناسبة اليوم، فالأصلية.
    if (key == null) return (true, null);
    if (key is! String || key.isEmpty) return (false, null);
    return (true, key);
  }

  /// ما ينبغي أن تكون عليه الأيقونة اليوم: جواب الخادم، وإلا الجدول المحليّ.
  ///
  /// تُنادَى من شاشة الإعدادات أيضًا لتعرض اسم المناسبة، فلا يختلف المعروض
  /// عمّا يُلبَس فعلًا.
  Future<String?> resolveToday() async {
    final (answered, key) = await _serverOccasion();
    if (answered) return key;
    return occasionFor(DateTime.now());
  }

  /// يوفّق بين الأيقونة الحالية وما ينبغي أن يكون اليوم.
  Future<String?> _sync() async {
    if (!await isSupported()) return null;

    // الخادم لا يُسأل إلا بعد التأكّد من أن المستخدم فعّل الميزة: من أطفأها
    // لا ينبغي أن يُنفَق من شبكته على سؤالٍ لا أثر لجوابه.
    final wanted =
        await isEnabled() ? (await resolveToday() ?? defaultKey) : defaultKey;

    try {
      final current =
          await _channel.invokeMethod<String>('getIcon') ?? defaultKey;
      // المقارنة قبل الاستدعاء هي ما يجعل الميزة محتملة: بدونها يُستدعى
      // التبديل عند كل فتح، فيرى مستخدم iOS تنبيه النظام ثلاثين مرة في
      // رمضان، ويفقد مستخدم أندرويد اختصاره من الشاشة الرئيسية كل صباح.
      if (current == wanted) return current;

      await _channel.invokeMethod<bool>('setIcon', {'key': wanted});
      AppUtils.log('أيقونة التطبيق: $current ← $wanted');
      return wanted;
    } on Object catch (error) {
      // فشل التبديل تجميليٌّ محض ولا يصحّ أن يمنع فتح التطبيق.
      AppUtils.log('تعذّر تبديل أيقونة التطبيق: $error', levelLog: Level.error);
      return null;
    }
  }
}
