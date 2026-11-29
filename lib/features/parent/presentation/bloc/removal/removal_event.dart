part of 'removal_bloc.dart';

sealed class RemovalEvent extends Equatable {
  const RemovalEvent();

  @override
  List<Object?> get props => [];
}

final class GetRemovalFormEvent extends RemovalEvent {
  const GetRemovalFormEvent();
}

final class SelectRemovalChildEvent extends RemovalEvent {
  const SelectRemovalChildEvent({required this.studentId});

  final String studentId;

  @override
  List<Object?> get props => [studentId];
}

final class SelectRemovalReasonEvent extends RemovalEvent {
  const SelectRemovalReasonEvent({required this.reason});

  /// مفتاح السبب كما أرسله الخادم لا لافتتُه.
  final String reason;

  @override
  List<Object?> get props => [reason];
}

final class ChangeRemovalNoteEvent extends RemovalEvent {
  const ChangeRemovalNoteEvent({required this.note});

  final String note;

  @override
  List<Object?> get props => [note];
}

final class SubmitRemovalEvent extends RemovalEvent {
  const SubmitRemovalEvent();
}

final class WithdrawRemovalEvent extends RemovalEvent {
  const WithdrawRemovalEvent({required this.requestId});

  final String requestId;

  @override
  List<Object?> get props => [requestId];
}
