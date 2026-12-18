import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/formatters.dart';

enum SocialProvider { google }

/// Google sign-in. The first sign-in creates the `users/{uid}`
/// profile (and `employers/{uid}` for employers) with the account type the
/// person chose; later sign-ins must match that type.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<void> signInWithSocial(SocialProvider provider, {required bool employer}) async {
    final p = GoogleAuthProvider()
      ..addScope('email')
      ..setCustomParameters({'prompt': 'select_account'});

    final UserCredential cred;
    try {
      cred = kIsWeb ? await _auth.signInWithPopup(p) : await _auth.signInWithProvider(p);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
        case 'web-context-cancelled':
        case 'canceled':
          throw const AppException('Sign-in was cancelled.');
        case 'popup-blocked':
          throw const AppException('Your browser blocked the sign-in window. Allow pop-ups for this site and try again.');
        case 'operation-not-allowed':
          throw const AppException('Google sign-in is not enabled for this project yet.');
        case 'account-exists-with-different-credential':
          throw const AppException('An account already exists with this email. Log in with the method you used before.');
        case 'unauthorized-domain':
          throw const AppException('This website address is not authorised for sign-in in Firebase.');
        default:
          rethrow;
      }
    }

    final user = cred.user;
    if (user == null) throw const AppException('Authentication failed. Please try again.');
    final userRef = _db.collection('users').doc(user.uid);
    final existing = await userRef.get();

    if (existing.exists) {
      final role = (existing.data()?['role'] ?? '').toString();
      final isEmployer = role == 'employer';
      final isStudent = role == 'student' || role == 'employee';
      if (employer ? !isEmployer : !isStudent) {
        await _auth.signOut();
        throw AppException(employer
            ? 'This account is not an employer account. Please use Employee login.'
            : 'This account is an employer account. Please use Employer login.');
      }
      return;
    }

    // First sign-in: create the profile with the chosen account type.
    final email = user.email ?? '';
    final name = (user.displayName ?? '').trim().isNotEmpty ? user.displayName!.trim() : email.split('@').first;
    final base = <String, dynamic>{
      'uid': user.uid,
      'name': name,
      'email': email,
      'role': employer ? 'employer' : 'employee',
      'signInMethod': 'google',
      'createdAt': FieldValue.serverTimestamp(),
    };
    try {
      if (employer) {
        final batch = _db.batch()
          ..set(userRef, {...base, 'companyName': name})
          ..set(_db.collection('employers').doc(user.uid), {
            ...base,
            'companyName': name,
            'contactPerson': name,
            'phone': '',
          });
        await batch.commit();
      } else {
        await userRef.set({...base, if ((user.photoURL ?? '').isNotEmpty) 'photoUrl': user.photoURL});
      }
    } catch (e) {
      await _auth.signOut();
      rethrow;
    }
  }
}
