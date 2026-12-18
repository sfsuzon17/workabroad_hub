import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../services/hub_firebase_service.dart';
import '../services/support_service.dart';
import '../services/verified_employers.dart';
import '../widgets/auth_layout.dart';
import '../widgets/common.dart';
import '../widgets/site_frame.dart';
import '../widgets/support_chat.dart';

enum _AdminTab { overview, support, contact, reports, employers, siteInfo }

/// Admin panel for the site owner: statistics, the "Contact us" inbox (chat
/// and visitor form), job reports, verified employers and the public contact
/// details on the About page. Only users listed in `owners/{uid}` can open
/// it; Firestore rules enforce the same. Jobs still need no approval.
class OwnerAnalyticsPage extends StatefulWidget {
  const OwnerAnalyticsPage({super.key});

  @override
  State<OwnerAnalyticsPage> createState() => _OwnerAnalyticsPageState();
}

class _OwnerAnalyticsPageState extends State<OwnerAnalyticsPage> {
  _AdminTab _tab = _AdminTab.overview;
  late Future<Map<String, int>> _counts = _load();
  // Each Firestore query is listened to once for the whole page and its
  // latest result is kept here. (A new StreamBuilder on an already-used
  // stream gets no first event and would spin forever when switching tabs.)
  final _reports = _Live(HubFirebaseService.instance.openReports());
  final _employers = _Live(HubFirebaseService.instance.allEmployers());
  final _threads = _Live(SupportService.instance.allThreads());
  final _contacts = _Live(SupportService.instance.contactMessages());

  @override
  void dispose() {
    _reports.dispose();
    _employers.dispose();
    _threads.dispose();
    _contacts.dispose();
    super.dispose();
  }
  String? _thread;

