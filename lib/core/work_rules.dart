import '../models/job.dart';
import 'job_categories.dart';

// ---------------------------------------------------------------- Wages

/// Korea's legal hourly minimum wage.
/// 2026: ₩10,320. 2027: ₩10,700 (Ministry of Employment and Labor notice,
/// 5 Aug 2026, effective 1 Jan 2027). Update this table each August.
const Map<int, int> kMinimumWageByYear = {2026: 10320, 2027: 10700};

/// Minimum hourly wage that applies on [date]. Years after the table use the
/// latest known value; years before it use the earliest.
int minimumWageOn(DateTime date) {
  final years = kMinimumWageByYear.keys.toList()..sort();
  if (date.year <= years.first) return kMinimumWageByYear[years.first]!;
  if (date.year >= years.last) return kMinimumWageByYear[years.last]!;
  return kMinimumWageByYear[date.year] ?? kMinimumWageByYear[years.last]!;
}

/// Minimum wage for a job: checked at the later of today and the start date.
int minimumWageForJob(DateTime? startDate, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final date = startDate != null && startDate.isAfter(today) ? startDate : today;
  return minimumWageOn(date);
}

// ---------------------------------------------------------- Job hours

class WeeklyHours {
  const WeeklyHours({required this.weekday, required this.weekend});
  final double weekday;
  final double weekend;
  double get total => weekday + weekend;
}

/// Parses "18:00 - 22:00", "9:30~14:00", "10 to 16" into hours per shift.
/// Returns null when the text cannot be understood.
double? shiftHours(String text) {
  final m = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*(?:-|~|–|—|to)\s*(\d{1,2})(?::(\d{2}))?').firstMatch(text.toLowerCase());
  if (m == null) return null;
  final sh = int.parse(m.group(1)!);
  final sm = int.tryParse(m.group(2) ?? '') ?? 0;
  final eh = int.parse(m.group(3)!);
  final em = int.tryParse(m.group(4) ?? '') ?? 0;
  if (sh > 24 || eh > 24 || sm > 59 || em > 59) return null;
  var minutes = (eh * 60 + em) - (sh * 60 + sm);
  if (minutes <= 0) minutes += 24 * 60; // overnight shift
  return minutes / 60.0;
}

/// Weekly hours of a job, split into weekdays and weekends, estimated from
/// its working days and working hours. Null when either is missing.
WeeklyHours? estimateWeeklyHours(Job job) {
  final per = shiftHours(job.workingHours.isNotEmpty ? job.workingHours : job.schedule);
  if (per == null) return null;
  final text = '${job.workingDays} ${job.schedule}'.toLowerCase();
  var weekday = 0;
  var weekend = 0;
  for (var i = 0; i < JobOptions.weekdays.length; i++) {
    final day = JobOptions.weekdays[i].toLowerCase();
    if (text.contains(day) || RegExp('\\b${day.substring(0, 3)}\\b').hasMatch(text)) {
      if (i >= 5) {
        weekend++;
      } else {
        weekday++;
      }
    }
  }
  if (weekday + weekend == 0) return null;
  return WeeklyHours(weekday: per * weekday, weekend: per * weekend);
}

// ------------------------------------------------------- Visa hours

/// Part-time work limits for international students.
/// Source: HiKorea integrated guidance (9 Jul 2026) / Ministry of Justice
/// manual (1 Jun 2026). Rules change — always confirm with 1345 or the
/// immigration office. Values: hours per week.
class VisaProgram {
  const VisaProgram({
    required this.id,
    required this.label,
    required this.topikRequired,
    required this.hoursNotMet,
    required this.hoursMet,
    required this.hoursPreferential,
    required this.weekendExemptWhenMet,
  });

  final String id;

  /// English label / translation key.
  final String label;
  final int topikRequired;
  final int hoursNotMet;
  final int hoursMet;
  final int hoursPreferential;

  /// D-2 degree students who meet the Korean standard have no separate limit
  /// on weekends, public holidays and vacations. D-4 trainees do not.
  final bool weekendExemptWhenMet;

