import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/conts/app_colors.dart';
import '../../../../core/conts/app_constants.dart';
import '../../../../core/conts/app_text_styles.dart';
import '../../../../core/conts/icons.dart';
import '../../../../core/conts/text.dart';
import '../../../../core/share/widgets/app_card.dart';
import '../../../../core/share/widgets/parent_scaffold.dart';
import '../../../../core/enums/snack_bar_type_enum.dart';
import '../../../../core/services/app_icon_service.dart';
import '../../../../core/share/widgets/selectors.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../injections/injection_main.dart';
import '../../../../core/conts/ui_content.dart';
import '../../data/models/home_model.dart';
import '../bloc/settings/settings_bloc.dart';
import 'main_shell.dart';

/// هـ3 إعدادات التنبيهات — معاينة شكل التنبيه على الجهاز، ثم ستة مفاتيح.
class AlertsSettingsPage extends StatelessWidget {
  const AlertsSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => bloc<SettingsBloc>()..add(GetSettingsEvent()),
      child: BlocBuilder<SettingsBloc, SettingsState>(
        builder: (context, state) {
          return ParentScaffold(
            title: AppText.alertsTitle,
            onBack: AppUtils.back,
            showBottomNav: false,
            onTabSelected: MainShell.openTab,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(AppText.alertPreview),
                SizedBox(height: 14.h),
                _preview(),
                SizedBox(height: 22.h),
                SectionTitle(AppText.whatToReceive),
                SizedBox(height: 8.h),
                FieldHint(AppText.alertsKeptHint),
                SizedBox(height: 18.h),
                if (state is SettingsLoadedState)
                  for (final setting in state.settings) ...[
                    _switchRow(context, setting),
                    SizedBox(height: 12.h),
                  ]
                else
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 40.h),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                // أيقونة المناسبات ليست من مفاتيح الخادم الستة: إعدادٌ محليّ
                // على هذا الجهاز وحده، فلا يمرّ بـ`SettingsBloc` ولا يُحفظ في
                // حساب وليّ الأمر. وُضع هنا لأنه المفتاح الوحيد في التطبيق
                // الذي يغيّر ما يراه المستخدم خارج التطبيق نفسه.
                SizedBox(height: 10.h),
                const _OccasionIconTile(),
              ],
            ),
          );
        },
      ),
    );
  }

  /// معاينة الإشعار فوق لوح داكن يمثّل شاشة الجهاز — كما في التصميم.
  Widget _preview() => Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: AppColors.deviceSheet,
          borderRadius: BorderRadius.circular(14.r),
        ),
        child: Column(
          children: [
            for (var i = 0; i < UiContent.notificationPreviews.length; i++) ...[
              if (i > 0) SizedBox(height: 10.h),
              _previewCard(UiContent.notificationPreviews[i]),
            ],
          ],
        ),
      );

  Widget _previewCard(NotificationPreview preview) => Container(
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: const Color(0xF0FFFFFF),
          borderRadius: BorderRadius.circular(14.r),
          boxShadow: const [
            BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(9.r),
              ),
              alignment: Alignment.center,
              child: Icon(AppIcons.school, size: 22.sp, color: AppColors.primaryDark),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          AppConstants.appName,
                          style: TextStyle(
                            fontSize: AppTextStyles.s11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(preview.age,
                          style: TextStyle(
                            fontSize: AppTextStyles.s10,
                            color: AppColors.notificationTime,
                          )),
                    ],
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    preview.title,
                    style: TextStyle(
                      fontSize: AppTextStyles.s12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                      height: 1.45,
                    ),
                  ),
                  SizedBox(height: 5.h),
                  Text(
                    preview.body,
                    style: TextStyle(
                      fontSize: AppTextStyles.s11,
                      color: AppColors.notificationBody,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _switchRow(BuildContext context, NotificationSetting setting) => AppCard(
        radius: 8,
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(setting.title, style: AppTextStyles.cardTitle),
                  SizedBox(height: 7.h),
                  Text(setting.subtitle,
                      style: AppTextStyles.caption.copyWith(height: 1.5)),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            AppSwitch(
              value: setting.enabled,
              onChanged: (_) =>
                  context.read<SettingsBloc>().add(ToggleSettingEvent(key: setting.key)),
            ),
          ],
        ),
      );
}


/// مفتاح «أيقونة المناسبات».
///
/// يختفي الصفّ كله إن كانت المنصّة لا تدعم التبديل، فلا يُعرض للمستخدم
/// مفتاحٌ لا يفعل شيئًا.
class _OccasionIconTile extends StatefulWidget {
  const _OccasionIconTile();

