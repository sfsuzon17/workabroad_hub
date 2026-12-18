import 'dart:async';

import 'package:flutter/foundation.dart';

import 'hub_firebase_service.dart';

/// Live set of employer IDs the site owner has verified. Job cards and
/// details show a "Verified employer" badge for these.
class VerifiedEmployers extends ChangeNotifier {
  VerifiedEmployers._();
  static final VerifiedEmployers instance = VerifiedEmployers._();

  Set<String> ids = const {};
  StreamSubscription<Set<String>>? _sub;

  void start() {
    _sub ??= HubFirebaseService.instance.verifiedEmployerIds().listen((v) {
      ids = v;
      notifyListeners();
    }, onError: (Object e) => debugPrint('Verified employers stream error: $e'));
  }

  bool isVerified(String employerId) => employerId.isNotEmpty && ids.contains(employerId);
}