  static const all = <VisaProgram>[
    VisaProgram(id: 'd4', label: 'D-4 Korean language trainee', topikRequired: 2, hoursNotMet: 10, hoursMet: 20, hoursPreferential: 25, weekendExemptWhenMet: false),
    VisaProgram(id: 'd2_associate', label: 'D-2 Associate degree', topikRequired: 3, hoursNotMet: 10, hoursMet: 25, hoursPreferential: 30, weekendExemptWhenMet: true),
    VisaProgram(id: 'd2_ba12', label: "D-2 Bachelor's, years 1–2", topikRequired: 3, hoursNotMet: 10, hoursMet: 25, hoursPreferential: 30, weekendExemptWhenMet: true),
    VisaProgram(id: 'd2_ba34', label: "D-2 Bachelor's, years 3–4", topikRequired: 4, hoursNotMet: 10, hoursMet: 25, hoursPreferential: 30, weekendExemptWhenMet: true),
    VisaProgram(id: 'd2_grad', label: "D-2 Master's or doctoral", topikRequired: 4, hoursNotMet: 15, hoursMet: 30, hoursPreferential: 35, weekendExemptWhenMet: true),
  ];

  static VisaProgram? byId(String id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class VisaLimit {
  const VisaLimit({required this.program, required this.weeklyHours, required this.standardMet, required this.weekendExempt});
  final VisaProgram program;
  final int weeklyHours;
  final bool standardMet;

  /// When true only weekday hours count toward [weeklyHours].
  final bool weekendExempt;
}

/// Limit for a student, or null when the visa programme is not set.
VisaLimit? visaLimitFor({required String programId, required int topikLevel, bool preferential = false}) {
  final p = VisaProgram.byId(programId);
  if (p == null) return null;
  final met = topikLevel >= p.topikRequired;
  final hours = !met ? p.hoursNotMet : (preferential ? p.hoursPreferential : p.hoursMet);
  return VisaLimit(program: p, weeklyHours: hours, standardMet: met, weekendExempt: met && p.weekendExemptWhenMet);
}

VisaLimit? visaLimitFromProfile(Map<String, dynamic> profile) => visaLimitFor(
      programId: (profile['visaProgram'] ?? '').toString(),
      topikLevel: int.tryParse('${profile['topikLevel'] ?? 0}') ?? 0,
      preferential: profile['visaPreferential'] == true,
    );

enum VisaFit { within, near, over, unknown }

class VisaCheck {
  const VisaCheck({required this.fit, required this.countedHours, required this.limit, required this.otherHours});
  final VisaFit fit;

  /// Hours of this job that count toward the limit (null if unknown).
  final double? countedHours;
  final VisaLimit limit;

  /// Hours the student already works elsewhere each week.
  final double otherHours;

  double get remaining => limit.weeklyHours - otherHours - (countedHours ?? 0);
}

/// Whether [job] fits the student's weekly limit on top of [otherHours].
VisaCheck checkJobAgainstVisa(Job job, VisaLimit limit, {double otherHours = 0}) {
  final hours = estimateWeeklyHours(job);
  if (hours == null) {
    return VisaCheck(fit: VisaFit.unknown, countedHours: null, limit: limit, otherHours: otherHours);
  }
  final counted = limit.weekendExempt ? hours.weekday : hours.total;
  final total = counted + otherHours;
  final fit = total > limit.weeklyHours
      ? VisaFit.over
      : (total > limit.weeklyHours * 0.85 ? VisaFit.near : VisaFit.within);
  return VisaCheck(fit: fit, countedHours: counted, limit: limit, otherHours: otherHours);
}

// --------------------------------------------------- Profile completeness

/// Share (0–100) of profile fields a student has filled in. Shown on the
/// profile page and copied to applications so employers can see it.
int profileCompleteness(Map<String, dynamic> p, {bool includeResume = false}) {
  bool has(String k) => (p[k] ?? '').toString().trim().isNotEmpty;
  final checks = <bool>[
    has('name'),
    has('photoUrl'),
    has('phone'),
    has('university'),
    has('skills'),
    has('korean'),
    has('english'),
    has('preferredCategory'),
    has('preferredLocation'),
    ((p['availableDays'] as List?) ?? const []).isNotEmpty,
    has('experience'),
    has('visaProgram'),
    if (includeResume) has('resumeUrl'),
  ];
  return (checks.where((c) => c).length / checks.length * 100).round();
}
