import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/conts/app_colors.dart';
import '../../../../core/conts/app_text_styles.dart';
import '../../../../core/conts/text.dart';
import '../../../../core/enums/snack_bar_type_enum.dart';
import '../../../../core/share/inputs/app_text_field.dart';
import '../../../../core/share/widgets/app_card.dart';
import '../../../../core/share/widgets/buttons.dart';
import '../../../../core/share/widgets/parent_scaffold.dart';
import '../../../../core/share/widgets/selectors.dart';
import '../../../../core/share/widgets/student_avatar.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../injections/injection_main.dart';
import '../../data/models/removal_model.dart';
import '../bloc/removal/removal_bloc.dart';
import 'main_shell.dart';

/// هـ11 إزالة ابن من مدرسة — طلبٌ تراجعه المدرسة لا فصلٌ فوريّ.
///
/// الأبناء تُقرأ من الخادم لا من شريط الأبناء: الشاشة تعمل عليهم كلّهم،
/// ومنهم من مدرسةٍ تركها الابن فلا تظهر في بقيّة الشاشات.
class RemoveChildPage extends StatefulWidget {
  const RemoveChildPage({super.key});

  @override
  State<RemoveChildPage> createState() => _RemoveChildPageState();
}

class _RemoveChildPageState extends State<RemoveChildPage> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => bloc<RemovalBloc>()..add(const GetRemovalFormEvent()),
      child: BlocConsumer<RemovalBloc, RemovalState>(
        listener: (context, state) {
          if (state is RemovalSubmittedState) {
            AppUtils.showCustomSnackbar(AppText.removeChildSent, SnackType.SUCESS);
            // الحقل يُفرَّغ مع النموذج: البلوك نسي الملاحظة، والمتحكّم لا
            // يسمع به فيبقى نصُّها معروضًا على طلبٍ أُرسل.
            _note.clear();
            context.read<RemovalBloc>().add(const GetRemovalFormEvent());
          } else if (state is RemovalWithdrawnState) {
            AppUtils.showCustomSnackbar(
                AppText.removeChildWithdrawn, SnackType.SUCESS);
            context.read<RemovalBloc>().add(const GetRemovalFormEvent());
          } else if (state is RemovalFailureState) {
            AppUtils.showCustomSnackbar(state.failure.message, SnackType.FAILURE);
          }
        },
        builder: (context, state) {
          return ParentScaffold(
            title: AppText.removeChildTitle,
            onBack: AppUtils.back,
            showBottomNav: false,
            onTabSelected: MainShell.openTab,
            body: state is RemovalFormState
                ? _form(context, state)
                : Padding(
                    padding: EdgeInsets.symmetric(vertical: 80.h),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
          );
        },
      ),
    );
  }

  Widget _form(BuildContext context, RemovalFormState state) {
    final bloc = context.read<RemovalBloc>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 6.h),
        Text(AppText.removeChildHeading, style: AppTextStyles.sectionTitle),
        SizedBox(height: 12.h),
        InfoBanner(
          message: AppText.removeChildIntro,
          background: AppColors.warningSoft,
          foreground: AppColors.warning,
        ),
        SizedBox(height: 22.h),
        FieldLabel(AppText.removeChildPickChild),
        SizedBox(height: 12.h),
        if (state.children.isEmpty)
          FieldHint(AppText.removeChildEmpty)
        else
          for (final child in state.children) ...[
            _childCard(bloc, state, child),
            SizedBox(height: 12.h),
          ],
        SizedBox(height: 10.h),
        FieldLabel(AppText.removeChildPickReason),
        SizedBox(height: 12.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            for (final reason in state.reasons)
              ChoicePill(
                label: reason.label,
                selected: state.reason == reason.key,
                onTap: () =>
                    bloc.add(SelectRemovalReasonEvent(reason: reason.key)),
              ),
          ],
        ),
        SizedBox(height: 22.h),
        FieldLabel(AppText.removeChildNote),
        SizedBox(height: 12.h),
        AppTextArea(
          controller: _note,
          hint: AppText.removeChildNoteHint,
          onChanged: (value) => bloc.add(ChangeRemovalNoteEvent(note: value)),
        ),
        if (state.needsNote) ...[
          SizedBox(height: 8.h),
          FieldHint(AppText.removeChildNoteRequired, color: AppColors.danger),
        ],
        SizedBox(height: 28.h),
        PrimaryButton(
          label: AppText.removeChildSubmit,
          color: AppColors.danger,
          enabled: state.canSubmit,
          onTap: () => _confirm(context, state),
        ),
        SizedBox(height: 14.h),
        Text(
          AppText.removeChildFooterHint,
          textAlign: TextAlign.center,
          style: AppTextStyles.captionFaint,
        ),
      ],
    );
  }

  /// بطاقة ابن: تُختار بالنقر، إلا أن يكون له طلبٌ ينتظر قرار المدرسة —
  /// فالبطاقة حينها خبرٌ عن طلبه وزرُّ سحبه لا خيارًا يُعاد.
  Widget _childCard(
    RemovalBloc bloc,
    RemovalFormState state,
    RemovalCandidate child,
  ) {
    final request = child.request;
    final pending = request?.isPending == true;
    final selected = state.studentId == child.student.id;

    return AppCard(
      borderColor: selected ? AppColors.danger : null,
      onTap: pending
          ? null
          : () => bloc.add(SelectRemovalChildEvent(studentId: child.student.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StudentAvatar(
                name: child.student.name,
                photo: child.student.photo,
                size: 48,
                selected: selected,
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(child.student.name, style: AppTextStyles.cardTitle),
                    SizedBox(height: 6.h),
                    Text(child.student.school, style: AppTextStyles.bodyMuted),
                    SizedBox(height: 4.h),
                    Text(child.student.classLabel, style: AppTextStyles.captionFaint),
                  ],
                ),
              ),
              if (!pending)
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 22.sp,
                  color: selected ? AppColors.danger : AppColors.textFaint,
                ),
            ],
          ),
          if (child.duplicate) ...[
            SizedBox(height: 12.h),
            StatusPill(
              label: AppText.removeChildDuplicate,
              background: AppColors.warningSoft,
              foreground: AppColors.warning,
            ),
          ],
          if (request != null) ...[
            SizedBox(height: 12.h),
            Row(
              children: [
                StatusPill(
                  label: request.statusLabel,
                  background: pending
                      ? AppColors.warningSoft
                      : (request.isRejected
                          ? AppColors.dangerSoft
                          : AppColors.successSoft),
                  foreground: pending
                      ? AppColors.warning
                      : (request.isRejected
                          ? AppColors.dangerText
                          : AppColors.success),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(request.created, style: AppTextStyles.captionFaint),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            FieldHint(
              pending ? AppText.removeChildPendingHint : request.reasonLabel,
            ),
            if (request.reviewedNote.isNotEmpty) ...[
              SizedBox(height: 6.h),
              FieldHint('${AppText.removeChildSchoolNote}: ${request.reviewedNote}'),
            ],
            if (pending) ...[
              SizedBox(height: 12.h),
              SmallPillButton(
                label: AppText.removeChildWithdraw,
                filled: false,
                color: AppColors.danger,
                expand: false,
                onTap: state.sending
                    ? null
                    : () => bloc.add(WithdrawRemovalEvent(requestId: request.id)),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// الإزالة لا تُراجع من التطبيق بعد إرسالها إلا بسحبها، وقد تكون عن الابن
  /// الوحيد في الحساب — فتُقال العاقبة قبل الإرسال لا بعده.
  void _confirm(BuildContext context, RemovalFormState state) {
    final bloc = context.read<RemovalBloc>();
    final onlyChild = state.children.length == 1;
    final child = state.selected;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(AppText.removeChildConfirmTitle, style: AppTextStyles.cardTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (child != null) ...[
              Text(
                '${child.student.name} — ${child.student.school}',
                style: AppTextStyles.body,
              ),
              SizedBox(height: 10.h),
            ],
            Text(
              AppText.removeChildConfirmBody,
              style: AppTextStyles.paragraph.copyWith(height: 1.8),
            ),
            if (onlyChild) ...[
              SizedBox(height: 10.h),
              Text(
                AppText.removeChildOnlyChildWarning,
                style: AppTextStyles.paragraph
                    .copyWith(height: 1.8, color: AppColors.dangerText),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              AppText.cancel,
              style: AppTextStyles.body.copyWith(color: AppColors.textMuted),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              bloc.add(const SubmitRemovalEvent());
            },
            child: Text(
              AppText.removeChildSubmit,
              style: AppTextStyles.body.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
