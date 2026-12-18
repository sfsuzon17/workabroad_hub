import 'package:flutter/material.dart';

import '../core/app_preferences.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/session.dart';
import '../pages/employer_applicants_screen.dart';
import '../pages/employer_company_profile_screen.dart';
import '../pages/employer_dashboard_screen.dart';
import '../pages/employer_my_jobs_screen.dart';
import '../pages/employer_post_job_screen.dart';
import '../pages/employer_settings_screen.dart';
import '../pages/hub_notifications_screen.dart';
import '../pages/messages_page.dart';
import '../widgets/common.dart';
import '../widgets/job_widgets.dart';
import '../widgets/onboarding.dart';
import '../widgets/support_chat.dart';
import '../widgets/site_frame.dart';
import 'employer_store.dart';

enum EmployerSection { dashboard, postJob, myJobs, applicants, messages, company, notifications, settings }

/// Gives sections the shared [EmployerStore] and lets them switch section.
///
/// This is an [InheritedNotifier], so every section that calls
/// `EmployerNav.of(context)` rebuilds as soon as jobs, applications or the
/// company profile change. (Before, sections could stay on the loading
/// spinner because nothing told them the data had arrived.)
class EmployerNav extends InheritedNotifier<EmployerStore> {
  const EmployerNav({super.key, required this.go, required EmployerStore store, required super.child}) : super(notifier: store);

  final void Function(EmployerSection section, {String? jobId}) go;

  EmployerStore get store => notifier!;

  static EmployerNav of(BuildContext context) {
    final nav = context.dependOnInheritedWidgetOfExactType<EmployerNav>();
    assert(nav != null, 'EmployerNav not found');
    return nav!;
  }
}

/// Employer portal: collapsible sidebar (drawer on small screens), top bar and
/// the selected section.
class EmployerPortal extends StatefulWidget {
  const EmployerPortal({super.key});

  @override
  State<EmployerPortal> createState() => _EmployerPortalState();
}

class _EmployerPortalState extends State<EmployerPortal> {
  final _store = EmployerStore();
  final _scaffold = GlobalKey<ScaffoldState>();
  EmployerSection _section = EmployerSection.dashboard;
  String? _jobFilter;
  bool _collapsed = false;

