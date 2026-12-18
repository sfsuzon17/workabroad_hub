import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../core/session.dart';
import '../models/job_application.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/chat_view.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/job_widgets.dart';
import '../widgets/site_frame.dart';

/// The signed-in student's applications, updated live when employers change
/// a status, schedule an interview or send a message.
class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key});

  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  late final Stream<List<JobApplication>> _apps = HubFirebaseService.instance.studentApplications();
  late final Stream<Map<String, String>> _notes = HubFirebaseService.instance.applicationNotes();
  String _status = 'All';

  static const _filters = ['All', 'Pending', 'Under Review', 'Shortlisted', 'Accepted', 'Rejected', 'Withdrawn'];

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SitePage(
      child: ContentWidth(
        maxWidth: 1000,
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: StreamBuilder<Map<String, String>>(
          stream: _notes,
          builder: (context, notesSnap) => StreamBuilder<List<JobApplication>>(
            stream: _apps,
            builder: (context, snap) {
              final all = snap.data ?? const <JobApplication>[];
              final notes = notesSnap.data ?? const <String, String>{};
              final shown = _status == 'All' ? all : all.where((a) => a.status == _status).toList();
              final upcoming = all.where((a) => a.interview != null && a.interview!.at.isAfter(DateTime.now()) && !a.isWithdrawn).toList()
                ..sort((a, b) => a.interview!.at.compareTo(b.interview!.at));
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SectionHeader(title: context.tr('Applications'), subtitle: context.tr('Track the status of every job you applied for.')),
                const SizedBox(height: 16),
                if (upcoming.isNotEmpty) ...[
                  _UpcomingInterviews(apps: upcoming),
                  const SizedBox(height: 16),
                ],
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final s in _filters)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${context.tr(s)} (${s == 'All' ? all.length : all.where((a) => a.status == s).length})'),
                          selected: _status == s,
                          onSelected: (_) => setState(() => _status = s),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 16),
                if (snap.hasError)
                  ErrorState(error: snap.error!)
                else if (!snap.hasData)
                  const LoadingState()
                else if (all.isEmpty)
                  EmptyState(
                    icon: Icons.assignment_outlined,
                    title: context.tr('You have not applied for any jobs yet'),
                    message: context.tr('Find a job you like and press Apply. It will appear here.'),
                    action: FilledButton(onPressed: () => AppNav.findJobs(context), child: Text(context.tr('Find Jobs'))),
                  )
                else if (shown.isEmpty)
                  EmptyState(icon: Icons.filter_alt_off_outlined, title: context.tr('No applications with this status'))
                else
                  for (var i = 0; i < shown.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FadeSlideIn(delay: (i % 8) * 40, child: _ApplicationTile(app: shown[i], note: notes[shown[i].id] ?? '')),
                    ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// Google Calendar link for an interview (opens a pre-filled event).
String calendarLink(JobApplication app, Interview iv) {
  String fmt(DateTime d) {
    final u = d.toUtc();
    return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}00Z';
  }

  final end = iv.at.add(const Duration(minutes: 30));
  final params = {
    'action': 'TEMPLATE',
    'text': 'Interview: ${app.jobTitle} (${app.companyName})',
    'dates': '${fmt(iv.at)}/${fmt(end)}',
    'details': [iv.mode, iv.note].where((e) => e.isNotEmpty).join('\n'),
    'location': iv.place,
  };
  return Uri.https('calendar.google.com', '/calendar/render', params).toString();
}

class _UpcomingInterviews extends StatelessWidget {
  const _UpcomingInterviews({required this.apps});
  final List<JobApplication> apps;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: Palette.fresh, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.event_available, color: Colors.white),
          const SizedBox(width: 8),
          Text(context.tr('Upcoming interviews'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
        ]),
        const SizedBox(height: 10),
        for (final a in apps)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(formatDateTime(a.interview!.at), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              Text('${a.jobTitle} • ${a.companyName}', style: const TextStyle(color: Colors.white)),
              Text('(${context.tr(a.interview!.mode)})', style: const TextStyle(color: Colors.white70)),
            ]),
          ),
      ]),
    );
  }
}

class _ApplicationTile extends StatelessWidget {
  const _ApplicationTile({required this.app, required this.note});
  final JobApplication app;
  final String note;

  static const _steps = ['Pending', 'Under Review', 'Shortlisted', 'Accepted'];

