import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../core/formatters.dart';
import '../core/image_data.dart';
import '../core/work_rules.dart';
import '../models/job.dart';
import '../models/job_application.dart';

/// Firebase data layer shared by the public site, student portal and employer
/// portal. Collection and field names match the existing schema
/// (users, employers, jobs, applications, users/{uid}/savedJobs,
/// users/{uid}/notifications).
///
/// Lists are sorted on the client so no composite Firestore indexes are
/// required.
class HubFirebaseService {
  HubFirebaseService._();
  static final HubFirebaseService instance = HubFirebaseService._();

  FirebaseFirestore get db => FirebaseFirestore.instance;
  FirebaseAuth get auth => FirebaseAuth.instance;
  FirebaseStorage get storage => FirebaseStorage.instance;

  User get requireUser {
    final user = auth.currentUser;
    if (user == null) throw const AppException('Please log in to continue.');
    return user;
  }

  CollectionReference<Map<String, dynamic>> get jobs => db.collection('jobs');
  CollectionReference<Map<String, dynamic>> get applications => db.collection('applications');
  DocumentReference<Map<String, dynamic>> userDoc(String uid) => db.collection('users').doc(uid);
  DocumentReference<Map<String, dynamic>> employerDoc(String uid) => db.collection('employers').doc(uid);

  // ---------------------------------------------------------------- Jobs

  /// Publicly visible jobs (active and not past their deadline), newest first.
  Stream<List<Job>> publicJobs() => jobs.where('status', isEqualTo: 'active').snapshots().map((snap) {
        final list = snap.docs.map(Job.fromDoc).where((j) => j.isPublic).toList();
        list.sort(_newestJobFirst);
        return list;
      });

  /// All jobs owned by the signed-in employer, newest first.
  Stream<List<Job>> employerJobs() =>
      jobs.where('employerId', isEqualTo: requireUser.uid).snapshots().map((snap) {
        final list = snap.docs.map(Job.fromDoc).toList();
        list.sort(_newestJobFirst);
        return list;
      });

  Stream<Job?> jobStream(String jobId) =>
      jobs.doc(jobId).snapshots().map((d) => d.exists ? Job.fromDoc(d) : null);

  Future<Job?> getJob(String jobId) async {
    final d = await jobs.doc(jobId).get();
    return d.exists ? Job.fromDoc(d) : null;
  }

  /// Up to [limit] other open jobs in the same category.
  Future<List<Job>> similarJobs(Job job, {int limit = 3}) async {
    if (job.category.isEmpty) return const [];
    final snap = await jobs.where('status', isEqualTo: 'active').where('category', isEqualTo: job.category).limit(12).get();
    final list = snap.docs.map(Job.fromDoc).where((j) => j.id != job.id && j.isPublic).toList()..sort(_newestJobFirst);
    return list.take(limit).toList();
  }

