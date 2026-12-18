import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import 'app_strings.dart';

/// Parses Firestore timestamps, DateTime objects and `yyyy-MM-dd` strings.
DateTime? parseDate(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  final text = value.toString().trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text);
}

String two(int n) => n.toString().padLeft(2, '0');

/// `2026-11-19`
String formatDate(DateTime? date) =>
    date == null ? '-' : '${date.year}-${two(date.month)}-${two(date.day)}';

/// `2026-11-19 14:05`
String formatDateTime(DateTime? date) =>
    date == null ? '-' : '${formatDate(date)} ${two(date.hour)}:${two(date.minute)}';

/// `12,000`
String formatNumber(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// "Today", "Yesterday", "3 days ago" or a date.
String relativeDate(BuildContext context, DateTime? date) {
  if (date == null) return context.tr('Date unavailable');
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(date.year, date.month, date.day))
      .inDays;
  if (days <= 0) return context.tr('Today');
  if (days == 1) return context.tr('Yesterday');
  if (days < 30) return context.tr('{n} days ago', {'n': days});
  return formatDate(date);
}

/// Thrown by the data layer with an English message that is also a
/// translation key. Show it with `friendlyError(context, error)`.
class AppException implements Exception {
  const AppException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Turns any error into a short, translated, user-facing message.
String friendlyError(BuildContext context, Object error) {
  if (error is AppException) return context.tr(error.message);
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return context.tr('Please enter a valid email address.');
      case 'user-disabled':
        return context.tr('This account has been disabled.');
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return context.tr('Incorrect email or password.');
      case 'email-already-in-use':
        return context.tr('An account already exists with this email.');
      case 'weak-password':
        return context.tr('Password must be at least 6 characters.');
      case 'too-many-requests':
        return context.tr('Too many attempts. Please wait a moment and try again.');
      case 'network-request-failed':
        return context.tr('Network error. Check your connection and try again.');
      case 'requires-recent-login':
        return context.tr('Please log in again to continue.');
      default:
        return context.tr('Authentication failed. Please try again.');
    }
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return context.tr('You do not have permission to do this.');
      case 'unavailable':
        return context.tr('Network error. Check your connection and try again.');
      case 'not-found':
      case 'object-not-found':
        return context.tr('The requested item could not be found.');
      case 'unauthorized':
        return context.tr('You do not have permission to do this.');
      case 'canceled':
        return context.tr('The upload was cancelled.');
      default:
        return context.tr('Something went wrong. Please try again.');
    }
  }
  if (error is StateError) return context.tr(error.message);
  return context.tr('Something went wrong. Please try again.');
}