  Future<void> _withdraw(BuildContext context) async {
    final ok = await confirmDialog(
      context,
      title: context.tr('Withdraw this application?'),
      message: context.tr('The employer will be told that you withdrew. You cannot apply to this job again.'),
      confirmLabel: context.tr('Withdraw'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await HubFirebaseService.instance.withdrawApplication(app);
      if (context.mounted) showSnack(context, context.tr('Application withdrawn.'));
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
    }
  }

  Future<void> _editNote(BuildContext context) async {
    final controller = TextEditingController(text: note);
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.sticky_note_2_outlined),
        title: Text(context.tr('Private note')),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(context.tr('Only you can see this note.'), style: TextStyle(color: context.appColors.muted)),
            const SizedBox(height: 12),
            TextField(controller: controller, maxLines: 5, maxLength: 1000, autofocus: true,
                decoration: InputDecoration(hintText: context.tr('e.g. Interview went well, they will call on Friday'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(context.tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(context.tr('Save'))),
        ],
      ),
    );
    final text = controller.text;
    controller.dispose();
    if (save != true || !context.mounted) return;
    try {
      await HubFirebaseService.instance.saveApplicationNote(app.id, text);
      if (context.mounted) showSnack(context, context.tr('Note saved.'));
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    final rejected = app.status == 'Rejected';
    final stepIndex = _steps.indexOf(app.status);
    final iv = app.interview;
    final unread = app.hasUnreadFor(Session.instance.uid);
    return HoverCard(
      onTap: () => openJobById(context, app.jobId),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GradientIcon(icon: JobCategory.iconFor(app.category), gradient: Palette.categoryGradient(app.category), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.jobTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              Text(app.companyName, style: TextStyle(color: muted)),
              const SizedBox(height: 6),
              Wrap(spacing: 14, runSpacing: 4, children: [
                if (app.location.isNotEmpty) _meta(context, Icons.location_on_outlined, app.location),
                if (app.salary.isNotEmpty) _meta(context, Icons.payments_outlined, app.salary),
                _meta(context, Icons.event_outlined, context.tr('Applied {date}', {'date': formatDate(app.appliedAt)})),
                if (app.updatedAt != null) _meta(context, Icons.update, context.tr('Updated {date}', {'date': relativeDate(context, app.updatedAt)})),
              ]),
            ]),
          ),
          StatusChip(app.status),
        ]),
        const SizedBox(height: 14),
        if (app.isWithdrawn)
          Text(context.tr('You withdrew this application.'), style: TextStyle(color: muted, fontSize: 13))
        else if (rejected)
          Text(context.tr('The employer decided not to move forward with this application.'), style: TextStyle(color: context.appColors.danger, fontSize: 13))
        else
          Row(children: [
            for (var i = 0; i < _steps.length; i++) ...[
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    height: 6,
                    decoration: BoxDecoration(
                      gradient: i <= stepIndex ? Palette.brand : null,
                      color: i <= stepIndex ? null : context.appColors.border,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(context.tr(_steps[i]), style: TextStyle(fontSize: 11, color: i <= stepIndex ? null : muted)),
                ]),
              ),
              if (i < _steps.length - 1) const SizedBox(width: 6),
            ],
          ]),
        if (iv != null && !app.isWithdrawn) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Palette.teal.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Palette.teal.withValues(alpha: 0.4)),
            ),
            child: Wrap(spacing: 12, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Icon(Icons.event_available, color: Palette.teal),
              Text(context.tr('Interview: {date}', {'date': formatDateTime(iv.at)}), style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(context.tr(iv.mode)),
              if (iv.place.isNotEmpty) SelectableText(iv.place),
              if (iv.note.isNotEmpty) Text(iv.note, style: TextStyle(color: muted)),
              TextButton.icon(
                onPressed: () => openLink(context, calendarLink(app, iv)),
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(context.tr('Add to Google Calendar')),
              ),
            ]),
          ),
        ],
        if (unread && app.lastMessageText.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.mark_chat_unread_outlined, size: 16, color: Palette.rose),
            const SizedBox(width: 6),
            Expanded(child: Text(app.lastMessageText, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ],
        if (note.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Palette.amber.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
            child: Text('📝 $note', style: const TextStyle(fontSize: 13)),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChatButton(app: app),
          OutlinedButton.icon(
            onPressed: () => _editNote(context),
            icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
            label: Text(context.tr(note.isEmpty ? 'Add note' : 'Edit note')),
          ),
          if (app.canWithdraw)
            TextButton.icon(
              onPressed: () => _withdraw(context),
              icon: Icon(Icons.undo, size: 18, color: context.appColors.danger),
              label: Text(context.tr('Withdraw'), style: TextStyle(color: context.appColors.danger)),
            ),
        ]),
      ]),
    );
  }

  Widget _meta(BuildContext context, IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: context.appColors.muted),
        const SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 12.5, color: context.appColors.muted)),
      ]);
}
