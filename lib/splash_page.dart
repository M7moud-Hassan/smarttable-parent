import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'core/conts/app_colors.dart';
import 'core/conts/app_constants.dart';
import 'core/conts/app_text_styles.dart';
import 'core/conts/images.dart';
import 'core/share/widgets/app_motion.dart';
import 'core/services/app_update_service.dart';
import 'core/share/widgets/update_required_dialog.dart';
import 'core/utils/app_utils.dart';
import 'features/parent/presentation/pages/login_page.dart';
import 'features/parent/presentation/pages/main_shell.dart';
import 'features/parent/presentation/pages/onboarding_page.dart';

/// A1 شاشة البداية — تنتقل تلقائياً بعد ثانيتين.
///
/// الوجهة تختلف بحسب حال المستخدم: من لم يرَ الشاشات التعريفية يراها، ومن دخل
/// من قبل يذهب إلى الرئيسية مباشرة، وما عداهما إلى شاشة الدخول.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    // النبض يُبدَّل لاحقاً داخل `didChangeDependencies` كي يحترم
    // `disableAnimations`، فلا يُشغَّل أبداً تحت تقليل الحركة.
    _timer = Timer(AppConstants.splashDelay, _start);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduce(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  /// الفحص قبل الدخول: نسخةٌ قديمة لا تتفاهم مع الخادم، فلا معنى لتركها
  /// تفتح شاشاتٍ تفشل واحدةً بعد أخرى.
  Future<void> _start() async {
    final info = await AppUtils.sl<AppUpdateService>().check();
    if (!mounted) return;

    if (info.updateRequired) {
      // إجباريّ: تبقى النافذة على شاشة البدء ولا يُكمل الإقلاع.
      await UpdateRequiredDialog.show(context, info);
      return;
    }

    if (info.updateAvailable) {
      await UpdateRequiredDialog.show(context, info);
      if (!mounted) return;
    }

    _go();
  }

  void _go() {
    if (!mounted) return;
    if (!AppUtils.instance.getOnboardingSeen()) {
      AppUtils.goAndReplace(const OnboardingPage());
    } else if (AppUtils.instance.getLogin() != null) {
      AppUtils.goAndReplace(const MainShell());
    } else {
      AppUtils.goAndReplace(const LoginPage());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppEntrance(
              scale: .88,
              slide: const Offset(0, 10),
              duration: AppMotion.slow,
              child: Container(
                width: 132.w,
                height: 132.w,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(34.r),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0x29000000),
                      blurRadius: 30,
                      offset: Offset(0, 12.h),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                // أيقونة التطبيق نفسها لا رمزٌ من خطّ الأيقونات: ما يظهر على شاشة
                // البدء هو ما ضغط عليه المستخدم قبل لحظةٍ في قائمة تطبيقاته،
                // فلا ينقطع الخيط بين الأمرين. وخلفية الملفّ بيضاء كخلفية الإطار،
                // فالقصّ بالاستدارة نفسها يُخفي حدّها فيبدوان شيئًا واحدًا.
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34.r),
                  child: Image.asset(
                    AppImages.launcherIcon,
                    width: 132.w,
                    height: 132.w,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            SizedBox(height: 22.h),
            AppEntrance(
              delay: const Duration(milliseconds: 120),
              child: Text(AppConstants.wordmark, style: AppTextStyles.wordmark),
            ),
            SizedBox(height: 10.h),
            AppEntrance(
              delay: const Duration(milliseconds: 200),
              child: Text(
                AppConstants.appNameShort,
                style: TextStyle(
                  fontSize: AppTextStyles.s20,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
            SizedBox(height: 10.h),
            AppEntrance(
              delay: const Duration(milliseconds: 280),
              child: Text(
                AppConstants.appRole,
                style: TextStyle(
                  fontSize: AppTextStyles.s14,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xE6FFFFFF),
                ),
              ),
            ),
            SizedBox(height: 36.h),
            AppEntrance(
              delay: const Duration(milliseconds: 360),
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (context, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    3,
                    (i) {
                      final t = (_pulse.value + i / 3) % 1.0;
                      // تحت تقليل الحركة النبض متوقف عند صفرٍ فتخبو
                      // النقطة الأولى — والتصميم يريد الثلاث كلها بيضاء.
                      final a = AppMotion.reduce(context)
                          ? 1.0
                          : 0.35 +
                              0.65 * (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
                      return Opacity(
                        opacity: a,
                        child: Container(
                          margin: EdgeInsets.symmetric(horizontal: 3.5.w),
                          width: 8.w,
                          height: 8.w,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
