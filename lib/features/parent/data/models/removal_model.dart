import 'package:equatable/equatable.dart';

import 'student_model.dart';

/// سببُ طلب الإزالة كما تسمّيه المدرسة — يأتي من الخادم ولا يُكتب هنا.
///
/// القائمة في `StudentRemovalRequest.REASON_CHOICES`، وتُقرأ كما هي: نصٌّ
/// مكتوبٌ في التطبيق يخالف ما تراه المدرسة في صندوق واردها لو زادت سببًا.
class RemovalReason extends Equatable {
  const RemovalReason({required this.key, required this.label});

  final String key;
  final String label;

  factory RemovalReason.fromJson(Map<String, dynamic> json) => RemovalReason(
        key: json['key']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
      );

  @override
  List<Object?> get props => [key, label];
}

/// طلبٌ أرسله وليّ الأمر عن ابن — حالتُه وجوابُ المدرسة عنه.
class RemovalRequest extends Equatable {
  const RemovalRequest({
    required this.id,
    required this.status,
    required this.statusLabel,
    required this.reasonLabel,
    required this.note,
    required this.reviewedNote,
    required this.created,
  });

  final String id;

  /// `pending` أو `approved` أو `rejected` أو `cancelled`.
  final String status;

  final String statusLabel;
  final String reasonLabel;
  final String note;

  /// ما كتبته المدرسة مع قرارها — يُعرض في البطاقة بعد الردّ.
  final String reviewedNote;

  /// تاريخُ الطلب بتقويم المدرسة، مُنسَّقًا في الخادم.
  final String created;

  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';

  factory RemovalRequest.fromJson(Map<String, dynamic> json) => RemovalRequest(
        id: json['id']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        statusLabel: json['status_label']?.toString() ?? '',
        reasonLabel: json['reason_label']?.toString() ?? '',
        note: json['note']?.toString() ?? '',
        reviewedNote: json['reviewed_note']?.toString() ?? '',
        created: json['created']?.toString() ?? '',
      );

  @override
  List<Object?> get props => [id, status, statusLabel, reasonLabel, created];
}

/// ابنٌ في شاشة الإزالة: بطاقتُه، وهل هو مكرّرٌ بين مدرستين، وطلبُه القائم.
class RemovalCandidate extends Equatable {
  const RemovalCandidate({
    required this.student,
    required this.duplicate,
    this.request,
  });

  final Student student;

  /// ظهر الاسم نفسه عند مدرسةٍ أخرى من أبناء هذا الحساب — أثرُ انتقالٍ
  /// بينهما، وهو ما يُعلَّم في الشاشة كي لا يُزيل وليُّ الأمر ابنًا سليم
  /// القيد بالخطأ.
  final bool duplicate;

  /// آخر طلبٍ عن هذا الابن، إن وُجد.
  final RemovalRequest? request;

  factory RemovalCandidate.fromJson(Map<String, dynamic> json) {
    final request = json['request'];
    return RemovalCandidate(
      student: Student.fromJson(json),
      duplicate: json['duplicate'] == true,
      request: request is Map<String, dynamic>
          ? RemovalRequest.fromJson(request)
          : null,
    );
  }

  @override
  List<Object?> get props => [student, duplicate, request];
}

/// ما تُبنى به الشاشة: الأبناء والأسباب معًا في نداءٍ واحد.
class RemovalForm extends Equatable {
  const RemovalForm({required this.children, required this.reasons});

  final List<RemovalCandidate> children;
  final List<RemovalReason> reasons;

  factory RemovalForm.fromJson(Map<String, dynamic> json) => RemovalForm(
        children: ((json['children'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RemovalCandidate.fromJson)
            .toList(),
        reasons: ((json['reasons'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(RemovalReason.fromJson)
            .toList(),
      );

  @override
  List<Object?> get props => [children, reasons];
}
