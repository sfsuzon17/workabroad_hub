import 'package:flutter_test/flutter_test.dart';
import 'package:workabroad_hub/core/job_filter.dart';
import 'package:workabroad_hub/core/work_rules.dart';
import 'package:workabroad_hub/models/job.dart';
import 'package:workabroad_hub/models/job_application.dart';

Job _job(Map<String, dynamic> data) => Job('j', {'status': 'active', ...data});

void main() {
  group('Minimum wage', () {
    test('2026 and 2027 values', () {
      expect(minimumWageOn(DateTime(2026, 6, 1)), 10320);
      expect(minimumWageOn(DateTime(2027, 1, 1)), 10700);
      expect(minimumWageOn(DateTime(2030, 1, 1)), 10700);
      expect(minimumWageOn(DateTime(2025, 1, 1)), 10320);
    });

    test('uses the later of today and the start date', () {
      final now = DateTime(2026, 11, 26);
      expect(minimumWageForJob(null, now: now), 10320);
      expect(minimumWageForJob(DateTime(2027, 2, 1), now: now), 10700);
      expect(minimumWageForJob(DateTime(2026, 1, 1), now: now), 10320);
    });
  });

  group('Shift hours', () {
    test('parses common formats', () {
      expect(shiftHours('18:00 - 22:00'), 4);
      expect(shiftHours('9:30~14:00'), 4.5);
      expect(shiftHours('10 to 16'), 6);
      expect(shiftHours('22:00 - 02:00'), 4); // overnight
      expect(shiftHours('flexible'), isNull);
    });

    test('weekly estimate splits weekdays and weekends', () {
      final h = estimateWeeklyHours(_job({'workingDays': 'Monday, Wednesday, Saturday', 'workingHours': '18:00 - 22:00'}))!;
      expect(h.weekday, 8);
      expect(h.weekend, 4);
      expect(h.total, 12);
      expect(estimateWeeklyHours(_job({'workingHours': '18:00 - 22:00'})), isNull);
    });
  });

  group('Visa limits (HiKorea, Jul 2026)', () {
    test('D-2 bachelor 1–2 years', () {
      expect(visaLimitFor(programId: 'd2_ba12', topikLevel: 2)!.weeklyHours, 10);
      final met = visaLimitFor(programId: 'd2_ba12', topikLevel: 3)!;
      expect(met.weeklyHours, 25);
      expect(met.weekendExempt, isTrue);
      expect(visaLimitFor(programId: 'd2_ba12', topikLevel: 4, preferential: true)!.weeklyHours, 30);
    });

    test('D-2 bachelor 3–4 years needs TOPIK 4', () {
      expect(visaLimitFor(programId: 'd2_ba34', topikLevel: 3)!.weeklyHours, 10);
      expect(visaLimitFor(programId: 'd2_ba34', topikLevel: 4)!.weeklyHours, 25);
    });

    test('graduate and D-4', () {
      expect(visaLimitFor(programId: 'd2_grad', topikLevel: 0)!.weeklyHours, 15);
      expect(visaLimitFor(programId: 'd2_grad', topikLevel: 5, preferential: true)!.weeklyHours, 35);
      final d4 = visaLimitFor(programId: 'd4', topikLevel: 2)!;
      expect(d4.weeklyHours, 20);
      expect(d4.weekendExempt, isFalse);
      expect(visaLimitFor(programId: 'unknown', topikLevel: 3), isNull);
    });

    test('weekend hours do not count for exempt D-2 students', () {
      final job = _job({'workingDays': 'Saturday, Sunday', 'workingHours': '09:00 - 21:00'}); // 24 h, weekend only
      final d2 = visaLimitFor(programId: 'd2_ba12', topikLevel: 3)!;
      expect(checkJobAgainstVisa(job, d2).fit, VisaFit.within);
      final d4 = visaLimitFor(programId: 'd4', topikLevel: 2)!;
      expect(checkJobAgainstVisa(job, d4).fit, VisaFit.over);
    });

    test('unknown hours are reported as unknown', () {
      final d2 = visaLimitFor(programId: 'd2_ba12', topikLevel: 3)!;
      expect(checkJobAgainstVisa(_job({}), d2).fit, VisaFit.unknown);
    });
  });

  test('profile completeness', () {
    expect(profileCompleteness({}), 0);
    final full = {
      'name': 'A', 'photoUrl': 'x', 'phone': '1', 'university': 'U', 'skills': 's', 'korean': 'Fluent', 'english': 'Fluent',
      'preferredCategory': 'Cafe', 'preferredLocation': 'Busan', 'availableDays': ['Monday'], 'experience': 'e', 'visaProgram': 'd4',
    };
    expect(profileCompleteness(full), 100);
    expect(profileCompleteness(full, includeResume: true), lessThan(100));
  });

  test('Korean city and category names match in search', () {
    final jobs = [_job({'title': 'Barista', 'category': 'Cafe', 'location': 'Haeundae-gu, Busan'})];
    expect(const JobFilter(query: '카페').apply(jobs), hasLength(1));
    expect(const JobFilter(location: '부산').apply(jobs), hasLength(1));
    expect(const JobFilter(location: '서울').apply(jobs), isEmpty);
  });

  group('Application', () {
    test('withdraw rules and unread messages', () {
      final a = JobApplication('s_j', {
        'studentId': 's',
        'employerId': 'e',
        'status': 'Shortlisted',
        'lastMessageAt': DateTime(2026, 11, 20, 10),
        'lastMessageBy': 'e',
        'studentReadAt': DateTime(2026, 11, 20, 9),
      });
      expect(a.canWithdraw, isTrue);
      expect(a.hasUnreadFor('s'), isTrue);
      expect(a.hasUnreadFor('e'), isFalse);
      expect(JobApplication('x', {'status': 'Accepted'}).canWithdraw, isFalse);
    });

    test('interview and answers', () {
      final a = JobApplication('x', {
        'interview': {'at': DateTime(2026, 12, 1, 14), 'mode': 'Video call', 'place': 'https://meet.example'},
        'answers': [
          {'q': 'Weekends?', 'a': 'Yes'},
        ],
      });
      expect(a.interview!.mode, 'Video call');
      expect(a.answers.single.answer, 'Yes');
    });
  });
}
