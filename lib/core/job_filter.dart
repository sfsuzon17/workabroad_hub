import '../models/job.dart';
import 'app_strings_ko.dart';
import 'korea_places.dart';

/// Filters used by Find Jobs. Kept separate from the widget so it can be
/// unit-tested.
class JobFilter {
  const JobFilter({this.query = '', this.location = '', this.category = '', this.employmentType = '', this.sort = 'newest'});

  final String query;
  final String location;
  final String category;
  final String employmentType;

  /// newest | wage | deadline
  final String sort;

  bool get isEmpty => query.isEmpty && location.isEmpty && category.isEmpty && employmentType.isEmpty;

  List<Job> apply(List<Job> jobs) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final loc = location.toLowerCase().trim();
    final place = KoreaPlaces.parse(location);
    final result = jobs.where((j) {
      if (!j.isPublic) return false;
      if (category.isNotEmpty && j.category.toLowerCase() != category.toLowerCase()) return false;
      if (employmentType.isNotEmpty && j.employmentType.toLowerCase() != employmentType.toLowerCase()) return false;
      if (place != null) {
        if (!KoreaPlaces.matches(j.location, place)) return false;
      } else if (loc.isNotEmpty && !j.location.toLowerCase().contains(loc) && !_koreanOf(j.location).contains(loc)) {
        return false;
      }
      final text = '${j.searchText} ${koStrings[j.category] ?? ''} ${koStrings[j.employmentType] ?? ''} ${_koreanOf(j.location)}';
      return words.every(text.contains);
    }).toList();
    switch (sort) {
      case 'wage':
        result.sort((a, b) => (b.hourlyWage ?? 0).compareTo(a.hourlyWage ?? 0));
      case 'deadline':
        result.sort((a, b) => (a.applicationDeadline ?? DateTime(9999)).compareTo(b.applicationDeadline ?? DateTime(9999)));
      default:
        result.sort((a, b) => (b.createdAt ?? DateTime(1970)).compareTo(a.createdAt ?? DateTime(1970)));
    }
    return result;
  }

  /// Korean names of the cities mentioned in [location].
  static String _koreanOf(String location) {
    const cities = ['Busan', 'Seoul', 'Daegu', 'Daejeon', 'Gyeongnam'];
    final lower = location.toLowerCase();
    return cities.where((c) => lower.contains(c.toLowerCase())).map((c) => koStrings[c] ?? '').join(' ');
  }
}