  @override
  State<_OccasionIconTile> createState() => _OccasionIconTileState();
}

class _OccasionIconTileState extends State<_OccasionIconTile> {
  /// null ما دام الفحص جاريًا، فلا يَظهر المفتاح ثم يختفي.
  bool? _supported;
  bool _enabled = false;
  bool _busy = false;

  /// مناسبة اليوم. تُملأ مبدئيًا من الجدول المحليّ ثم يُصحّحها جواب الخادم
  /// حين يصل: الحساب المحليّ فوريّ، فلا تُعرض «لا مناسبة» لحظةً ثم تُستبدل
  /// بـ«رمضان» أمام عين المستخدم.
  String? _todayKey = AppIconService.occasionFor(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = AppIconService.instance;
    final supported = await service.isSupported();
    final enabled = supported && await service.isEnabled();
    if (!mounted) return;
    setState(() {
      _supported = supported;
      _enabled = enabled;
    });

    // الخادم لا يُسأل لمن أطفأ الميزة: جوابه لا أثر له، والصفّ يعرض
    // «الأيقونة الأصلية» على كل حال.
    if (!enabled) return;
    final key = await service.resolveToday();
    if (!mounted) return;
    setState(() => _todayKey = key);
  }

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    final applied = await AppIconService.instance.setEnabled(value);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _enabled = value;
      if (value && applied != null) {
        _todayKey = applied == AppIconService.defaultKey ? null : applied;
      }
    });
    // التفعيل الذي لم يُثمر تبديلًا يُقال للمستخدم: وإلا رأى المفتاح مضاءً
    // وأيقونته لم تتغيّر فظنّ العطل في جهازه.
    if (value && applied == null) {
      AppUtils.showCustomSnackbar(
          AppText.occasionIconFailed, SnackType.FAILURE);
    }
  }

  /// وصفٌ لما ستكون عليه الأيقونة اليوم، ليرى المستخدم أثر المفتاح فورًا
  /// بدل أن ينتظر مناسبة ليعرف أنه يعمل.
  String get _todayLabel {
    if (!_enabled) return AppText.occasionIconDefault;
    final key = _todayKey;
    if (key == null) return AppText.occasionIconNone;
    final names = <String, String>{
      'ramadan': AppText.occasionRamadan,
      'eid': AppText.occasionEid,
      'hijri_new_year': AppText.occasionHijriNewYear,
      'school_start': AppText.occasionSchoolStart,
      'national_day': AppText.occasionNationalDay,
    };
    return names[key] ?? AppText.occasionIconDefault;
  }

  @override
  Widget build(BuildContext context) {
    if (_supported != true) return const SizedBox.shrink();

    final isIos = Theme.of(context).platform == TargetPlatform.iOS;
    final note = isIos
        ? AppText.occasionIconIosNote
        : AppText.occasionIconAndroidNote;

    return AppCard(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(AppText.occasionIcon,
                    style: AppTextStyles.cardTitle),
              ),
              SizedBox(width: 12.w),
              AppSwitch(
                value: _enabled,
                // أثناء التبديل لا يُقبل ضغطٌ ثانٍ: التبديل على iOS يمرّ
                // بتنبيه النظام، وضغطتان متتاليتان تتركان المفتاح يخالف
                // الأيقونة الفعلية.
                onChanged: _busy ? (_) {} : _toggle,
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Text(AppText.occasionIconHint,
              style: AppTextStyles.caption.copyWith(height: 1.6)),
          // تنبيهُ السلوك والانقطاع لا يُذكر على iOS: تبديلُ الأيقونة هناك
          // لا ينجح إلا والتطبيق في المقدّمة، فلا سبيل إلى تبديلٍ صامتٍ
          // بأمرٍ من الخادم. ووعدٌ بما لا يقع أسوأ من ألّا يُوعَد به.
          //
          // وهو تحت المفتاح نفسه لا تحت مفتاحٍ ثانٍ: ما يراه المستخدم أمرٌ
          // واحد -- أن التطبيق يغيّر أيقونته -- فمفتاحان له يسألانه عن فرقٍ
          // لا يَعنيه.
          if (!isIos) ...[
            SizedBox(height: 6.h),
            Text(AppText.occasionIconNudgeHint,
                style: AppTextStyles.caption.copyWith(height: 1.6)),
          ],
          SizedBox(height: 10.h),
          Text('${AppText.occasionIconNow}: $_todayLabel',
              style: AppTextStyles.caption
                  .copyWith(fontWeight: FontWeight.w600, height: 1.5)),
          SizedBox(height: 6.h),
          Text(note, style: AppTextStyles.captionFaint.copyWith(height: 1.6)),
        ],
      ),
    );
  }
}
