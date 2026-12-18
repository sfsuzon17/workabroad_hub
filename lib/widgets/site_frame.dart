import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_preferences.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/session.dart';
import '../pages/about_us_page.dart';
import '../pages/applications_screen.dart';
import '../pages/faq_page.dart';
import '../pages/messages_page.dart';
import '../pages/owner_analytics_page.dart';
import '../pages/visa_checker_page.dart';
import '../pages/work_tracker_page.dart';
import '../pages/auth_choice_screen.dart';
import '../pages/find_jobs_page.dart';
import '../pages/hub_notifications_screen.dart';
import '../pages/recommended_jobs_page.dart';
import '../pages/saved_jobs_page.dart';
import '../pages/settings_page.dart';
import '../pages/student_profile_screen.dart';
import '../services/hub_firebase_service.dart';
import 'common.dart';
import 'support_chat.dart';

/// Central navigation helpers so every menu opens the same screens.
class AppNav {
  AppNav._();

  static void home(BuildContext context) => Navigator.of(context).popUntil((r) => r.isFirst);

  static Future<T?> push<T>(BuildContext context, Widget page) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

  static Future<void> about(BuildContext context) => push(context, const AboutUsPage());

  static Future<void> findJobs(BuildContext context, {String query = '', String location = '', String category = ''}) =>
      push(context, FindJobsPage(initialQuery: query, initialLocation: location, initialCategory: category));

  static Future<void> login(BuildContext context) => push(context, const AuthChoiceScreen(signUp: false));
  static Future<void> signUp(BuildContext context) => push(context, const AuthChoiceScreen(signUp: true));

  static Future<void> profile(BuildContext context) => push(context, const RoleGuard(employer: false, child: StudentProfileScreen()));
  static Future<void> applications(BuildContext context) => push(context, const RoleGuard(employer: false, child: ApplicationsScreen()));
  static Future<void> savedJobs(BuildContext context) => push(context, const RoleGuard(employer: false, child: SavedJobsPage()));
  static Future<void> recommended(BuildContext context) => push(context, const RoleGuard(employer: false, child: RecommendedJobsPage()));
  static Future<void> notifications(BuildContext context) => push(context, const RoleGuard(employer: false, child: HubNotificationsScreen()));
  static Future<void> settings(BuildContext context) => push(context, const RoleGuard(employer: false, child: SettingsPage()));
  static Future<void> visaChecker(BuildContext context) => push(context, const RoleGuard(employer: false, child: VisaCheckerPage()));
  static Future<void> workTracker(BuildContext context) => push(context, const RoleGuard(employer: false, child: WorkTrackerPage()));
  static Future<void> faq(BuildContext context) => push(context, const FaqPage());
  static Future<void> messages(BuildContext context) => push(context, const RoleGuard(employer: false, child: MessagesPage()));
  static Future<void> ownerAnalytics(BuildContext context) => push(context, const OwnerAnalyticsPage());
}

// ------------------------------------------------------------ Controls

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.light = false, this.onTap, this.compact = false});
  final bool light;
  final VoidCallback? onTap;

  /// Icon only (narrow phones).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final fg = light ? Colors.white : context.appColors.navy;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(gradient: Palette.brand, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.public, color: Colors.white, size: 21),
          ),
          if (!compact) ...[
            const SizedBox(width: 10),
            Text(context.tr('WorkAbroad Hub'), style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 18)),
          ],
        ]),
      ),
    );
  }
}

/// EN / 한국어 selector. Reads and writes [AppPreferences], so every selector
/// in the app always shows the same language.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: AppPreferences.instance, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final prefs = AppPreferences.instance;
    return PopupMenuButton<String>(
      tooltip: context.tr('Language'),
      onSelected: prefs.setLanguage,
      itemBuilder: (_) => [
        CheckedPopupMenuItem(value: 'en', checked: !prefs.isKorean, child: const Text('English')),
        CheckedPopupMenuItem(value: 'ko', checked: prefs.isKorean, child: const Text('한국어')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.language, size: 20, color: color),
          const SizedBox(width: 4),
          Text(prefs.isKorean ? 'KO' : 'EN', style: TextStyle(fontWeight: FontWeight.w700, color: color)),
          Icon(Icons.arrow_drop_down, size: 18, color: color),
        ]),
      ),
    );
  }
}

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: AppPreferences.instance, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final dark = AppPreferences.instance.isDark;
    return IconButton(
      tooltip: context.tr(dark ? 'Switch to light mode' : 'Switch to dark mode'),
      onPressed: AppPreferences.instance.toggleTheme,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, anim) => RotationTransition(turns: anim, child: FadeTransition(opacity: anim, child: child)),
        child: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, key: ValueKey(dark), color: color),
      ),
    );
  }
}

