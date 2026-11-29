part of 'removal_bloc.dart';

sealed class RemovalState extends Equatable {
  const RemovalState();

  @override
  List<Object?> get props => [];
}

final class RemovalInitial extends RemovalState {}

final class RemovalLoading extends RemovalState {}

final class RemovalFailureState extends RemovalState {
  const RemovalFailureState({required this.failure});

  final Failure failure;

  @override
  List<Object?> get props => [failure, DateTime.now().microsecondsSinceEpoch];
}

/// أُرسل الطلب — تعيد الشاشة تحميل القائمة لتظهر بطاقتُه بحالتها.
final class RemovalSubmittedState extends RemovalState {
  @override
  List<Object?> get props => [DateTime.now().microsecondsSinceEpoch];
}

/// سُحب طلبٌ لم تُقرّره المدرسة بعد.
final class RemovalWithdrawnState extends RemovalState {
  @override
  List<Object?> get props => [DateTime.now().microsecondsSinceEpoch];
}

/// حالة الشاشة كاملة — الأبناء والأسباب وما اختاره وليّ الأمر.
final class RemovalFormState extends RemovalState {
  const RemovalFormState({
    required this.children,
    required this.reasons,
    required this.studentId,
    required this.reason,
    required this.note,
    required this.sending,
  });

  final List<RemovalCandidate> children;
  final List<RemovalReason> reasons;

  /// الابن المختار للإزالة — لا شيء حتى يختاره.
  final String? studentId;

  /// مفتاح السبب المختار.
  final String? reason;
  final String note;

  /// نداءٌ قائم: يُعطِّل الزرّ فلا يُرسل الطلب مرّتين بنقرتين متتاليتين.
  final bool sending;

  RemovalCandidate? get selected {
    for (final child in children) {
      if (child.student.id == studentId) return child;
    }
    return null;
  }

  /// «سبب آخر» بلا نصّ لا يقول للمدرسة شيئًا تقرّر به، والخادم يردّه —
  /// فيُمنع الزرّ قبل النداء.
  bool get needsNote => reason == 'other' && note.trim().isEmpty;

  bool get canSubmit =>
      !sending && studentId != null && reason != null && !needsNote;

  @override
  List<Object?> get props =>
      [children, reasons, studentId, reason, note, sending];
}
