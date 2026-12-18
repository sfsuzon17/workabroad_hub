import '../models/job.dart';
import 'job_categories.dart';

/// One line of the "Why this matches" explanation.
class MatchReason {
  const MatchReason(this.label, this.matched, [this.params = const {}]);

  /// English text / translation key, e.g. "Category: {value}".
  final String label;
  final bool matched;
  final Map<String, Object?> params;
}

class MatchResult {
  const MatchResult({required this.score, required this.reasons, required this.missingFields});

  /// 0–100, or null when the profile is too incomplete to score honestly.
  final int? score;
  final List<MatchReason> reasons;

  /// English labels of the profile fields the student still needs to fill in.
  final List<String> missingFields;

  bool get isComplete => score != null;
}

/// Deterministic, explainable job matching.
///
/// Weights: category 30, location 20, skills 25, language 15, schedule 10.
/// A criterion is skipped (and the weights re-normalised) when the job does
/// not provide the information needed to judge it, so missing job data never
/// silently lowers a student's score. No randomness is involved.
class JobMatcher {
  JobMatcher._();

  static const categoryWeight = 30.0;
  static const locationWeight = 20.0;
  static const skillsWeight = 25.0;
  static const languageWeight = 15.0;
  static const scheduleWeight = 10.0;

  /// Profile fields required before a score is shown.
  static List<String> missingProfileFields(Map<String, dynamic> profile) {
    String v(String k) => (profile[k] ?? '').toString().trim();
    final missing = <String>[];
    if (v('preferredCategory').isEmpty) missing.add('Preferred job category');
    if (v('preferredLocation').isEmpty) missing.add('Preferred location');
    if (v('korean').isEmpty) missing.add('Korean level');
    if (v('skills').isEmpty) missing.add('Skills');
    return missing;
  }

  static MatchResult match(Map<String, dynamic> profile, Job job) {
    final missing = missingProfileFields(profile);
    if (missing.isNotEmpty) {
      return MatchResult(score: null, reasons: const [], missingFields: missing);
    }

    String v(String k) => (profile[k] ?? '').toString().trim();
    var earned = 0.0;
    var possible = 0.0;
    final reasons = <MatchReason>[];

    void add(double weight, double score) {
      possible += weight;
      earned += weight * (score < 0 ? 0.0 : (score > 1 ? 1.0 : score));
    }

    // Category
    if (job.category.isNotEmpty) {
      final ok = job.category.toLowerCase() == v('preferredCategory').toLowerCase();
      add(categoryWeight, ok ? 1.0 : 0.0);
      reasons.add(MatchReason('Category: {value}', ok, {'value': job.category}));
    }

    // Location: the job's location text mentions the preferred region.
    final region = v('preferredLocation');
    if (job.location.isNotEmpty && region.toLowerCase() != 'other') {
      final ok = job.location.toLowerCase().contains(region.toLowerCase());
      add(locationWeight, ok ? 1.0 : 0.0);
      reasons.add(MatchReason('Location: {value}', ok, {'value': job.location}));
    }

    // Skills: share of the job's required skills that the student lists.
    final jobSkills = job.skills.map((s) => s.toLowerCase()).toList();
    if (jobSkills.isNotEmpty) {
      final studentSkills = v('skills')
          .split(RegExp(r'[,;/\n]'))
          .map((s) => s.trim().toLowerCase())
          .where((s) => s.isNotEmpty)
          .toList();
      final matched = jobSkills
          .where((js) => studentSkills.any((ss) => ss.contains(js) || js.contains(ss)))
          .length;
      add(skillsWeight, matched / jobSkills.length);
      reasons.add(MatchReason('Skills: {matched} of {total} required', matched == jobSkills.length,
          {'matched': matched, 'total': jobSkills.length}));
    }

    // Language: Korean and English levels against the requirements.
    final langScores = <double>[];
    for (final pair in [
      ('Korean', job.koreanLevel, v('korean')),
      ('English', job.englishLevel, v('english')),
    ]) {
      final required = JobOptions.levelIndex(pair.$2);
      if (required == 0) continue;
      final have = JobOptions.levelIndex(pair.$3);
      final score = have >= required ? 1.0 : (have == required - 1 ? 0.5 : 0.0);
      langScores.add(score);
      reasons.add(MatchReason('{language}: requires {required}, you have {have}', score == 1,
          {'language': pair.$1, 'required': pair.$2, 'have': pair.$3.isEmpty ? '-' : pair.$3}));
    }
    if (langScores.isNotEmpty) {
      add(languageWeight, langScores.reduce((a, b) => a + b) / langScores.length);
    }

    // Schedule: preferred time of day and available days.
    final availability = v('availability');
    final schedule = '${job.schedule} ${job.workingHours} ${job.workingDays}'.toLowerCase();
    final days = (profile['availableDays'] as List?)?.map((e) => e.toString().toLowerCase()).toList() ?? const <String>[];
    if (schedule.trim().isNotEmpty && availability.isNotEmpty) {
      final timeOk = availability.toLowerCase() == 'flexible' || schedule.contains(availability.toLowerCase());
      final mentionedDays = JobOptions.weekdays.where((d) => schedule.contains(d.toLowerCase()) || schedule.contains(d.substring(0, 3).toLowerCase())).toList();
      var score = timeOk ? 1.0 : 0.0;
      if (mentionedDays.isNotEmpty && days.isNotEmpty) {
        final covered = mentionedDays.where((d) => days.contains(d.toLowerCase())).length / mentionedDays.length;
        score = (score + covered) / 2;
      }
      add(scheduleWeight, score);
      reasons.add(MatchReason('Schedule: {value}', score >= 0.75, {'value': job.schedule.isEmpty ? '-' : job.schedule}));
    }

    final result = possible == 0 ? 0 : (earned / possible * 100).round();
    return MatchResult(score: result, reasons: reasons, missingFields: const []);
  }
}