/// Bell icon with the number of unread notifications (respecting the user's
/// notification preferences).
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key, required this.onPressed, this.color});
  final VoidCallback onPressed;
  final Color? color;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>? _stream;
  String? _uid;

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    if (!s.isSignedIn) return const SizedBox.shrink();
    if (_uid != s.uid || _stream == null) {
      _uid = s.uid;
      _stream = HubFirebaseService.instance.notifications();
    }
    return ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) => StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        stream: _stream,
        builder: (context, snap) {
          final docs = snap.data ?? const [];
          final unread = docs.where((d) {
            final data = d.data();
            return data['read'] != true && AppPreferences.instance.showsNotificationType((data['type'] ?? '').toString());
          }).length;
          return IconButton(
            tooltip: context.tr('Notifications'),
            onPressed: widget.onPressed,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: Icon(Icons.notifications_none, color: widget.color),
            ),
          );
        },
      ),
    );
  }
}

// -------------------------------------------------------------- Header

/// Header for the public site and the signed-in student pages. It scrolls
/// with the page (not sticky).
class SiteHeader extends StatelessWidget {
  const SiteHeader({super.key, this.transparent = false});

  /// Used over the homepage hero image.
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([Session.instance, AppPreferences.instance]),
      builder: (context, _) {
        final s = Session.instance;
        final student = s.isSignedIn && s.isStudent;
        final width = MediaQuery.sizeOf(context).width;
        final mobile = width < 900;
        // On narrow phones the brand text and theme toggle move out of the
        // bar so nothing overflows.
        final tiny = width < 520;
        final fg = transparent ? Colors.white : null;
        return Container(
          decoration: BoxDecoration(
            color: transparent ? Colors.transparent : context.colors.surface,
            border: transparent ? null : Border(bottom: BorderSide(color: context.appColors.border)),
          ),
          child: ContentWidth(
            child: SizedBox(
              height: 68,
              child: Row(children: [
                BrandLogo(light: transparent, compact: tiny, onTap: () => AppNav.home(context)),
                const Spacer(),
                if (!mobile) ...[
                  _NavText(context.tr('Home'), color: fg, onTap: () => AppNav.home(context)),
                  _NavText(context.tr('Find Jobs'), color: fg, onTap: () => AppNav.findJobs(context)),
                  _NavText(context.tr('About'), color: fg, onTap: () => AppNav.about(context)),
                  _NavText(context.tr('FAQ'), color: fg, onTap: () => AppNav.faq(context)),
                  const SizedBox(width: 8),
                ],
                LanguageButton(color: fg),
                if (!tiny) ThemeToggleButton(color: fg),
                if (student) MessagesHeaderButton(color: fg),
                if (student) NotificationBell(color: fg, onPressed: () => AppNav.notifications(context)),
                if (student)
                  _StudentMenu(foreground: fg, compact: mobile)
                else if (!mobile) ...[
                  const SizedBox(width: 6),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: fg),
                    onPressed: () => AppNav.login(context),
                    child: Text(context.tr('Login')),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(onPressed: () => AppNav.signUp(context), child: Text(context.tr('Sign Up'))),
                ] else
                  IconButton(
                    tooltip: context.tr('Menu'),
                    icon: Icon(Icons.menu, color: fg),
                    onPressed: () => _showPublicMenu(context),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }

  void _showPublicMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.home_outlined), title: Text(context.tr('Home')), onTap: () { Navigator.pop(sheet); AppNav.home(context); }),
          ListTile(leading: const Icon(Icons.search), title: Text(context.tr('Find Jobs')), onTap: () { Navigator.pop(sheet); AppNav.findJobs(context); }),
          ListTile(leading: const Icon(Icons.info_outline), title: Text(context.tr('About')), onTap: () { Navigator.pop(sheet); AppNav.about(context); }),
          ListTile(leading: const Icon(Icons.help_outline), title: Text(context.tr('FAQ')), onTap: () { Navigator.pop(sheet); AppNav.faq(context); }),
          ListTile(
            leading: Icon(AppPreferences.instance.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            title: Text(context.tr(AppPreferences.instance.isDark ? 'Switch to light mode' : 'Switch to dark mode')),
            onTap: () { Navigator.pop(sheet); AppPreferences.instance.toggleTheme(); },
          ),
          const Divider(),
          ListTile(leading: const Icon(Icons.login), title: Text(context.tr('Login')), onTap: () { Navigator.pop(sheet); AppNav.login(context); }),
          ListTile(leading: const Icon(Icons.person_add_alt), title: Text(context.tr('Sign Up')), onTap: () { Navigator.pop(sheet); AppNav.signUp(context); }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _NavText extends StatelessWidget {
  const _NavText(this.label, {required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(foregroundColor: color ?? context.colors.onSurface),
        onPressed: onTap,
        child: Text(label),
      );
}

enum _MenuItem { home, findJobs, about, faq, theme, profile, applications, messages, saved, recommended, visa, tracker, notifications, settings, owner, logout }

class _StudentMenu extends StatelessWidget {
  const _StudentMenu({this.foreground, required this.compact});
  final Color? foreground;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    PopupMenuItem<_MenuItem> item(_MenuItem v, IconData icon, String label) => PopupMenuItem(
          value: v,
          child: Row(children: [Icon(icon, size: 20), const SizedBox(width: 12), Text(context.tr(label))]),
        );
    return PopupMenuButton<_MenuItem>(
      tooltip: context.tr('Account menu'),
      position: PopupMenuPosition.under,
      onSelected: (v) {
        switch (v) {
          case _MenuItem.home:
            AppNav.home(context);
          case _MenuItem.findJobs:
            AppNav.findJobs(context);
          case _MenuItem.about:
            AppNav.about(context);
          case _MenuItem.faq:
            AppNav.faq(context);
          case _MenuItem.theme:
            AppPreferences.instance.toggleTheme();
          case _MenuItem.visa:
            AppNav.visaChecker(context);
          case _MenuItem.tracker:
            AppNav.workTracker(context);
          case _MenuItem.owner:
            AppNav.ownerAnalytics(context);
          case _MenuItem.profile:
            AppNav.profile(context);
          case _MenuItem.applications:
            AppNav.applications(context);
          case _MenuItem.messages:
            AppNav.messages(context);
          case _MenuItem.saved:
            AppNav.savedJobs(context);
          case _MenuItem.recommended:
            AppNav.recommended(context);
          case _MenuItem.notifications:
            AppNav.notifications(context);
          case _MenuItem.settings:
            AppNav.settings(context);
          case _MenuItem.logout:
            confirmAndSignOut(context);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<_MenuItem>(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.displayName, style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.onSurface)),
            Text(s.user?.email ?? '', style: TextStyle(fontSize: 12, color: context.appColors.muted)),
          ]),
        ),
        const PopupMenuDivider(),
        if (compact) ...[
          item(_MenuItem.home, Icons.home_outlined, 'Home'),
          item(_MenuItem.findJobs, Icons.search, 'Find Jobs'),
          item(_MenuItem.about, Icons.info_outline, 'About'),
          item(_MenuItem.faq, Icons.help_outline, 'FAQ'),
          item(_MenuItem.theme, AppPreferences.instance.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              AppPreferences.instance.isDark ? 'Switch to light mode' : 'Switch to dark mode'),
          const PopupMenuDivider(),
        ],
        item(_MenuItem.profile, Icons.person_outline, 'My Profile'),
        item(_MenuItem.applications, Icons.assignment_outlined, 'Applications'),
        item(_MenuItem.messages, Icons.chat_bubble_outline, 'Messages'),
        item(_MenuItem.saved, Icons.bookmark_border, 'Saved Jobs'),
        item(_MenuItem.recommended, Icons.auto_awesome_outlined, 'Recommended Jobs'),
        item(_MenuItem.visa, Icons.verified_user_outlined, 'Visa Hours Checker'),
        item(_MenuItem.tracker, Icons.timer_outlined, 'Work Tracker'),
        item(_MenuItem.notifications, Icons.notifications_none, 'Notifications'),
        item(_MenuItem.settings, Icons.settings_outlined, 'Settings'),
        if (s.isOwner) item(_MenuItem.owner, Icons.insights_outlined, 'Admin panel'),
        const PopupMenuDivider(),
        item(_MenuItem.logout, Icons.logout, 'Log Out'),
      ],
      child: Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          UserAvatar(url: s.photoUrl, name: s.displayName, radius: 18),
          if (!compact) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Text(s.displayName, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: foreground)),
            ),
          ],
          Icon(Icons.expand_more, color: foreground),
        ]),
      ),
    );
  }
}

