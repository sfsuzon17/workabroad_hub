import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/session.dart';
import '../models/job_application.dart';
import 'hub_firebase_service.dart';

/// Live sets of the signed-in student's saved job IDs and applications, shared
/// by every job card so "Saved" and "Applied" are always in sync.
class StudentActivity extends ChangeNotifier {
  StudentActivity._() {
    Session.instance.addListener(_sync);
    _sync();
  }
  static final StudentActivity instance = StudentActivity._();

  Set<String> savedIds = <String>{};
  Map<String, JobApplication> applicationsByJob = <String, JobApplication>{};
  bool loaded = false;

  StreamSubscription<Set<String>>? _savedSub;
  StreamSubscription<List<JobApplication>>? _appsSub;
  String? _uid;

  void _sync() {
    final s = Session.instance;
    final uid = s.isSignedIn && s.isStudent ? s.uid : null;
    if (uid == _uid) return;
    _uid = uid;
    _savedSub?.cancel();
    _appsSub?.cancel();
    savedIds = <String>{};
    applicationsByJob = <String, JobApplication>{};
    loaded = false;
    notifyListeners();
    if (uid == null) return;
    _savedSub = HubFirebaseService.instance.savedJobIds().listen((ids) {
      savedIds = ids;
      loaded = true;
      notifyListeners();
    }, onError: (Object e) => debugPrint('Saved jobs stream error: $e'));
    _appsSub = HubFirebaseService.instance.studentApplications().listen((apps) {
      applicationsByJob = {for (final a in apps) a.jobId: a};
      notifyListeners();
      HubFirebaseService.instance.markDelivered(apps);
    }, onError: (Object e) => debugPrint('Applications stream error: $e'));
  }

  bool isSaved(String jobId) => savedIds.contains(jobId);
  JobApplication? applicationFor(String jobId) => applicationsByJob[jobId];
}
