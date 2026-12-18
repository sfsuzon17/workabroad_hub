import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/formatters.dart';
import '../core/session.dart';

/// "Contact us" support: a two-way chat for signed-in users
/// (`supportThreads/{uid}` + `messages`) and a simple form for visitors
/// (`contactMessages`). The site owner answers both in the Admin panel.
class SupportService {
  SupportService._();
  static final SupportService instance = SupportService._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get threads => _db.collection('supportThreads');
  CollectionReference<Map<String, dynamic>> get contactForms => _db.collection('contactMessages');
  DocumentReference<Map<String, dynamic>> get siteConfig => _db.collection('config').doc('site');

  // --------------------------------------------------------------- Threads

  Stream<Map<String, dynamic>?> thread(String uid) => threads.doc(uid).snapshots().map((d) => d.data());

  Stream<List<Map<String, dynamic>>> threadMessages(String uid) => threads
      .doc(uid)
      .collection('messages')
      .orderBy('createdAt')
      .limitToLast(300)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id, 'pending': d.metadata.hasPendingWrites}).toList());

  /// Sends a message in the support chat of [threadUid]. The user writes in
  /// their own thread; the site owner can write in any thread.
  Future<void> send(String threadUid, String text, {required bool fromOwner}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw const AppException('Please log in to continue.');
    final body = text.trim();
    if (body.isEmpty) return;
    if (body.length > 2000) throw const AppException('Messages can be up to 2,000 characters.');
    final ref = threads.doc(threadUid);
    if (!fromOwner) {
      final s = Session.instance;
      final exists = (await ref.get()).exists;
      final info = {
        'uid': user.uid,
        'name': s.displayName,
        'email': user.email ?? '',
        'role': s.role,
      };
      if (!exists) {
        await ref.set({...info, 'status': 'open', 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await ref.update({'name': info['name'], 'email': info['email'], 'status': 'open'});
      }
    }
    await ref.collection('messages').add({
      'senderId': user.uid,
      'fromOwner': fromOwner,
      'text': body,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ref.update({
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageText': body.length > 120 ? '${body.substring(0, 120)}…' : body,
      'lastMessageBy': fromOwner ? 'owner' : 'user',
      fromOwner ? 'ownerReadAt' : 'userReadAt': FieldValue.serverTimestamp(),
    });
    if (fromOwner) {
      try {
        await _db.collection('users').doc(threadUid).collection('notifications').add({
          'title': 'Reply from WorkAbroad Hub',
          'body': body.length > 80 ? '${body.substring(0, 80)}…' : body,
          'type': 'support_reply',
          'senderId': user.uid,
          'relatedId': threadUid,
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Support notification not created: $e');
      }
    }
  }

  Future<void> markRead(String threadUid, {required bool asOwner}) async {
    try {
      await threads.doc(threadUid).update({asOwner ? 'ownerReadAt' : 'userReadAt': FieldValue.serverTimestamp()});
    } catch (_) {
      // The thread may not exist yet.
    }
  }

  /// All support threads, newest activity first (owner only).
  Stream<List<Map<String, dynamic>>> allThreads() => threads.snapshots().map((s) {
        final list = s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
        list.sort((a, b) => (parseDate(b['lastMessageAt']) ?? DateTime(1970)).compareTo(parseDate(a['lastMessageAt']) ?? DateTime(1970)));
        return list;
      });

  Future<void> setThreadStatus(String threadUid, String status) => threads.doc(threadUid).update({'status': status});

  static bool unreadFor(Map<String, dynamic>? t, {required bool owner}) {
    if (t == null) return false;
    final last = parseDate(t['lastMessageAt']);
    if (last == null) return false;
    final by = (t['lastMessageBy'] ?? '').toString();
    if (owner ? by == 'owner' : by == 'user') return false;
    final read = parseDate(t[owner ? 'ownerReadAt' : 'userReadAt']);
    return read == null || read.isBefore(last);
  }

  // ----------------------------------------------------------- Visitor form

  Future<void> submitContactForm({required String name, required String email, required String message}) async {
    await contactForms.add({
      'name': name.trim(),
      'email': email.trim(),
      'message': message.trim(),
      'status': 'new',
      'uid': FirebaseAuth.instance.currentUser?.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<Map<String, dynamic>>> contactMessages() => contactForms.snapshots().map((s) {
        final list = s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
        list.sort((a, b) => (parseDate(b['createdAt']) ?? DateTime(1970)).compareTo(parseDate(a['createdAt']) ?? DateTime(1970)));
        return list;
      });

  Future<void> setContactStatus(String id, String status) => contactForms.doc(id).update({'status': status});

  Future<void> deleteContactMessage(String id) => contactForms.doc(id).delete();

  // ------------------------------------------------------- Site contact info

  /// Public contact details shown on the About page (edited in the Admin panel).
  Stream<Map<String, dynamic>> siteInfo() => siteConfig.snapshots().map((d) => d.data() ?? const <String, dynamic>{});

  Future<void> saveSiteInfo(Map<String, dynamic> data) =>
      siteConfig.set({...data, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
}