// -------------------------------------------------------------- Footer

class SiteFooter extends StatelessWidget {
  const SiteFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 48),
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: const Border(top: BorderSide(color: Palette.indigo, width: 3)),
      ),
      child: ContentWidth(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              BrandLogo(onTap: () => AppNav.home(context)),
              const SizedBox(height: 6),
              Text(context.tr('Part-time jobs for international students in Korea.'),
                  style: TextStyle(color: context.appColors.muted)),
            ]),
            Wrap(spacing: 4, children: [
              TextButton(onPressed: () => AppNav.findJobs(context), child: Text(context.tr('Find Jobs'))),
              TextButton(onPressed: () => AppNav.about(context), child: Text(context.tr('About'))),
              TextButton(onPressed: () => AppNav.faq(context), child: Text(context.tr('FAQ'))),
            ]),
            Text(context.tr('© {year} WorkAbroad Hub. Always confirm visa work permissions before starting a job.',
                {'year': DateTime.now().year}),
                style: TextStyle(fontSize: 12, color: context.appColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// Scrollable page with the site header at the top and the footer at the end.
class SitePage extends StatelessWidget {
  const SitePage({super.key, required this.child, this.showFooter = true, this.controller, this.showContactButton = true});
  final Widget child;
  final bool showFooter;
  final ScrollController? controller;

  /// Floating "Contact us" chat button (hidden on chat and admin pages).
  final bool showContactButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: showContactButton ? const ContactUsFab() : null,
      body: SafeArea(
        child: SingleChildScrollView(
          controller: controller,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SiteHeader(),
            child,
            if (showFooter) const SiteFooter(),
          ]),
        ),
      ),
    );
  }
}
