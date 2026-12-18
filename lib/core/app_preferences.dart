import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Single source of truth for user-interface preferences.
///
/// Every language selector, theme toggle and settings page reads and writes
/// this object, so all of them always show the same value. Values are
/// persisted with SharedPreferences and restored by [load] on start-up.
class AppPreferences extends ChangeNotifier {
  AppPreferences._();
  static final AppPreferences instance = AppPreferences._();

  static const _themeKey = 'wah_theme';
  static const _languageKey = 'wah_language';
  static const _applicationAlertsKey = 'wah_alert_applications';
  static const _applicantAlertsKey = 'wah_alert_applicants';

  ThemeMode themeMode = ThemeMode.light;
  Locale locale = const Locale('en');

  /// Student preference: show application-status notifications in the app.
  bool applicationAlerts = true;

  /// Employer preference: show new-applicant notifications in the app.
  bool applicantAlerts = true;

  bool get isDark => themeMode == ThemeMode.dark;
  bool get isKorean => locale.languageCode == 'ko';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      themeMode = p.getString(_themeKey) == 'dark' ? ThemeMode.dark : ThemeMode.light;
      locale = Locale(p.getString(_languageKey) == 'ko' ? 'ko' : 'en');
      applicationAlerts = p.getBool(_applicationAlertsKey) ?? true;
      applicantAlerts = p.getBool(_applicantAlertsKey) ?? true;
    } catch (e) {
      debugPrint('Preferences could not be loaded: $e');
    }
    notifyListeners();
  }

  /// Whether the onboarding tour for [role] ('student' / 'employer') was seen.
  Future<bool> tourSeen(String role) async {
    final p = await SharedPreferences.getInstance();
    return p.getBool('wah_tour_$role') ?? false;
  }

  Future<void> setTourSeen(String role, bool seen) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('wah_tour_$role', seen);
  }

  Future<void> setTheme(ThemeMode value) async {
    themeMode = value == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_themeKey, isDark ? 'dark' : 'light');
  }

  Future<void> toggleTheme() => setTheme(isDark ? ThemeMode.light : ThemeMode.dark);

  Future<void> setLanguage(String code) async {
    locale = Locale(code == 'ko' ? 'ko' : 'en');
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_languageKey, locale.languageCode);
  }

  Future<void> setApplicationAlerts(bool value) async {
    applicationAlerts = value;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_applicationAlertsKey, value);
  }

  Future<void> setApplicantAlerts(bool value) async {
    applicantAlerts = value;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_applicantAlertsKey, value);
  }

  /// Whether a notification of [type] should be shown under the current
  /// preferences. Used by the notification list and the unread badges.
  bool showsNotificationType(String type) {
    // Chat messages have their own page and badge (Messages).
    if (type == 'message') return false;
    if (type == 'application_status') return applicationAlerts;
    if (type == 'new_application' || type == 'application_withdrawn') return applicantAlerts;
    return true;
  }
}