  /// Saves a report about a suspicious or illegal listing for the site owner.
  Future<void> reportJob(Job job, String reason, String details) async {
    final user = requireUser;
    await db.collection('reports').add({
      'jobId': job.id,
      'jobTitle': job.title,
      'employerId': job.employerId,
      'reporterId': user.uid,
      'reason': reason,
      'details': details.trim(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static int _newestJobFirst(Job a, Job b) =>
      (b.createdAt ?? DateTime(1970)).compareTo(a.createdAt ?? DateTime(1970));

  Future<String> createJob(Map<String, dynamic> data) async {
    final user = requireUser;
    final role = (await userDoc(user.uid).get()).data()?['role'];
    if (role != 'employer') throw const AppException('Only employer accounts can publish jobs.');
    final employer = (await employerDoc(user.uid).get()).data() ?? const <String, dynamic>{};
    final ref = jobs.doc();
    final companyName = (data['companyName'] ?? '').toString().trim();
    await ref.set({
      ...data,
      'companyName': companyName.isNotEmpty ? companyName : (employer['companyName'] ?? ''),
      'companyLogoUrl': employer['logoUrl'] ?? '',
      'employerId': user.uid,
      'employerEmail': user.email,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _notifySafely(user.uid, 'Job published', '${data['title'] ?? ''}',
        type: 'job_published', relatedId: ref.id, extra: {'jobTitle': data['title'] ?? ''});
    return ref.id;
  }

  Future<void> updateJob(String jobId, Map<String, dynamic> changes) async {
    final user = requireUser;
    final snap = await jobs.doc(jobId).get();
    if (!snap.exists) throw const AppException('The requested item could not be found.');
    if (snap.data()?['employerId'] != user.uid) throw const AppException('You do not own this job.');
    final payload = Map<String, dynamic>.from(changes)
      ..remove('employerId')
      ..remove('createdAt');
    // Rules only allow these statuses on update; keep the current one if the
    // caller did not change it.
    payload['status'] = (payload['status'] ?? snap.data()?['status'] ?? 'active').toString();
    if (payload['status'] == 'published') payload['status'] = 'active';
    payload['updatedAt'] = FieldValue.serverTimestamp();
    await jobs.doc(jobId).update(payload);
  }

  Future<void> setJobStatus(String jobId, String status) => updateJob(jobId, {'status': status});

  Future<void> deleteJob(String jobId) async {
    final user = requireUser;
    final snap = await jobs.doc(jobId).get();
    if (snap.data()?['employerId'] != user.uid) throw const AppException('You do not own this job.');
    await jobs.doc(jobId).delete();
  }

  // -------------------------------------------------------- Applications

  String applicationId(String studentId, String jobId) => '${studentId}_$jobId';

  Stream<List<JobApplication>> studentApplications() =>
      applications.where('studentId', isEqualTo: requireUser.uid).snapshots().map(_sortApplications);

  Stream<List<JobApplication>> employerApplications() =>
      applications.where('employerId', isEqualTo: requireUser.uid).snapshots().map(_sortApplications);

  static List<JobApplication> _sortApplications(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs.map(JobApplication.fromDoc).toList();
    list.sort((a, b) => (b.appliedAt ?? DateTime(1970)).compareTo(a.appliedAt ?? DateTime(1970)));
    return list;
  }

  /// Applies the signed-in student to [job]. The document ID is
  /// `{studentUid}_{jobId}`, and the security rules only allow *creating* it,
  /// so a second application for the same job is rejected by Firestore too.
  Future<void> applyToJob(Job job, {List<String> answers = const []}) async {
    final user = requireUser;
    final profile = (await userDoc(user.uid).get()).data() ?? const <String, dynamic>{};
    final role = profile['role'];
    if (role != 'employee' && role != 'student') {
      throw const AppException('Only student accounts can apply for jobs.');
    }
    if (job.employerId.isEmpty) throw const AppException('This job listing is missing its employer information.');
    if (!job.isPublic) throw const AppException('This job is no longer accepting applications.');

    final existing = await applications
        .where('studentId', isEqualTo: user.uid)
        .where('jobId', isEqualTo: job.id)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) throw const AppException('You have already applied for this job.');

    String p(String k) => (profile[k] ?? '').toString();
    final name = p('name').isNotEmpty ? p('name') : (user.displayName ?? '');
    final ref = applications.doc(applicationId(user.uid, job.id));
    try {
      await ref.set({
        'id': ref.id,
        'jobId': job.id,
        'jobTitle': job.title,
        'companyName': job.companyName,
        'location': job.location,
        'salary': job.salaryText,
        'hourlyWage': job.hourlyWage,
        'category': job.category,
        'studentId': user.uid,
        'studentUid': user.uid,
        'studentEmail': user.email,
        'studentName': name,
        'studentPhone': p('phone'),
        'studentUniversity': p('university'),
        'studentMajor': p('major'),
        'studentSkills': p('skills'),
        'studentKorean': p('korean'),
        'studentEnglish': p('english'),
        'studentExperience': p('experience'),
        'studentAvailability': p('availability'),
        'studentPhotoUrl': p('photoUrl'),
        'resumeUrl': p('resumeUrl'),
        'profileCompleteness': profileCompleteness(profile, includeResume: kStorageEnabled),
        'answers': [
          for (var i = 0; i < job.questions.length; i++)
            {'q': job.questions[i], 'a': i < answers.length ? answers[i].trim() : ''},
        ],
        'employerId': job.employerId,
        'status': 'Pending',
        'appliedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const AppException('You have already applied for this job, or it is no longer open.');
      }
      rethrow;
    }
    await _notifySafely(job.employerId, 'New application received', '$name • ${job.title}',
        type: 'new_application', relatedId: ref.id, extra: {'jobTitle': job.title, 'actorName': name});
  }

  /// Changes an application's status (employer only). When an applicant is
  /// accepted and every vacancy is filled, the job is closed automatically.
  /// Returns true when that happened.
  Future<bool> updateApplicationStatus(String applicationId, String status) async {
    const allowed = {'Pending', 'Under Review', 'Shortlisted', 'Accepted', 'Rejected'};
    if (!allowed.contains(status)) throw const AppException('Unsupported application status.');
    final user = requireUser;
    final ref = applications.doc(applicationId);
    final data = (await ref.get()).data();
    if (data == null || data['employerId'] != user.uid) {
      throw const AppException('You are not authorized to update this application.');
    }
    if (data['status'] == 'Withdrawn') throw const AppException('The applicant withdrew this application.');
    await ref.update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});
    final studentId = (data['studentId'] ?? data['studentUid'] ?? '').toString();
    if (studentId.isNotEmpty) {
      await _notifySafely(studentId, 'Application status updated', '${data['jobTitle'] ?? ''}: $status',
          type: 'application_status', relatedId: applicationId, extra: {'jobTitle': data['jobTitle'] ?? '', 'status': status});
    }
    if (status != 'Accepted') return false;
    return _closeJobIfFilled((data['jobId'] ?? '').toString());
  }

  Future<bool> _closeJobIfFilled(String jobId) async {
    if (jobId.isEmpty) return false;
    try {
      final job = await getJob(jobId);
      if (job == null || job.status != 'active') return false;
      final apps = await applications
          .where('employerId', isEqualTo: requireUser.uid)
          .where('jobId', isEqualTo: jobId)
          .get();
      final accepted = apps.docs.where((d) => d.data()['status'] == 'Accepted').length;
      if (accepted < (job.vacancies ?? 1)) return false;
      await updateJob(jobId, {'status': 'closed', 'closedReason': 'filled'});
      return true;
    } catch (e) {
      debugPrint('Auto-close check failed: $e');
      return false;
    }
  }

  /// Student withdraws their own application.
  Future<void> withdrawApplication(JobApplication app) async {
    final user = requireUser;
    if (app.studentId != user.uid) throw const AppException('You are not authorized to update this application.');
    if (!app.canWithdraw) throw const AppException('This application can no longer be withdrawn.');
    await applications.doc(app.id).update({'status': 'Withdrawn', 'updatedAt': FieldValue.serverTimestamp()});
    await _notifySafely(app.employerId, 'Application withdrawn', app.jobTitle,
        type: 'application_withdrawn', relatedId: app.id, extra: {'jobTitle': app.jobTitle, 'actorName': app.studentName});
  }

  /// Employer arranges (or with [at] = null cancels) an interview. Pending or
  /// under-review applicants are moved to Shortlisted.
  Future<void> setInterview(JobApplication app, {DateTime? at, String mode = 'In person', String place = '', String note = ''}) async {
    final user = requireUser;
    if (app.employerId != user.uid) throw const AppException('You are not authorized to update this application.');
    final update = <String, dynamic>{'updatedAt': FieldValue.serverTimestamp()};
    if (at == null) {
      update['interview'] = FieldValue.delete();
    } else {
      update['interview'] = {'at': Timestamp.fromDate(at), 'mode': mode, 'place': place.trim(), 'note': note.trim()};
      if (app.status == 'Pending' || app.status == 'Under Review') update['status'] = 'Shortlisted';
    }
    await applications.doc(app.id).update(update);
    await _notifySafely(app.studentId, at == null ? 'Interview cancelled' : 'Interview scheduled', app.jobTitle,
        type: 'interview',
        relatedId: app.id,
        extra: {'jobTitle': app.jobTitle, 'interviewAt': at == null ? null : Timestamp.fromDate(at), 'cancelled': at == null});
  }

  // ----------------------------------------------------------------- Chat

  CollectionReference<Map<String, dynamic>> _messages(String applicationId) =>
      applications.doc(applicationId).collection('messages');

  /// Chat messages, oldest first. `pending` is true while a message is still
  /// being sent from this device.
  Stream<List<Map<String, dynamic>>> messages(String applicationId) => _messages(applicationId)
      .orderBy('createdAt')
      .limitToLast(300)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map((d) => {...d.data(), 'id': d.id, 'pending': d.metadata.hasPendingWrites}).toList());

  /// Live single application (used by the chat for read/delivered markers).
  Stream<JobApplication?> applicationStream(String applicationId) =>
      applications.doc(applicationId).snapshots().map((d) => d.exists ? JobApplication.fromDoc(d) : null);

  /// Hides a message for the signed-in user only.
  Future<void> deleteMessageForMe(String applicationId, String messageId) =>
      _messages(applicationId).doc(messageId).update({'deletedFor': FieldValue.arrayUnion([requireUser.uid])});

  /// Removes the text of the sender's own message for both people. When it
  /// was the latest message, the conversation preview is updated too.
  Future<void> deleteMessageForEveryone(JobApplication app, String messageId, {required bool wasLast}) async {
    await _messages(app.id).doc(messageId).update({
      'deletedForEveryone': true,
      'text': '',
      'deletedAt': FieldValue.serverTimestamp(),
    });
    if (wasLast) {
      try {
        await applications.doc(app.id).update({'lastMessageText': '🚫'});
      } catch (e) {
        debugPrint('Preview not updated: $e');
      }
    }
  }

  /// Marks incoming messages on these applications as delivered to this
  /// device (shown to the sender as two grey ticks).
  final Set<String> _deliveryInFlight = {};
  Future<void> markDelivered(Iterable<JobApplication> apps) async {
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    for (final app in apps) {
      if (!app.needsDeliveryMarkFor(uid) || _deliveryInFlight.contains(app.id)) continue;
      _deliveryInFlight.add(app.id);
      try {
        await applications.doc(app.id).update({
          uid == app.studentId ? 'studentDeliveredAt' : 'employerDeliveredAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Delivery mark failed: $e');
      } finally {
        _deliveryInFlight.remove(app.id);
      }
    }
  }

  /// Sends a chat message on an application. Both the student and the
  /// employer of the application may write.
  Future<void> sendMessage(JobApplication app, String text) async {
    final user = requireUser;
    final body = text.trim();
    if (body.isEmpty) return;
    if (body.length > 2000) throw const AppException('Messages can be up to 2,000 characters.');
    final fromStudent = user.uid == app.studentId;
    if (!fromStudent && user.uid != app.employerId) throw const AppException('You are not part of this conversation.');
    if (app.isWithdrawn) throw const AppException('The applicant withdrew this application.');
    await _messages(app.id).add({
      'senderId': user.uid,
      'senderRole': fromStudent ? 'student' : 'employer',
      'text': body,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await applications.doc(app.id).update({
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageBy': user.uid,
      'lastMessageText': body.length > 120 ? '${body.substring(0, 120)}…' : body,
      fromStudent ? 'studentReadAt' : 'employerReadAt': FieldValue.serverTimestamp(),
    });
    // Messages are shown on the Messages page with their own unread badge,
    // so no notification is created for them.
  }

  /// Marks the conversation as read for the signed-in party.
  Future<void> markChatRead(JobApplication app, {bool force = false}) async {
    final uid = requireUser.uid;
    if (!force && !app.hasUnreadFor(uid)) return;
    try {
      final student = uid == app.studentId;
      await applications.doc(app.id).update({
        student ? 'studentReadAt' : 'employerReadAt': FieldValue.serverTimestamp(),
        student ? 'studentDeliveredAt' : 'employerDeliveredAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Could not mark chat read: $e');
    }
  }

  // --------------------------------------------- Employer applicant tools

  /// Private star rating and tags the employer gives applicants.
  Stream<Map<String, Map<String, dynamic>>> applicantMeta() =>
      employerDoc(requireUser.uid).collection('applicantMeta').snapshots().map((s) => {for (final d in s.docs) d.id: d.data()});

  Future<void> setApplicantMeta(String applicationId, {int? stars, List<String>? tags}) {
    return employerDoc(requireUser.uid).collection('applicantMeta').doc(applicationId).set({
      'stars': ?stars,
      'tags': ?tags,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Saves the employer's own accept/reject/shortlist message templates.
  Future<void> saveTemplate(String status, String text) => employerDoc(requireUser.uid).update({
        'templates.$status': text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Sets a new deadline and makes a closed or expired job active again.
  Future<void> repostJob(String jobId, DateTime deadline) => updateJob(jobId, {
        'applicationDeadline': formatDate(deadline),
        'status': 'active',
      });

  // ---------------------------------------------------------- Saved jobs

  Stream<List<Map<String, dynamic>>> savedJobDocs() =>
      userDoc(requireUser.uid).collection('savedJobs').snapshots().map((snap) {
        final list = snap.docs.map((d) => {...d.data(), 'jobId': d.id}).toList();
        list.sort((a, b) => (parseDate(b['savedAt']) ?? DateTime(1970)).compareTo(parseDate(a['savedAt']) ?? DateTime(1970)));
        return list;
      });

  Stream<Set<String>> savedJobIds() => userDoc(requireUser.uid)
      .collection('savedJobs')
      .snapshots()
      .map((snap) => snap.docs.map((d) => d.id).toSet());

  Future<void> setSaved(Job job, bool save) async {
    final user = requireUser;
    final ref = userDoc(user.uid).collection('savedJobs').doc(job.id);
    if (save) {
      if (!job.isPublic) throw const AppException('This job is no longer accepting applications.');
      await ref.set({
        'jobId': job.id,
        'title': job.title,
        'companyName': job.companyName,
        'location': job.location,
        'salary': job.salaryText,
        'hourlyWage': job.hourlyWage,
        'category': job.category,
        'savedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }

  Future<void> removeSaved(String jobId) => userDoc(requireUser.uid).collection('savedJobs').doc(jobId).delete();

  // ------------------------------------------- Private student tools

  /// The student's private notes per application (not visible to employers).
  Stream<Map<String, String>> applicationNotes() => userDoc(requireUser.uid)
      .collection('appNotes')
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: (d.data()['text'] ?? '').toString()});

  Future<void> saveApplicationNote(String applicationId, String text) {
    final ref = userDoc(requireUser.uid).collection('appNotes').doc(applicationId);
    if (text.trim().isEmpty) return ref.delete();
    return ref.set({'text': text.trim(), 'updatedAt': FieldValue.serverTimestamp()});
  }

  /// Logged work shifts, newest first.
  Stream<List<Map<String, dynamic>>> shifts() => userDoc(requireUser.uid).collection('shifts').snapshots().map((s) {
        final list = s.docs.map((d) => {...d.data(), 'id': d.id}).toList();
        list.sort((a, b) => (parseDate(b['date']) ?? DateTime(1970)).compareTo(parseDate(a['date']) ?? DateTime(1970)));
        return list;
      });

  Future<void> addShift({required DateTime date, required double hours, required int wage, required String workplace, String note = ''}) {
    if (hours <= 0 || hours > 24) throw const AppException('Enter between 0.5 and 24 hours.');
    return userDoc(requireUser.uid).collection('shifts').add({
      'date': formatDate(date),
      'hours': hours,
      'wage': wage,
      'workplace': workplace.trim(),
      'note': note.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteShift(String id) => userDoc(requireUser.uid).collection('shifts').doc(id).delete();

  // ------------------------------------------------------------- Profiles

  Stream<Map<String, dynamic>> employerProfile() =>
      employerDoc(requireUser.uid).snapshots().map((d) => d.data() ?? const <String, dynamic>{});

  Future<void> saveStudentProfile(Map<String, dynamic> data) async {
    final user = requireUser;
    final payload = Map<String, dynamic>.from(data)
      ..remove('role')
      ..remove('uid');
    await userDoc(user.uid).set({
      ...payload,
      'uid': user.uid,
      'email': user.email,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final name = (data['name'] ?? '').toString().trim();
    if (name.isNotEmpty && name != user.displayName) {
      try {
        await user.updateDisplayName(name);
      } catch (e) {
        debugPrint('Display name not updated: $e');
      }
    }
  }

  /// Saves the company profile and copies the name/logo onto the employer's
  /// jobs so public job cards stay current.
  Future<void> saveEmployerProfile(Map<String, dynamic> data) async {
    final user = requireUser;
    final payload = Map<String, dynamic>.from(data)
      ..remove('uid')
      ..remove('role');
    await employerDoc(user.uid).set({
      ...payload,
      'uid': user.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final companyName = (data['companyName'] ?? '').toString();
    await userDoc(user.uid).set({
      'companyName': companyName,
      'name': companyName,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final owned = await jobs.where('employerId', isEqualTo: user.uid).get();
    if (owned.docs.isEmpty) return;
    final batch = db.batch();
    for (final doc in owned.docs) {
      final status = (doc.data()['status'] ?? 'active').toString();
      batch.update(doc.reference, {
        'companyName': companyName,
        'companyLogoUrl': (data['logoUrl'] ?? '').toString(),
        'status': status == 'published' ? 'active' : status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  // -------------------------------------------------------------- Uploads

  static String _safeName(String name) => name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  /// Clears the profile photo. A file in Firebase Storage (Blaze plan only)
  /// is deleted too; photos saved inside Firestore need no clean-up.
  Future<void> removeProfilePhoto(String currentUrl) async {
    await saveStudentProfile({'photoUrl': ''});
    if (kStorageEnabled && currentUrl.startsWith('https://firebasestorage.')) {
      try {
        await storage.refFromURL(currentUrl).delete();
      } catch (e) {
        debugPrint('Old photo file not deleted: $e');
      }
    }
  }

  Future<String> uploadResume(Uint8List bytes, String fileName) async {
    final user = requireUser;
    if (!kStorageEnabled) throw const AppException('Résumé upload is not available yet.');
    if (bytes.length > 10 * 1024 * 1024) throw const AppException('The file is too large. The maximum size is 10 MB.');
    final ref = storage.ref('resumes/${user.uid}/${DateTime.now().millisecondsSinceEpoch}_${_safeName(fileName)}');
    return _upload(ref, bytes, 'application/pdf');
  }

  /// Returns a URL for a profile photo or company logo. Without Firebase
  /// Storage (free plan) the image is shrunk and returned as a data URL that
  /// is saved in Firestore like any other URL.
  Future<String> uploadUserImage(Uint8List bytes, String fileName, {required bool employerLogo}) async {
    final user = requireUser;
    if (!kStorageEnabled) {
      if (bytes.length > 15 * 1024 * 1024) throw const AppException('The image is too large. The maximum size is 5 MB.');
      return encodeImageDataUrl(bytes, maxSide: employerLogo ? 128 : 160);
    }
    if (bytes.length > 5 * 1024 * 1024) throw const AppException('The image is too large. The maximum size is 5 MB.');
    final folder = employerLogo ? 'employers/${user.uid}/logo' : 'users/${user.uid}/profile';
    final safe = _safeName(fileName);
    final ref = storage.ref('$folder/${DateTime.now().millisecondsSinceEpoch}_$safe');
    return _upload(ref, bytes, _imageType(safe));
  }

  /// Uploads with a time limit. Without one, an upload to a project where
  /// Firebase Storage is not set up keeps retrying for minutes and the screen
  /// only shows "uploading".
  Future<String> _upload(Reference ref, Uint8List bytes, String contentType) async {
    final task = ref.putData(bytes, SettableMetadata(contentType: contentType));
    try {
      await task.timeout(const Duration(seconds: 45));
      return await ref.getDownloadURL().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      try {
        await task.cancel();
      } catch (_) {
        // The task may already have finished or failed.
      }
      throw const AppException('Upload failed. Firebase Storage may not be set up for this project yet.');
    } on FirebaseException catch (e) {
      if (e.code == 'unauthorized' || e.code == 'bucket-not-found' || e.code == 'project-not-found' || e.code == 'unknown') {
        throw const AppException('Upload failed. Firebase Storage may not be set up for this project yet.');
      }
      rethrow;
    }
  }

  static String _imageType(String name) {
    final ext = name.toLowerCase().split('.').last;
    if (ext == 'png') return 'image/png';
    if (ext == 'webp') return 'image/webp';
    return 'image/jpeg';
  }

  // -------------------------------------------------------- Notifications

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> notifications() => userDoc(requireUser.uid)
      .collection('notifications')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs);

  Future<void> addNotification(String uid, String title, String body,
      {String type = 'general', String? relatedId, Map<String, dynamic> extra = const {}}) async {
    await userDoc(uid).collection('notifications').add({
      ...extra,
      'title': title,
      'body': body,
      'type': type,
      'senderId': auth.currentUser?.uid,
      'relatedId': relatedId,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// A failed notification must not turn a successful action into an error.
  Future<void> _notifySafely(String uid, String title, String body,
      {required String type, String? relatedId, Map<String, dynamic> extra = const {}}) async {
    try {
      await addNotification(uid, title, body, type: type, relatedId: relatedId, extra: extra);
    } catch (e) {
      debugPrint('Notification not created: $e');
    }
  }

  Future<void> markNotificationRead(String id) =>
      userDoc(requireUser.uid).collection('notifications').doc(id).update({'read': true});

  Future<void> markAllNotificationsRead() async {
    final ref = userDoc(requireUser.uid).collection('notifications');
    final snap = await ref.where('read', isEqualTo: false).get();
    if (snap.docs.isEmpty) return;
    final batch = db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  // ------------------------------------------------- Owner and trust

  /// IDs of employers the site owner has verified (public).
  Stream<Set<String>> verifiedEmployerIds() =>
      db.collection('verifiedEmployers').snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  /// True when the signed-in user is listed in `owners/{uid}` (set by hand in
  /// the Firebase console).
  Future<bool> isOwner() async {
    final user = auth.currentUser;
    if (user == null) return false;
    try {
      return (await db.collection('owners').doc(user.uid).get()).exists;
    } catch (_) {
      return false;
    }
  }

  Future<void> setEmployerVerified(String employerId, bool verified) {
    final ref = db.collection('verifiedEmployers').doc(employerId);
    return verified ? ref.set({'verifiedAt': FieldValue.serverTimestamp(), 'by': requireUser.uid}) : ref.delete();
  }

  Future<int> count(Query<Map<String, dynamic>> query) async => (await query.count().get()).count ?? 0;

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> openReports() => db
      .collection('reports')
      .where('status', isEqualTo: 'open')
      .snapshots()
      .map((s) => s.docs);

  Future<void> resolveReport(String id) =>
      db.collection('reports').doc(id).update({'status': 'resolved', 'resolvedAt': FieldValue.serverTimestamp()});

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> allEmployers() =>
      db.collection('employers').snapshots().map((s) => s.docs);

  // ------------------------------------------------------------- Account

  Future<void> changePassword(String currentPassword, String newPassword) async {
    final user = requireUser;
    final email = user.email;
    if (email == null) throw const AppException('Please log in again to continue.');
    await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email, password: currentPassword));
    await user.updatePassword(newPassword);
  }

  Future<void> sendPasswordReset(String email) => auth.sendPasswordResetEmail(email: email.trim());

  /// True when the account can sign in with a password (not Google only).
  bool get hasPasswordLogin => auth.currentUser?.providerData.any((p) => p.providerId == 'password') ?? false;

  Future<void> sendEmailVerification() async {
    final user = requireUser;
    if (user.emailVerified) return;
    await user.sendEmailVerification();
  }

  /// Reloads the user from Firebase and returns whether the email is verified.
  Future<bool> refreshEmailVerified() async {
    final user = requireUser;
    await user.reload();
    return auth.currentUser?.emailVerified ?? false;
  }
}
