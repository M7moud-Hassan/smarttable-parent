import 'package:equatable/equatable.dart';

import '../../../../../core/bloc/base_bloc.dart';
import '../../../../../core/errors/failure.dart';
import '../../../data/models/removal_model.dart';
import '../../../domain/entities/base_entity.dart';
import '../../../domain/entities/service_entities.dart';
import '../../../domain/usecases/get_removal_form_use_case.dart';
import '../../../domain/usecases/submit_removal_use_case.dart';
import '../../../domain/usecases/withdraw_removal_use_case.dart';

part 'removal_event.dart';
part 'removal_state.dart';

/// طلب إزالة ابن من مدرسة (شاشة هـ١١).
///
/// الأبناء والأسباب يأتيان من الخادم في نداء واحد، ولا يُقرأ شريط الأبناء
/// المحليّ: الشاشة تعمل على الأبناء كلّهم لا على المختار منهم، ومنهم من
/// مدرسةٍ غير مشتركة لا تظهر في بقيّة الشاشات.
class RemovalBloc extends BaseBloc<RemovalEvent, RemovalState> {
  RemovalBloc({
    required this.getRemovalFormUseCase,
    required this.submitRemovalUseCase,
    required this.withdrawRemovalUseCase,
  }) : super(RemovalInitial()) {
    on<RemovalEvent>((event, emit) async {
      if (event is GetRemovalFormEvent) {
        emit(RemovalLoading());
        result = await getRemovalFormUseCase();
        result.fold(
          (failure) => emit(RemovalFailureState(failure: failure)),
          (value) {
            final form = value as RemovalForm;
            _children = form.children;
            _reasons = form.reasons;
            // ما ينتظر قرار المدرسة لا يُختار مرّةً أخرى: الاختيار المحفوظ
            // قبل التحديث قد يكون صار طلبًا قائمًا.
            final keep = _children.any(
              (child) => child.student.id == _studentId && _selectable(child),
            );
            if (!keep) _studentId = null;
            emit(_form());
          },
        );
      } else if (event is SelectRemovalChildEvent) {
        _studentId = _studentId == event.studentId ? null : event.studentId;
        emit(_form());
      } else if (event is SelectRemovalReasonEvent) {
        _reason = event.reason;
        emit(_form());
      } else if (event is ChangeRemovalNoteEvent) {
        _note = event.note;
        emit(_form());
      } else if (event is SubmitRemovalEvent) {
        final studentId = _studentId;
        final reason = _reason;
        if (studentId == null || reason == null) return;
        emit(_form(sending: true));
        result = await submitRemovalUseCase(RemovalRequestEntity(
          studentId: studentId,
          reason: reason,
          note: _note,
        ));
        result.fold(
          (failure) {
            emit(_form());
            emit(RemovalFailureState(failure: failure));
          },
          (_) {
            // النموذج يُفرَّغ لأن الطلب صار بطاقةً في القائمة: بقاء السبب
            // والملاحظة يجعل الشاشة تبدو كأنّ الطلب لم يُرسل.
            _studentId = null;
            _reason = null;
            _note = '';
            emit(RemovalSubmittedState());
          },
        );
      } else if (event is WithdrawRemovalEvent) {
        emit(_form(sending: true));
        result = await withdrawRemovalUseCase(IdEntity(id: event.requestId));
        result.fold(
          (failure) {
            emit(_form());
            emit(RemovalFailureState(failure: failure));
          },
          (_) => emit(RemovalWithdrawnState()),
        );
      }
    });
  }

  final GetRemovalFormUseCase getRemovalFormUseCase;
  final SubmitRemovalUseCase submitRemovalUseCase;
  final WithdrawRemovalUseCase withdrawRemovalUseCase;

  List<RemovalCandidate> _children = const [];
  List<RemovalReason> _reasons = const [];
  String? _studentId;
  String? _reason;
  String _note = '';

  static bool _selectable(RemovalCandidate child) =>
      child.request?.isPending != true;

  RemovalFormState _form({bool sending = false}) => RemovalFormState(
        children: _children,
        reasons: _reasons,
        studentId: _studentId,
        reason: _reason,
        note: _note,
        sending: sending,
      );
}
