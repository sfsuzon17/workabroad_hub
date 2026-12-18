import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Live view of the signed-in user and their `users/{uid}` profile.
///
/// The profile is streamed (not fetched once), so a profile written just after
/// sign-up, a new photo or a new name appears everywhere immediately.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  User? user;
  Map<String, dynamic>? profile;

  /// True until the auth state and (if signed in) the profile are known.
  bool loading = true;

  /// The profile document is missing or could not be read.
  bool profileUnavailable = false;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSub;
  Timer? _missingTimer;

  /// Job the visitor wanted to apply to before logging in. The signed-in
  /// homepage reopens it once.
  String? pendingJobId;

  /// Job opened from a shared link (`?job=ID`). The homepage opens it once.
  String? deepLinkJobId;

  /// The signed-in user is listed in `owners/{uid}` (site owner analytics).
  bool isOwner = false;

  void start() {
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen(_onAuth);
  }

  void _onAuth(User? next) {
    _profileSub?.cancel();
    _missingTimer?.cancel();
    user = next;
    profile = null;
    profileUnavailable = false;
    isOwner = false;
    if (next == null) {
      loading = false;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _checkOwner(next.uid);
    _profileSub = FirebaseFirestore.instance.collection('users').doc(next.uid).snapshots().listen((snap) {
      if (snap.exists) {
        _missingTimer?.cancel();
        profile = snap.data();
        loading = false;
        profileUnavailable = false;
        notifyListeners();
      } else {
        // Registration writes the profile right after the account is created,
        // so allow a few seconds before treating it as missing.
        _missingTimer?.cancel();
        _missingTimer = Timer(const Duration(seconds: 8), () {
          loading = false;
          profileUnavailable = true;
          notifyListeners();
        });
      }
    }, onError: (Object e) {
      debugPrint('Profile stream error: $e');
      loading = false;
      profileUnavailable = true;
      notifyListeners();
    });
  }

  Future<void> _checkOwner(String uid) async {
    try {
      final owner = (await FirebaseFirestore.instance.collection('owners').doc(uid).get()).exists;
      if (user?.uid == uid && owner != isOwner) {
        isOwner = owner;
        notifyListeners();
      }
    } catch (_) {
      // Not an owner (or rules not deployed yet).
    }
  }

  String get uid => user?.uid ?? '';
  String get role => (profile?['role'] ?? '').toString();
  bool get isSignedIn => user != null;
  bool get isStudent => role == 'student' || role == 'employee';
  bool get isEmployer => role == 'employer';

  String get displayName {
    final name = (profile?['name'] ?? '').toString().trim();
    if (name.isNotEmpty) return name;
    final dn = user?.displayName?.trim() ?? '';
    if (dn.isNotEmpty) return dn;
    return user?.email?.split('@').first ?? '';
  }

  String get photoUrl => (profile?['photoUrl'] ?? '').toString();

  Future<void> signOut() async {
    pendingJobId = null;
    await FirebaseAuth.instance.signOut();
  }
}