  static const _items = <(EmployerSection, IconData, String)>[
    (EmployerSection.dashboard, Icons.dashboard_outlined, 'Dashboard'),
    (EmployerSection.postJob, Icons.add_box_outlined, 'Post a Job'),
    (EmployerSection.myJobs, Icons.work_outline, 'My Jobs'),
    (EmployerSection.applicants, Icons.people_outline, 'Applicants'),
    (EmployerSection.messages, Icons.chat_bubble_outline, 'Messages'),
    (EmployerSection.company, Icons.storefront_outlined, 'Company Profile'),
    (EmployerSection.notifications, Icons.notifications_none, 'Notifications'),
    (EmployerSection.settings, Icons.settings_outlined, 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    _store.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) maybeShowTour(context, 'employer');
    });
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  void _go(EmployerSection section, {String? jobId}) {
    setState(() {
      _section = section;
      _jobFilter = jobId;
    });
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.of(context).pop();
  }

  String _title(BuildContext context) => context.tr(_items.firstWhere((i) => i.$1 == _section).$3);

  Widget _body() {
    switch (_section) {
      case EmployerSection.dashboard:
        return const EmployerDashboardScreen();
      case EmployerSection.postJob:
        return EmployerPostJobScreen(
          key: const ValueKey('new-job'),
          onDone: (_) => _go(EmployerSection.myJobs),
        );
      case EmployerSection.myJobs:
        return const EmployerMyJobsScreen();
      case EmployerSection.applicants:
        return EmployerApplicantsScreen(key: ValueKey('apps-$_jobFilter'), initialJobId: _jobFilter);
      case EmployerSection.messages:
        return MessagesInbox(
          key: ValueKey('messages-$_jobFilter'),
          apps: _store.applications ?? const [],
          loading: _store.applications == null,
          initialApplicationId: _jobFilter,
        );
      case EmployerSection.company:
        return const EmployerCompanyProfileScreen();
      case EmployerSection.notifications:
        return HubNotificationsScreen(
          embedded: true,
          onOpen: (type, related) {
            if (type == 'new_application' || type == 'application_withdrawn' || type == 'message') _go(EmployerSection.applicants);
            if (type == 'job_published') _go(EmployerSection.myJobs);
          },
        );
      case EmployerSection.settings:
        return const EmployerSettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1000;
    return EmployerNav(
      go: _go,
      store: _store,
      child: Scaffold(
        key: _scaffold,
        drawer: wide
            ? null
            : Drawer(
                child: DecoratedBox(
                  decoration: const BoxDecoration(gradient: Palette.sidebar),
                  child: SafeArea(child: _sidebar(context, false)),
                ),
              ),
        body: SafeArea(
          child: Row(children: [
            if (wide)
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: _collapsed ? 76 : 248,
                decoration: const BoxDecoration(gradient: Palette.sidebar),
                child: _sidebar(context, _collapsed),
              ),
            Expanded(
              child: Column(children: [
                _topBar(context, wide),
                Expanded(
                  child: ListenableBuilder(
                    listenable: _store,
                    builder: (context, _) => SingleChildScrollView(
                      padding: EdgeInsets.all(width < 700 ? 16 : 28),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: KeyedSubtree(key: ValueKey(_section), child: _body()),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _sidebar(BuildContext context, bool collapsed) {
    final c = context.appColors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(collapsed ? 8 : 18, 18, 8, 18),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(gradient: Palette.brand, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.public, color: Colors.white, size: 22),
          ),
          if (!collapsed) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('WorkAbroad Hub'), overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                Text(context.tr('Employer Portal'), style: TextStyle(color: c.sidebarForeground, fontSize: 12)),
              ]),
            ),
          ],
        ]),
      ),
      Expanded(
        child: ListenableBuilder(
          listenable: _store,
          builder: (context, _) {
            final unread = unreadConversations(_store.applications ?? const [], Session.instance.uid);
            return ListView(padding: const EdgeInsets.symmetric(horizontal: 10), children: [
              for (final item in _items)
                _SidebarTile(
                  icon: item.$2,
                  label: context.tr(item.$3),
                  selected: _section == item.$1,
                  collapsed: collapsed,
                  badge: item.$1 == EmployerSection.messages ? unread : 0,
                  onTap: () => _go(item.$1),
                ),
            ]);
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(10),
        child: _SidebarTile(
          icon: Icons.logout,
          label: context.tr('Logout'),
          selected: false,
          collapsed: collapsed,
          onTap: () => confirmAndSignOut(context),
        ),
      ),
    ]);
  }

  Widget _topBar(BuildContext context, bool wide) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(bottom: BorderSide(color: context.appColors.border)),
      ),
      child: Row(children: [
        IconButton(
          tooltip: context.tr(wide ? (_collapsed ? 'Expand sidebar' : 'Collapse sidebar') : 'Menu'),
          icon: Icon(wide ? (_collapsed ? Icons.menu_open : Icons.menu) : Icons.menu),
          onPressed: () {
            if (wide) {
              setState(() => _collapsed = !_collapsed);
            } else {
              _scaffold.currentState?.openDrawer();
            }
          },
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title(context), overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            if (MediaQuery.sizeOf(context).width >= 600)
              Text('${context.tr('Employer Portal')} / ${_title(context)}', style: TextStyle(fontSize: 12, color: context.appColors.muted)),
          ]),
        ),
        if (MediaQuery.sizeOf(context).width >= 760 && _section != EmployerSection.postJob)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilledButton.icon(
              onPressed: () => _go(EmployerSection.postJob),
              icon: const Icon(Icons.add, size: 18),
              label: Text(context.tr('Post a Job')),
            ),
          ),
        const LanguageButton(),
        if (MediaQuery.sizeOf(context).width >= 420) const ThemeToggleButton(),
        NotificationBell(onPressed: () => _go(EmployerSection.notifications)),
        ListenableBuilder(
          listenable: _store,
          builder: (context, _) => PopupMenuButton<String>(
            tooltip: context.tr('Account menu'),
            position: PopupMenuPosition.under,
            onSelected: (v) {
              if (v == 'logout') {
                confirmAndSignOut(context);
              } else if (v == 'company') {
                _go(EmployerSection.company);
              } else if (v == 'settings') {
                _go(EmployerSection.settings);
              } else if (v == 'theme') {
                AppPreferences.instance.toggleTheme();
              } else if (v == 'support') {
                showSupportChat(context);
              } else if (v == 'faq') {
                AppNav.faq(context);
              } else if (v == 'owner') {
                AppNav.ownerAnalytics(context);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_store.companyName.isEmpty ? Session.instance.displayName : _store.companyName,
                      style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.onSurface)),
                  Text(Session.instance.user?.email ?? '', style: TextStyle(fontSize: 12, color: context.appColors.muted)),
                ]),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(value: 'company', child: Text(context.tr('Company Profile'))),
              PopupMenuItem(value: 'settings', child: Text(context.tr('Settings'))),
              PopupMenuItem(
                value: 'theme',
                child: Text(context.tr(AppPreferences.instance.isDark ? 'Switch to light mode' : 'Switch to dark mode')),
              ),
              PopupMenuItem(value: 'faq', child: Text(context.tr('FAQ'))),
              if (!Session.instance.isOwner) PopupMenuItem(value: 'support', child: Text(context.tr('Contact us'))),
              if (Session.instance.isOwner) PopupMenuItem(value: 'owner', child: Text(context.tr('Admin panel'))),
              const PopupMenuDivider(),
              PopupMenuItem(value: 'logout', child: Text(context.tr('Logout'))),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                UserAvatar(url: _store.logoUrl, name: _store.companyName, radius: 17, icon: Icons.storefront_outlined),
                VerifiedBadge(employerId: Session.instance.uid, compact: true),
                if (MediaQuery.sizeOf(context).width >= 900) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(_store.companyName.isEmpty ? Session.instance.displayName : _store.companyName,
                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
                const Icon(Icons.expand_more),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _SidebarTile extends StatefulWidget {
  const _SidebarTile({required this.icon, required this.label, required this.selected, required this.collapsed, required this.onTap, this.badge = 0});
  final IconData icon;
  final String label;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  /// Unread count shown on the icon (0 = none).
  final int badge;

  @override
  State<_SidebarTile> createState() => _SidebarTileState();
}

class _SidebarTileState extends State<_SidebarTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final fg = widget.selected ? Colors.white : c.sidebarForeground;
    final tile = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.symmetric(vertical: 3),
        decoration: BoxDecoration(
          color: widget.selected ? c.sidebarSelected : (_hover ? Colors.white.withValues(alpha: 0.08) : Colors.transparent),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: widget.onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 14, vertical: 12),
              child: Row(
                mainAxisAlignment: widget.collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  Badge(isLabelVisible: widget.badge > 0, label: Text('${widget.badge}'), child: Icon(widget.icon, color: fg, size: 21)),
                  if (!widget.collapsed) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(widget.label,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: fg, fontWeight: widget.selected ? FontWeight.w800 : FontWeight.w500)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return widget.collapsed ? Tooltip(message: widget.label, child: tile) : tile;
  }
}
