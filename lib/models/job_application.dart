import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/formatters.dart';

/// Null-safe view of an `applications/{studentUid}_{jobId}` document.
///
/// Applicant details are a snapshot copied at apply time, because employers
/// are not allowed to read students' `users` documents.
class JobApplication {
  JobApplication(this.id, Map<String, dynamic> data) : data = Map<String, dynamic>.unmodifiable(data);

  factory JobApplication.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      JobApplication(doc.id, doc.data() ?? const {});

  final String id;
  final Map<String, dynamic> data;

  String _s(String key) => (data[key] ?? '').toString().trim();

  String get jobId => _s('jobId');
  String get jobTitle => _s('jobTitle');
  String get companyName => _s('companyName');
  String get location => _s('location');
  String get salary => _s('salary');
  String get category => _s('category');
  String get studentId => _s('studentId').isNotEmpty ? _s('studentId') : _s('studentUid');
  String get studentName => _s('studentName');
  String get studentEmail => _s('studentEmail');
  String get studentPhone => _s('studentPhone');
  String get studentUniversity => _s('studentUniversity');
  String get studentMajor => _s('studentMajor');
  String get studentSkills => _s('studentSkills');
  String get studentKorean => _s('studentKorean');
  String get studentEnglish => _s('studentEnglish');
  String get studentExperience => _s('studentExperience');
  String get studentAvailability => _s('studentAvailability');
  String get studentPhotoUrl => _s('studentPhotoUrl');
  String get resumeUrl => _s('resumeUrl');
  String get employerId => _s('employerId');
  String get status => _s('status').isEmpty ? 'Pending' : _s('status');
  DateTime? get appliedAt => parseDate(data['appliedAt']);

  /// Profile completeness (0–100) at the time of applying, if recorded.
  int? get profileCompleteness {
    final v = data['profileCompleteness'];
    return v is num ? v.round() : null;
  }

  /// Answers to the job's screening questions.
  List<({String question, String answer})> get answers {
    final raw = data['answers'];
    if (raw is! Iterable) return const [];
    return [
      for (final e in raw)
        if (e is Map) (question: (e['q'] ?? '').toString(), answer: (e['a'] ?? '').toString()),
    ];
  }

  /// Interview arranged by the employer, or null.
  Interview? get interview {
    final raw = data['interview'];
    if (raw is! Map) return null;
    final at = parseDate(raw['at']);
    if (at == null) return null;
    return Interview(
      at: at,
      mode: (raw['mode'] ?? 'In person').toString(),
      place: (raw['place'] ?? '').toString(),
      note: (raw['note'] ?? '').toString(),
    );
  }

  DateTime? get lastMessageAt => parseDate(data['lastMessageAt']);
  String get lastMessageBy => _s('lastMessageBy');
  String get lastMessageText => _s('lastMessageText');
  DateTime? get studentReadAt => parseDate(data['studentReadAt']);
  DateTime? get employerReadAt => parseDate(data['employerReadAt']);
  DateTime? get studentDeliveredAt => parseDate(data['studentDeliveredAt']);
  DateTime? get employerDeliveredAt => parseDate(data['employerDeliveredAt']);

  /// When the *other* party (not [uid]) last opened / received the chat.
  DateTime? otherReadAt(String uid) => uid == studentId ? employerReadAt : studentReadAt;
  DateTime? otherDeliveredAt(String uid) => uid == studentId ? employerDeliveredAt : studentDeliveredAt;

  /// True when [uid] has an incoming message their device has not marked as
  /// delivered yet.
  bool needsDeliveryMarkFor(String uid) {
    final last = lastMessageAt;
    if (last == null || lastMessageBy.isEmpty || lastMessageBy == uid) return false;
    final delivered = uid == studentId ? studentDeliveredAt : employerDeliveredAt;
    return delivered == null || delivered.isBefore(last);
  }

  /// True when the other party sent a message the viewer has not opened yet.
  bool hasUnreadFor(String uid) {
    final last = lastMessageAt;
    if (last == null || lastMessageBy.isEmpty || lastMessageBy == uid) return false;
    final read = uid == studentId ? studentReadAt : employerReadAt;
    return read == null || read.isBefore(last);
  }

  bool get isWithdrawn => status == 'Withdrawn';
  bool get canWithdraw => const ['Pending', 'Under Review', 'Shortlisted'].contains(status);
  DateTime? get updatedAt => parseDate(data['updatedAt']);
}

class Interview {
  const Interview({required this.at, required this.mode, required this.place, required this.note});
  final DateTime at;

  /// In person | Video call | Phone
  final String mode;

  /// Address, video link or phone number.
  final String place;
  final String note;
}
