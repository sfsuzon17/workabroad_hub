import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../models/job_application.dart';
import '../services/student_activity.dart';
import '../widgets/chat_view.dart';
import '../widgets/common.dart';
import '../widgets/site_frame.dart';

/// Number of conversations with a message the user has not opened yet.
int unreadConversations(Iterable<JobApplication> apps, String uid) => apps.where((a) => a.hasUnreadFor(uid)).length;

/// Student Messages page (all conversations with employers).
class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SitePage(
      showFooter: false,
      showContactButton: false,
      child: ContentWidth(
        padding: EdgeInsets.fromLTRB(mobile ? 12 : 28, 24, mobile ? 12 : 28, 24),
        child: ListenableBuilder(
          listenable: StudentActivity.instance,
          builder: (context, _) => MessagesInbox(
            apps: StudentActivity.instance.applicationsByJob.values.toList(),
            loading: false,
          ),
        ),
      ),
    );
  }
}

/// Conversation list plus (on wide screens) the open chat beside it.
/// Used by the student Messages page and the employer portal.
class MessagesInbox extends StatefulWidget {
  const MessagesInbox({super.key, required this.apps, required this.loading, this.initialApplicationId});
  final List<JobApplication> apps;
  final bool loading;
  final String? initialApplicationId;

  @override
  State<MessagesInbox> createState() => _MessagesInboxState();
}

class _MessagesInboxState extends State<MessagesInbox> {
  final _search = TextEditingController();
  late String? _selected = widget.initialApplicationId;
  bool _unreadOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = Session.instance.uid;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final q = _search.text.trim().toLowerCase();

    // Conversations with messages first (newest), then the rest by date.
    final apps = [...widget.apps]..sort((a, b) {
        final at = a.lastMessageAt ?? a.appliedAt ?? DateTime(1970);
        final bt = b.lastMessageAt ?? b.appliedAt ?? DateTime(1970);
        final ah = a.lastMessageAt != null ? 1 : 0;
        final bh = b.lastMessageAt != null ? 1 : 0;
        if (ah != bh) return bh - ah;
        return bt.compareTo(at);
      });
    final shown = apps.where((a) {
      if (_unreadOnly && !a.hasUnreadFor(me)) return false;
      if (q.isEmpty) return true;
      return '${a.studentName} ${a.companyName} ${a.jobTitle} ${a.lastMessageText}'.toLowerCase().contains(q);
    }).toList();
    final unread = unreadConversations(apps, me);

    JobApplication? selected;
    for (final a in apps) {
      if (a.id == _selected) selected = a;
    }
    if (wide && selected == null && shown.isNotEmpty) selected = shown.first;

    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search conversations'), isDense: true),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Wrap(spacing: 8, children: [
          ChoiceChip(label: Text(context.tr('All')), selected: !_unreadOnly, onSelected: (_) => setState(() => _unreadOnly = false)),
          ChoiceChip(label: Text(context.tr('Unread ({n})', {'n': unread})), selected: _unreadOnly, onSelected: (_) => setState(() => _unreadOnly = true)),
        ]),
      ),
      const SizedBox(height: 6),
      const Divider(height: 1),
      Expanded(
        child: widget.loading
            ? const LoadingState()
            : apps.isEmpty
                ? EmptyState(
                    icon: Icons.forum_outlined,
                    title: context.tr('No conversations yet'),
                    message: context.tr('A conversation starts for every job application.'),
                  )
                : shown.isEmpty
                    ? EmptyState(icon: Icons.filter_alt_off_outlined, title: context.tr('No conversations match'))
                    : ListView.separated(
                        itemCount: shown.length,
                        separatorBuilder: (context, index) => const Divider(height: 1, indent: 72),
                        itemBuilder: (context, i) => _ConversationTile(
                          app: shown[i],
                          selected: wide && shown[i].id == selected?.id,
                          onTap: () {
                            if (wide) {
                              setState(() => _selected = shown[i].id);
                            } else {
                              showChat(context, shown[i]);
                            }
                          },
                        ),
                      ),
      ),
    ]);

    final height = (MediaQuery.sizeOf(context).height - 170).clamp(480.0, 860.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        title: context.tr('Messages'),
        subtitle: context.tr('Chat about your applications. Messages can be translated with AI.'),
      ),
      const SizedBox(height: 16),
      SizedBox(
        height: height.toDouble(),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: wide
              ? Row(children: [
                  SizedBox(width: 340, child: list),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: selected == null
                        ? EmptyState(icon: Icons.chat_outlined, title: context.tr('Choose a conversation'))
                        : ChatView(key: ValueKey(selected.id), app: selected, mode: ChatMode.pane),
                  ),
                ])
              : list,
        ),
      ),
    ]);
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.app, required this.selected, required this.onTap});
  final JobApplication app;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final me = Session.instance.uid;
    final iAmStudent = me == app.studentId;
    final name = iAmStudent
        ? (app.companyName.isEmpty ? context.tr('Employer') : app.companyName)
        : (app.studentName.isEmpty ? context.tr('Applicant') : app.studentName);
    final unread = app.hasUnreadFor(me);
    final preview = app.lastMessageText == '🚫'
        ? context.tr('This message was deleted')
        : (app.lastMessageText.isEmpty ? context.tr('No messages yet') : app.lastMessageText);
    final mineLast = app.lastMessageBy == me && app.lastMessageText.isNotEmpty;
    return Material(
      color: selected ? context.appColors.softBlue : Colors.transparent,
      child: ListTile(
        onTap: onTap,
        leading: Badge(
          isLabelVisible: unread,
          smallSize: 11,
          child: UserAvatar(url: iAmStudent ? '' : app.studentPhotoUrl, name: name, radius: 22, icon: iAmStudent ? Icons.storefront : Icons.person),
        ),
        title: Row(children: [
          Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: unread ? FontWeight.w900 : FontWeight.w700))),
          if (app.lastMessageAt != null)
            Text(relativeDate(context, app.lastMessageAt), style: TextStyle(fontSize: 11, color: unread ? Palette.rose : context.appColors.muted)),
        ]),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(app.jobTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: context.colors.primary)),
          Text(
            '${mineLast ? '${context.tr('You')}: ' : ''}$preview',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w400, fontStyle: app.lastMessageText.isEmpty ? FontStyle.italic : null),
          ),
        ]),
      ),
    );
  }
}

/// Header icon (students) with the number of unread conversations.
class MessagesHeaderButton extends StatelessWidget {
  const MessagesHeaderButton({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StudentActivity.instance,
      builder: (context, _) {
        final n = unreadConversations(StudentActivity.instance.applicationsByJob.values, Session.instance.uid);
        return IconButton(
          tooltip: context.tr('Messages'),
          onPressed: () => AppNav.messages(context),
          icon: Badge(isLabelVisible: n > 0, label: Text('$n'), child: Icon(Icons.chat_bubble_outline, color: color)),
        );
      },
    );
  }
}
