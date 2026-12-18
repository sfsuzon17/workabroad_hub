import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/formatters.dart';

/// Read-only, null-safe view of a `jobs/{jobId}` document.
///
/// Field names match the existing Firestore schema. Older documents that miss
/// newer fields still load with sensible defaults.
class Job {
  Job(this.id, Map<String, dynamic> data) : data = Map<String, dynamic>.unmodifiable(data);

  factory Job.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) => Job(doc.id, doc.data() ?? const {});

  final String id;
  final Map<String, dynamic> data;

  String _s(String key) => (data[key] ?? '').toString().trim();

  String get title => _s('title');
  String get category => _s('category');
  String get companyName => _s('companyName').isNotEmpty ? _s('companyName') : _s('company');
  String get companyLogoUrl => _s('companyLogoUrl');
  String get description => _s('description');
  String get responsibilities => _s('responsibilities');
  String get requirements => _s('requirements');
  String get koreanLevel => _s('korean');
  String get englishLevel => _s('english');
  String get experience => _s('experience');
  String get location => _s('location');
  String get employmentType => _s('employmentType');
  String get workingDays => _s('workingDays');
  String get workingHours => _s('workingHours');
  String get contactPerson => _s('contactPerson');
  String get contactEmail => _s('contactEmail');
  String get contactPhone => _s('contactPhone');
  String get instructions => _s('instructions');
  String get employerId => _s('employerId');
  String get status => _s('status').toLowerCase();

  int? get vacancies => _int(data['vacancies']);

  /// Up to three screening questions the employer asks applicants.
  List<String> get questions {
    final raw = data['questions'];
    if (raw is! Iterable) return const [];
    return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).take(3).toList();
  }

  /// Map position chosen by the employer (optional).
  double? get lat => _double(data['lat']);
  double? get lng => _double(data['lng']);
  bool get hasLocation => lat != null && lng != null;

  /// Posted within the last three days.
  bool get isNew {
    final c = createdAt;
    return c != null && DateTime.now().difference(c).inDays < 3;
  }
  int? get hourlyWage => _int(data['hourlyWage']) ?? _wageFromText(_s('salary'));

  /// Legacy free-text salary, e.g. "₩12,000 / hour".
  String get salaryText => _s('salary');

  String get schedule {
    final s = _s('schedule');
    if (s.isNotEmpty) return s;
    return [workingDays, workingHours].where((e) => e.isNotEmpty).join(' • ');
  }

  List<String> get skills {
    final raw = data['skills'];
    final list = raw is Iterable ? raw.map((e) => e.toString()) : raw?.toString().split(RegExp(r'[,;/\n]')) ?? const <String>[];
    return list.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  DateTime? get startDate => parseDate(data['startDate']);
  DateTime? get applicationDeadline => parseDate(data['applicationDeadline'] ?? data['deadline']);
  DateTime? get createdAt => parseDate(data['createdAt']);
  DateTime? get updatedAt => parseDate(data['updatedAt']);

  /// The deadline day itself is still open; the job expires after it ends.
  bool get isPastDeadline {
    final d = applicationDeadline;
    if (d == null) return false;
    return DateTime.now().isAfter(DateTime(d.year, d.month, d.day).add(const Duration(days: 1)));
  }

  /// Status shown to users. Active jobs past their deadline are "expired".
  String get effectiveStatus {
    final s = status == 'published' ? 'active' : status;
    if (s == 'active' && isPastDeadline) return 'expired';
    return s.isEmpty ? 'active' : s;
  }

  bool get isPublic => effectiveStatus == 'active';

  /// Days until the deadline (0 = today). Null when there is no deadline.
  int? get daysUntilDeadline {
    final d = applicationDeadline;
    if (d == null) return null;
    final now = DateTime.now();
    return DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  bool get expiresSoon {
    final days = daysUntilDeadline;
    return isPublic && days != null && days >= 0 && days <= 7;
  }

  /// Lower-cased text used by keyword search.
  String get searchText => [title, companyName, category, location, description, skills.join(' '), employmentType]
      .join(' ')
      .toLowerCase();

  static double? _double(Object? v) {
    if (v is num) return v.toDouble();
    if (v == null) return null;
    return double.tryParse(v.toString());
  }

  static int? _int(Object? v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.round();
    return int.tryParse(v.toString().replaceAll(RegExp(r'[^0-9]'), ''));
  }

  static int? _wageFromText(String text) {
    final match = RegExp(r'(\d[\d,]{3,})').firstMatch(text);
    if (match == null) return null;
    return int.tryParse(match.group(1)!.replaceAll(',', ''));
  }
}
