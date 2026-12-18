import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Jobs this browser opened recently (stored on the device only).
class RecentJobs extends ChangeNotifier {
  RecentJobs._();
  static final RecentJobs instance = RecentJobs._();

  static const _key = 'wah_recent_jobs';
  static const _max = 8;

  List<String> ids = const [];

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      ids = p.getStringList(_key) ?? const [];
      notifyListeners();
    } catch (e) {
      debugPrint('Recent jobs not loaded: $e');
    }
  }

  Future<void> add(String jobId) async {
    if (jobId.isEmpty || jobId == 'preview') return;
    ids = [jobId, ...ids.where((id) => id != jobId)].take(_max).toList();
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_key, ids);
    } catch (e) {
      debugPrint('Recent jobs not saved: $e');
    }
  }

  Future<void> clear() async {
    ids = const [];
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}
