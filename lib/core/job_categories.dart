import 'package:flutter/material.dart';

/// The six job categories used across the platform. Do not add more without
/// the project owner's approval.
class JobCategory {
  const JobCategory(this.id, this.icon);

  /// Stored in Firestore (`jobs.category`, `users.preferredCategory`) and used
  /// as the English label / translation key.
  final String id;
  final IconData icon;

  static const all = <JobCategory>[
    JobCategory('Restaurant', Icons.restaurant_outlined),
    JobCategory('Cafe', Icons.coffee_outlined),
    JobCategory('Retail', Icons.storefront_outlined),
    JobCategory('Warehouse', Icons.inventory_2_outlined),
    JobCategory('Office', Icons.laptop_mac_outlined),
    JobCategory('Campus', Icons.school_outlined),
  ];

  static List<String> get ids => all.map((c) => c.id).toList();

  static IconData iconFor(String id) =>
      all.firstWhere((c) => c.id.toLowerCase() == id.toLowerCase(), orElse: () => const JobCategory('', Icons.work_outline)).icon;
}

/// Shared option lists. Values are stored in English and translated on screen.
class JobOptions {
  JobOptions._();

  static const languageLevels = <String>['Beginner', 'Elementary', 'Intermediate', 'Advanced', 'Fluent'];
  static const requirementLevels = <String>['Any', ...languageLevels];
  static const employmentTypes = <String>['Part-time', 'Full-time', 'Temporary', 'Internship', 'Contract'];
  static const regions = <String>['Busan', 'Seoul', 'Daegu', 'Daejeon', 'Gyeongnam', 'Other'];
  static const availability = <String>['Flexible', 'Morning', 'Afternoon', 'Evening', 'Night'];
  static const weekdays = <String>['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const applicationStatuses = <String>['Pending', 'Under Review', 'Shortlisted', 'Accepted', 'Rejected'];
  static const jobStatuses = <String>['active', 'paused', 'closed', 'expired'];

  /// Index of a language level, accepting older free-text values such as
  /// "None", "Basic" or "Native". Returns 0 for "Any"/unknown requirements.
  static int levelIndex(String value) {
    final v = value.trim().toLowerCase();
    if (v.isEmpty || v == 'any' || v == 'none' || v == 'not required') return 0;
    if (v.contains('native') || v.contains('fluent') || v.contains('business')) return 5;
    if (v.contains('advanced') || v.contains('topik 5') || v.contains('topik 6')) return 4;
    if (v.contains('intermediate') || v.contains('topik 3') || v.contains('topik 4')) return 3;
    if (v.contains('elementary') || v.contains('basic') || v.contains('topik 2')) return 2;
    if (v.contains('beginner') || v.contains('topik 1')) return 1;
    return 0;
  }
}
