import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/job.dart';
import '../models/job_application.dart';
import '../services/hub_firebase_service.dart';

/// Live data for the signed-in employer, subscribed once by the portal and
/// shared by every section (dashboard, jobs, applicants, profile).
class EmployerStore extends ChangeNotifier {
  List<Job>? jobs;
  List<JobApplication>? applications;
  Map<String, dynamic> profile = const {};
  bool profileLoaded = false;
  Object? error;

  final _subs = <StreamSubscription<Object?>>[];

  void start() {
    final s = HubFirebaseService.instance;
    _subs.add(s.employerJobs().listen((v) {
      jobs = v;
      notifyListeners();
    }, onError: _onError));
    _subs.add(s.employerApplications().listen((v) {
      applications = v;
      notifyListeners();
      s.markDelivered(v);
    }, onError: _onError));
    _subs.add(s.employerProfile().listen((v) {
      profile = v;
      profileLoaded = true;
      notifyListeners();
    }, onError: _onError));
  }

  void _onError(Object e) {
    debugPrint('Employer data error: $e');
    error = e;
    notifyListeners();
  }

  bool get loading => jobs == null || applications == null;

  String get companyName => (profile['companyName'] ?? '').toString();
  String get logoUrl => (profile['logoUrl'] ?? '').toString();

  int applicantCount(String jobId) => applications?.where((a) => a.jobId == jobId).length ?? 0;

  Job? jobById(String id) {
    for (final j in jobs ?? const <Job>[]) {
      if (j.id == id) return j;
    }
    return null;
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
