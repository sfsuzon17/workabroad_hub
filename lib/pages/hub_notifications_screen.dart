import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_preferences.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/common.dart';
import '../widgets/site_frame.dart';
import '../widgets/support_chat.dart';

/// Localised title/body for a notification document.
(String, String) notificationText(BuildContext context, Map<String, dynamic> d) {
  final type = (d['type'] ?? '').toString();
  final job = (d['jobTitle'] ?? '').toString();
  switch (type) {
    case 'application_status':
      if (job.isNotEmpty) {
        return (context.tr('Application status updated'),
            context.tr('Your application for {job} is now {status}.', {'job': job, 'status': context.tr((d['status'] ?? '').toString())}));
      }
    case 'new_application':
      if (job.isNotEmpty) {
        return (context.tr('New application received'),
            context.tr('{name} applied for {job}.', {'name': (d['actorName'] ?? '').toString(), 'job': job}));
      }
    case 'job_published':
      if (job.isNotEmpty) return (context.tr('Job published'), context.tr('{job} is now live.', {'job': job}));
    case 'support_reply':
      return (context.tr('Reply from WorkAbroad Hub'), (d['body'] ?? '').toString());
    case 'application_withdrawn':
      if (job.isNotEmpty) {
        return (context.tr('Application withdrawn'),
            context.tr('{name} withdrew their application for {job}.', {'name': (d['actorName'] ?? '').toString(), 'job': job}));
      }
    case 'interview':
      if (job.isNotEmpty) {
        if (d['cancelled'] == true) {
          return (context.tr('Interview cancelled'), context.tr('The interview for {job} was cancelled.', {'job': job}));
        }
        return (context.tr('Interview scheduled'),
            context.tr('Interview for {job} on {date}.', {'job': job, 'date': formatDateTime(parseDate(d['interviewAt']))}));
      }
    case 'message':
      if (job.isNotEmpty) {
        return (context.tr('New message from {name}', {'name': (d['actorName'] ?? '').toString()}),
            '${(d['body'] ?? '').toString()}\n${context.tr('About: {job}', {'job': job})}');
      }
  }
  return (context.tr((d['title'] ?? '').toString()), (d['body'] ?? '').toString());
}

IconData notificationIcon(String type) {
  switch (type) {
    case 'application_status':
      return Icons.assignment_turned_in_outlined;
    case 'new_application':
      return Icons.person_add_alt_1_outlined;
    case 'job_published':
      return Icons.campaign_outlined;
    case 'application_withdrawn':
      return Icons.undo;
    case 'support_reply':
      return Icons.support_agent;
    case 'interview':
      return Icons.event_available_outlined;
    case 'message':
      return Icons.chat_bubble_outline;
    default:
      return Icons.notifications_none;
  }
}

/// Notification list for students (as a page) and employers (embedded in the
/// portal). [onOpen] decides where a tapped notification leads.
class HubNotificationsScreen extends StatefulWidget {
  const HubNotificationsScreen({super.key, this.embedded = false, this.onOpen});
  final bool embedded;
  final void Function(String type, String? relatedId)? onOpen;

  @override
  State<HubNotificationsScreen> createState() => _HubNotificationsScreenState();
}

class _HubNotificationsScreenState extends State<HubNotificationsScreen> {
  late final Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _stream = HubFirebaseService.instance.notifications();
  bool _unreadOnly = false;
  bool _marking = false;

  Future<void> _markAll() async {
    setState(() => _marking = true);
    try {
      await HubFirebaseService.instance.markAllNotificationsRead();
      if (mounted) showSnack(context, context.tr('All notifications marked as read.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _marking = false);
    }
  }

  Future<void> _open(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final d = doc.data();
    if (d['read'] != true) {
      try {
        await HubFirebaseService.instance.markNotificationRead(doc.id);
      } catch (e) {
        if (mounted) showSnack(context, friendlyError(context, e), error: true);
      }
    }
    if (!mounted) return;
    final type = (d['type'] ?? '').toString();
    final related = d['relatedId']?.toString();
    if (type == 'support_reply') {
      showSupportChat(context);
    } else if (widget.onOpen != null) {
      widget.onOpen!(type, related);
    } else if (type == 'application_status' || type == 'interview' || type == 'message') {
      AppNav.applications(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) => StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        stream: _stream,
        builder: (context, snap) {
          final docs = (snap.data ?? const [])
              .where((d) => AppPreferences.instance.showsNotificationType((d.data()['type'] ?? '').toString()))
              .toList();
          final unread = docs.where((d) => d.data()['read'] != true).length;
          final shown = _unreadOnly ? docs.where((d) => d.data()['read'] != true).toList() : docs;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionHeader(
              title: context.tr('Notifications'),
              subtitle: context.tr('{n} unread', {'n': unread}),
              trailing: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                FilterChip(
                  label: Text(context.tr('Unread only')),
                  selected: _unreadOnly,
                  onSelected: (v) => setState(() => _unreadOnly = v),
                ),
                OutlinedButton.icon(
                  onPressed: unread == 0 || _marking ? null : _markAll,
                  icon: const Icon(Icons.done_all),
                  label: Text(context.tr('Mark all as read')),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            if (snap.hasError)
              ErrorState(error: snap.error!)
            else if (!snap.hasData)
              const LoadingState()
            else if (shown.isEmpty)
              EmptyState(
                icon: Icons.notifications_off_outlined,
                title: context.tr(_unreadOnly ? 'No unread notifications' : 'No notifications yet'),
                message: context.tr('Updates about your jobs and applications will appear here.'),
              )
            else
              for (final doc in shown) Padding(padding: const EdgeInsets.only(bottom: 8), child: _tile(context, doc)),
          ]);
        },
      ),
    );

    if (widget.embedded) return content;
    return SitePage(
      child: ContentWidth(
        maxWidth: 860,
        padding: EdgeInsets.fromLTRB(Breakpoints.isMobile(context) ? 16 : 28, 28, Breakpoints.isMobile(context) ? 16 : 28, 0),
        child: content,
      ),
    );
  }

  Widget _tile(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final read = d['read'] == true;
    final (title, body) = notificationText(context, d);
    final type = (d['type'] ?? '').toString();
    return Card(
      color: read ? null : context.appColors.softBlue,
      child: ListTile(
        onTap: () => _open(doc),
        leading: CircleAvatar(
          backgroundColor: context.colors.primary.withValues(alpha: 0.12),
          child: Icon(notificationIcon(type), color: context.colors.primary),
        ),
        title: Text(title, style: TextStyle(fontWeight: read ? FontWeight.w500 : FontWeight.w800)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (body.isNotEmpty) Text(body),
          const SizedBox(height: 2),
          Text(formatDateTime(parseDate(d['createdAt'])), style: TextStyle(fontSize: 11.5, color: context.appColors.muted)),
        ]),
        trailing: read
            ? null
            : IconButton(
                tooltip: context.tr('Mark as read'),
                icon: Icon(Icons.circle, size: 12, color: context.colors.primary),
                onPressed: () async {
                  try {
                    await HubFirebaseService.instance.markNotificationRead(doc.id);
                  } catch (e) {
                    if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
                  }
                },
              ),
      ),
    );
  }
}