  Future<Map<String, int>> _load() async {
    final s = HubFirebaseService.instance;
    final db = s.db;
    final results = await Future.wait([
      s.count(db.collection('users').where('role', whereIn: ['employee', 'student'])),
      s.count(db.collection('users').where('role', isEqualTo: 'employer')),
      s.count(db.collection('jobs')),
      s.count(db.collection('jobs').where('status', isEqualTo: 'active')),
      s.count(db.collection('applications')),
      s.count(db.collection('applications').where('status', isEqualTo: 'Accepted')),
      s.count(db.collection('reports').where('status', isEqualTo: 'open')),
      s.count(db.collection('contactMessages').where('status', isEqualTo: 'new')),
    ]);
    return {
      'students': results[0],
      'employers': results[1],
      'jobs': results[2],
      'activeJobs': results[3],
      'applications': results[4],
      'accepted': results[5],
      'reports': results[6],
      'contacts': results[7],
    };
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    if (!Session.instance.isOwner) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.lock_outline,
          title: context.tr('The Admin panel is only for the site owner.'),
          message: context.tr('Add your user ID as a document in the "owners" collection in the Firebase console.'),
        ),
      );
    }
    final tabs = <(_AdminTab, IconData, String)>[
      (_AdminTab.overview, Icons.insights_outlined, 'Overview'),
      (_AdminTab.support, Icons.support_agent, 'Support chats'),
      (_AdminTab.contact, Icons.mail_outline, 'Contact form'),
      (_AdminTab.reports, Icons.flag_outlined, 'Reports'),
      (_AdminTab.employers, Icons.verified_outlined, 'Employers'),
      (_AdminTab.siteInfo, Icons.contact_phone_outlined, 'Contact info'),
    ];
    return SitePage(
      showContactButton: false,
      child: ContentWidth(
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(
            title: context.tr('Admin panel'),
            subtitle: context.tr('Only visible to the site owner.'),
          ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: Listenable.merge([_threads, _contacts]),
            builder: (context, _) {
              final tSnap = _threads.snapshot;
              final cSnap = _contacts.snapshot;
                final unreadChats = (tSnap.data ?? const []).where((t) => SupportService.unreadFor(t, owner: true)).length;
                final newForms = (cSnap.data ?? const []).where((c) => c['status'] == 'new').length;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final t in tabs)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Badge(
                            isLabelVisible: (t.$1 == _AdminTab.support && unreadChats > 0) || (t.$1 == _AdminTab.contact && newForms > 0),
                            label: Text('${t.$1 == _AdminTab.support ? unreadChats : newForms}'),
                            child: Icon(t.$2, size: 18),
                          ),
                          label: Text(context.tr(t.$3)),
                          selected: _tab == t.$1,
                          onSelected: (_) => setState(() => _tab = t.$1),
                        ),
                      ),
                  ]),
                );
            },
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(key: ValueKey(_tab), child: _body(context)),
          ),
        ]),
      ),
    );
  }

  Widget _body(BuildContext context) {
    switch (_tab) {
      case _AdminTab.overview:
        return _overview(context);
      case _AdminTab.support:
        return _support(context);
      case _AdminTab.contact:
        return _contactForms(context);
      case _AdminTab.reports:
        return _reportsCard(context);
      case _AdminTab.employers:
        return _employersCard(context);
      case _AdminTab.siteInfo:
        return const _SiteInfoForm();
    }
  }

  // ------------------------------------------------------------ Overview

  Widget _overview(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _counts = _load()),
          icon: const Icon(Icons.refresh),
          label: Text(context.tr('Refresh')),
        ),
      ),
      const SizedBox(height: 10),
      FutureBuilder<Map<String, int>>(
        future: _counts,
        builder: (context, snap) {
          if (snap.hasError) return ErrorState(error: snap.error!, onRetry: () => setState(() => _counts = _load()));
          if (!snap.hasData) return const LoadingState();
          final c = snap.data!;
          final cards = [
            ('Students', c['students']!, Icons.school_outlined, Palette.brand),
            ('Employers', c['employers']!, Icons.storefront_outlined, Palette.royal),
            ('Jobs posted', c['jobs']!, Icons.work_outline, Palette.fresh),
            ('Active jobs', c['activeJobs']!, Icons.check_circle_outline, Palette.sunny),
            ('Applications', c['applications']!, Icons.assignment_outlined, Palette.warm),
            ('Accepted', c['accepted']!, Icons.emoji_events_outlined, Palette.brand),
            ('Open reports', c['reports']!, Icons.flag_outlined, Palette.warm),
            ('New contact messages', c['contacts']!, Icons.mail_outline, Palette.royal),
          ];
          return LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= 1000 ? 4 : (box.maxWidth >= 560 ? 2 : 1);
            final w = (box.maxWidth - 14 * (cols - 1)) / cols;
            return Wrap(spacing: 14, runSpacing: 14, children: [
              for (var i = 0; i < cards.length; i++)
                SizedBox(
                  width: w,
                  child: FadeSlideIn(
                    delay: i * 50,
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(gradient: cards[i].$4, borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Icon(cards[i].$3, color: Colors.white, size: 30),
                        const SizedBox(width: 14),
                        Expanded(child: Text(context.tr(cards[i].$1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                        CountUpText(cards[i].$2, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                      ]),
                    ),
                  ),
                ),
            ]);
          });
        },
      ),
    ]);
  }

  // -------------------------------------------------------- Support chats

  Widget _support(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final height = (MediaQuery.sizeOf(context).height - 230).clamp(460.0, 820.0).toDouble();
    return ListenableBuilder(
      listenable: _threads,
      builder: (context, _) {
        final snap = _threads.snapshot;
        if (snap.hasError) return ErrorState(error: snap.error!);
        if (!snap.hasData) return const LoadingState();
        final threads = snap.data!;
        if (threads.isEmpty) {
          return EmptyState(
            icon: Icons.support_agent,
            title: context.tr('No support chats yet'),
            message: context.tr('When signed-in users press "Contact us", their chats appear here.'),
          );
        }
        Map<String, dynamic>? selected;
        for (final t in threads) {
          if (t['id'] == _thread) selected = t;
        }
        if (wide) selected ??= threads.first;

        Widget openChat(Map<String, dynamic> t) => SupportChatPanel(
              key: ValueKey(t['id']),
              threadUid: t['id'].toString(),
              asOwner: true,
              showClose: !wide,
              title: '${t['name'] ?? ''} · ${context.tr(_roleLabel((t['role'] ?? '').toString()))}',
            );

        final list = ListView.separated(
          itemCount: threads.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, i) {
            final t = threads[i];
            final unread = SupportService.unreadFor(t, owner: true);
            return Material(
              color: wide && selected?['id'] == t['id'] ? context.appColors.softBlue : Colors.transparent,
              child: ListTile(
                onTap: () {
                  if (wide) {
                    setState(() => _thread = t['id'].toString());
                  } else {
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(body: SafeArea(child: openChat(t)))));
                  }
                },
                leading: Badge(isLabelVisible: unread, smallSize: 11, child: UserAvatar(url: '', name: (t['name'] ?? '').toString(), radius: 20)),
                title: Text((t['name'] ?? t['email'] ?? '').toString(), style: TextStyle(fontWeight: unread ? FontWeight.w900 : FontWeight.w700)),
                subtitle: Text(
                  '${t['email'] ?? ''}\n${t['lastMessageBy'] == 'owner' ? '${context.tr('You')}: ' : ''}${t['lastMessageText'] ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                isThreeLine: true,
                trailing: Text(relativeDate(context, parseDate(t['lastMessageAt'])), style: TextStyle(fontSize: 11, color: context.appColors.muted)),
              ),
            );
          },
        );

        return SizedBox(
          height: height,
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: wide
                ? Row(children: [
                    SizedBox(width: 340, child: list),
                    const VerticalDivider(width: 1),
                    Expanded(child: selected == null ? const SizedBox.shrink() : openChat(selected)),
                  ])
                : list,
          ),
        );
      },
    );
  }

  static String _roleLabel(String role) {
    if (role == 'employer') return 'Employer';
    if (role == 'employee' || role == 'student') return 'Employee';
    return 'User';
  }

  // --------------------------------------------------------- Contact form

  Widget _contactForms(BuildContext context) {
    return ListenableBuilder(
      listenable: _contacts,
      builder: (context, _) {
        final snap = _contacts.snapshot;
        if (snap.hasError) return ErrorState(error: snap.error!);
        if (!snap.hasData) return const LoadingState();
        final items = snap.data!;
        if (items.isEmpty) {
          return EmptyState(
            icon: Icons.mail_outline,
            title: context.tr('No contact messages yet'),
            message: context.tr('Messages from visitors who are not logged in appear here.'),
          );
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final m in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text((m['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                      SelectableText((m['email'] ?? '').toString(), style: TextStyle(color: context.colors.primary)),
                      Text(formatDateTime(parseDate(m['createdAt'])), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
                      StatusChip(m['status'] == 'new' ? 'Pending' : 'Accepted', dense: true),
                    ]),
                    const SizedBox(height: 8),
                    SelectableText((m['message'] ?? '').toString(), style: const TextStyle(height: 1.45)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      FilledButton.tonalIcon(
                        onPressed: () => openLink(context, 'mailto:${m['email']}?subject=${Uri.encodeComponent('WorkAbroad Hub')}'),
                        icon: const Icon(Icons.reply, size: 18),
                        label: Text(context.tr('Reply by email')),
                      ),
                      OutlinedButton(
                        onPressed: () => SupportService.instance.setContactStatus(m['id'].toString(), m['status'] == 'new' ? 'done' : 'new'),
                        child: Text(context.tr(m['status'] == 'new' ? 'Mark as handled' : 'Mark as new')),
                      ),
                      TextButton(
                        onPressed: () async {
                          final ok = await confirmDialog(context,
                              title: context.tr('Delete this message?'),
                              message: context.tr('This cannot be undone.'),
                              confirmLabel: context.tr('Delete'),
                              destructive: true);
                          if (ok) await SupportService.instance.deleteContactMessage(m['id'].toString());
                        },
                        child: Text(context.tr('Delete'), style: TextStyle(color: context.colors.error)),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
        ]);
      },
    );
  }

  // -------------------------------------------------------------- Reports

  Widget _reportsCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: ListenableBuilder(
          listenable: _reports,
          builder: (context, _) {
            final snap = _reports.snapshot;
            final docs = snap.data ?? const [];
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(context.tr('Open job reports'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 8),
              if (snap.hasError)
                ErrorState(error: snap.error!)
              else if (!snap.hasData)
                const LoadingState()
              else if (docs.isEmpty)
                Text(context.tr('No open reports.'), style: TextStyle(color: context.appColors.muted))
              else
                for (final d in docs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.flag, color: Palette.rose),
                    title: Text('${d.data()['jobTitle'] ?? ''} — ${context.tr((d.data()['reason'] ?? '').toString())}'),
                    subtitle: Text([formatDateTime(parseDate(d.data()['createdAt'])), (d.data()['details'] ?? '').toString()]
                        .where((e) => e.isNotEmpty)
                        .join(' • ')),
                    trailing: TextButton(
                      onPressed: () async {
                        try {
                          await HubFirebaseService.instance.resolveReport(d.id);
                        } catch (e) {
                          if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
                        }
                      },
                      child: Text(context.tr('Mark resolved')),
                    ),
                  ),
            ]);
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Employers

  Widget _employersCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: ListenableBuilder(
          listenable: _employers,
          builder: (context, _) {
            final snap = _employers.snapshot;
            final docs = snap.data ?? const [];
            return ListenableBuilder(
              listenable: VerifiedEmployers.instance,
              builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.tr('Verified employers'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(context.tr('Turn on the switch after you have checked a business. Their jobs show a verified badge.'),
                    style: TextStyle(color: context.appColors.muted)),
                const SizedBox(height: 8),
                if (snap.hasError)
                  ErrorState(error: snap.error!)
                else if (!snap.hasData)
                  const LoadingState()
                else
                  for (final d in docs)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: VerifiedEmployers.instance.isVerified(d.id),
                      onChanged: (v) async {
                        try {
                          await HubFirebaseService.instance.setEmployerVerified(d.id, v);
                        } catch (e) {
                          if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
                        }
                      },
                      title: Text((d.data()['companyName'] ?? d.id).toString()),
                      subtitle: Text([d.data()['businessType'], d.data()['phone'], d.data()['address'], d.data()['email']]
                          .where((e) => e != null && e.toString().isNotEmpty)
                          .join(' • ')),
                    ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

/// Edits the public contact details shown on the About page.
class _SiteInfoForm extends StatefulWidget {
  const _SiteInfoForm();

  @override
  State<_SiteInfoForm> createState() => _SiteInfoFormState();
}

class _SiteInfoFormState extends State<_SiteInfoForm> {
  static const _keys = ['contactName', 'contactPhone', 'contactEmail', 'contactAddress', 'contactHours'];
  final _form = GlobalKey<FormState>();
  final _c = {for (final k in _keys) k: TextEditingController()};
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await SupportService.instance.siteConfig.get();
      final data = d.data() ?? const <String, dynamic>{};
      for (final k in _keys) {
        _c[k]!.text = (data[k] ?? '').toString();
      }
    } catch (e) {
      debugPrint('Site info not loaded: $e');
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await SupportService.instance.saveSiteInfo({for (final k in _keys) k: _c[k]!.text.trim()});
      if (mounted) showSnack(context, context.tr('Contact details saved. They now appear on the About page.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const LoadingState();
    Widget field(String key, String label, IconData icon, {FormFieldValidator<String>? validator, int lines = 1, TextInputType? type}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: TextFormField(
            controller: _c[key],
            maxLines: lines,
            keyboardType: type,
            validator: validator,
            decoration: InputDecoration(labelText: context.tr(label), prefixIcon: Icon(icon)),
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.tr('Contact details on the About page'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            Text(context.tr('Leave a field empty to hide it.'), style: TextStyle(color: context.appColors.muted)),
            const SizedBox(height: 16),
            field('contactName', 'Name or organisation', Icons.badge_outlined),
            field('contactPhone', 'Phone number', Icons.phone_outlined, type: TextInputType.phone, validator: (v) => Validators.phone(context, v)),
            field('contactEmail', 'Email', Icons.email_outlined, type: TextInputType.emailAddress, validator: (v) => Validators.optionalEmail(context, v)),
            field('contactAddress', 'Address', Icons.location_on_outlined, lines: 2),
            field('contactHours', 'Office hours (optional)', Icons.schedule),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined),
                label: Text(context.tr('Save')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Listens to one stream for the lifetime of the page and keeps the latest
/// value or error, so any number of widgets can show it at any time.
class _Live<T> extends ChangeNotifier {
  _Live(Stream<T> stream) {
    _sub = stream.listen((v) {
      snapshot = AsyncSnapshot.withData(ConnectionState.active, v);
      notifyListeners();
    }, onError: (Object e, StackTrace st) {
      snapshot = AsyncSnapshot.withError(ConnectionState.active, e, st);
      notifyListeners();
    });
  }

  late final StreamSubscription<T> _sub;
  AsyncSnapshot<T> snapshot = AsyncSnapshot<T>.waiting();

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}