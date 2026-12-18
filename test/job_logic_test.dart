import 'package:flutter_test/flutter_test.dart';
import 'package:workabroad_hub/core/formatters.dart';
import 'package:workabroad_hub/core/job_categories.dart';
import 'package:workabroad_hub/core/job_filter.dart';
import 'package:workabroad_hub/core/job_matcher.dart';
import 'package:workabroad_hub/models/job.dart';

String _day(int offset) {
  final d = DateTime.now().add(Duration(days: offset));
  return formatDate(d);
}

Job _job(String id, Map<String, dynamic> extra) => Job(id, {
      'title': 'Cafe Barista',
      'category': 'Cafe',
      'companyName': 'Busan Coffee',
      'location': 'Haeundae-gu, Busan',
      'status': 'active',
      'employmentType': 'Part-time',
      'hourlyWage': 11000,
      'skills': 'customer service, barista',
      'korean': 'Intermediate',
      'english': 'Any',
      'workingDays': 'Saturday, Sunday',
      'workingHours': '10:00 - 16:00',
      'applicationDeadline': _day(10),
      'createdAt': DateTime(2026, 11, 1),
      ...extra,
    });

void main() {
  group('Job model', () {
    test('reads existing schema fields with safe defaults', () {
      final job = Job('a', {'title': 'Server', 'salary': '₩12,000 / hour', 'skills': 'a, b ,, c'});
      expect(job.title, 'Server');
      expect(job.hourlyWage, 12000);
      expect(job.skills, ['a', 'b', 'c']);
      expect(job.vacancies, isNull);
      expect(job.effectiveStatus, 'active');
    });

    test('active job past its deadline is expired and not public', () {
      final job = _job('a', {'applicationDeadline': _day(-2)});
      expect(job.effectiveStatus, 'expired');
      expect(job.isPublic, isFalse);
    });

    test('deadline day itself is still open', () {
      final job = _job('a', {'applicationDeadline': _day(0)});
      expect(job.isPublic, isTrue);
      expect(job.expiresSoon, isTrue);
    });

    test('paused and closed jobs are not public', () {
      expect(_job('a', {'status': 'paused'}).isPublic, isFalse);
      expect(_job('a', {'status': 'closed'}).isPublic, isFalse);
      expect(_job('a', {'status': 'published'}).isPublic, isTrue);
    });
  });

  group('JobFilter', () {
    final jobs = [
      _job('cafe', {}),
      _job('shop', {'title': 'Store Assistant', 'category': 'Retail', 'location': 'Seoul', 'companyName': 'Seoul Mart', 'skills': 'cashier', 'hourlyWage': 12500, 'createdAt': DateTime(2026, 11, 5)}),
      _job('paused', {'status': 'paused'}),
    ];

    test('empty filter returns public jobs, newest first', () {
      final r = const JobFilter().apply(jobs);
      expect(r.map((j) => j.id), ['shop', 'cafe']);
    });

    test('filters by category, location and keyword', () {
      expect(const JobFilter(category: 'Cafe').apply(jobs).map((j) => j.id), ['cafe']);
      expect(const JobFilter(location: 'seoul').apply(jobs).map((j) => j.id), ['shop']);
      expect(const JobFilter(query: 'barista busan').apply(jobs).map((j) => j.id), ['cafe']);
      expect(const JobFilter(query: 'nothing-matches').apply(jobs), isEmpty);
    });

    test('sorts by wage', () {
      expect(const JobFilter(sort: 'wage').apply(jobs).first.id, 'shop');
    });
  });

  group('JobMatcher', () {
    final profile = <String, dynamic>{
      'preferredCategory': 'Cafe',
      'preferredLocation': 'Busan',
      'korean': 'Intermediate',
      'english': 'Fluent',
      'skills': 'Barista, customer service, Excel',
      'availability': 'Flexible',
      'availableDays': ['Saturday', 'Sunday'],
    };

    test('incomplete profile returns no score and lists missing fields', () {
      final r = JobMatcher.match({'korean': 'Beginner'}, _job('a', {}));
      expect(r.score, isNull);
      expect(r.missingFields, containsAll(['Preferred job category', 'Preferred location', 'Skills']));
    });

    test('perfect match scores 100', () {
      final r = JobMatcher.match(profile, _job('a', {}));
      expect(r.score, 100);
      expect(r.reasons.every((x) => x.matched), isTrue);
    });

    test('is deterministic', () {
      final job = _job('a', {'category': 'Retail'});
      expect(JobMatcher.match(profile, job).score, JobMatcher.match(profile, job).score);
    });

    test('wrong category and location lower the score', () {
      final r = JobMatcher.match(profile, _job('a', {'category': 'Retail', 'location': 'Seoul'}));
      // 50 of 100 weighted points are missed (category 30 + location 20).
      expect(r.score, 50);
    });

    test('language below requirement gives partial credit', () {
      final low = Map<String, dynamic>.from(profile)..['korean'] = 'Elementary';
      final r = JobMatcher.match(low, _job('a', {}));
      // Korean one level below → 0.5 × 15 = 7.5 (English is "Any", so skipped).
      // 30 + 20 + 25 + 7.5 + 10 = 92.5 → 93.
      expect(r.score, 93);
    });

    test('criteria the job does not specify are skipped, not penalised', () {
      final r = JobMatcher.match(profile, _job('a', {'skills': '', 'korean': 'Any', 'english': 'Any'}));
      expect(r.score, 100);
    });
  });

  test('language level parsing accepts older free-text values', () {
    expect(JobOptions.levelIndex('Any'), 0);
    expect(JobOptions.levelIndex('None'), 0);
    expect(JobOptions.levelIndex('Basic'), 2);
    expect(JobOptions.levelIndex('TOPIK 4'), 3);
    expect(JobOptions.levelIndex('Fluent'), 5);
  });

  test('formatNumber adds thousands separators', () {
    expect(formatNumber(1000), '1,000');
    expect(formatNumber(11000), '11,000');
    expect(formatNumber(999), '999');
    expect(formatNumber(1234567), '1,234,567');
  });
}
