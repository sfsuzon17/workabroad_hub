import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../core/session.dart';
import '../models/job_application.dart';
import '../portal/employer_portal.dart';
import '../portal/employer_store.dart';
import '../services/download/download.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/chat_view.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';

/// Tags employers can put on applicants (stored privately per employer).
const kApplicantTags = <String>['Top pick', 'Interview', 'Backup', 'Good Korean', 'Weekend OK', 'Experienced'];

/// Default decision messages. {name}, {job} and {company} are filled in.
const kDefaultTemplates = <String, String>{
  'Shortlisted': 'Hi {name}, thank you for applying for {job}. We would like to get to know you better and have shortlisted your application. We will contact you about the next step soon. – {company}',
  'Accepted': 'Hi {name}, congratulations! We are happy to offer you the {job} position. Please reply here so we can arrange your first day and the contract. – {company}',
  'Rejected': 'Hi {name}, thank you for your interest in {job}. After careful review we have decided to move forward with other applicants. We wish you the best in your search. – {company}',
};

/// Applications to the employer's own jobs. Firestore rules only return
/// applications whose `employerId` is the signed-in employer.
class EmployerApplicantsScreen extends StatefulWidget {
  const EmployerApplicantsScreen({super.key, this.initialJobId});
  final String? initialJobId;

  @override
  State<EmployerApplicantsScreen> createState() => _EmployerApplicantsScreenState();
}

class _EmployerApplicantsScreenState extends State<EmployerApplicantsScreen> {
  final _search = TextEditingController();
  late String _job = widget.initialJobId ?? '';
  String _status = 'All';
  String _sort = 'newest';
  String _tag = '';
  Map<String, Map<String, dynamic>> _meta = const {};
  StreamSubscription<Map<String, Map<String, dynamic>>>? _metaSub;

  static const _statuses = ['All', 'Pending', 'Under Review', 'Shortlisted', 'Accepted', 'Rejected', 'Withdrawn'];

  @override
  void initState() {
    super.initState();
    _metaSub = HubFirebaseService.instance.applicantMeta().listen((m) {
      if (mounted) setState(() => _meta = m);
    }, onError: (Object e) => debugPrint('Applicant meta error: $e'));
  }

  @override
  void dispose() {
    _metaSub?.cancel();
    _search.dispose();
    super.dispose();
  }

  int _stars(String appId) => (_meta[appId]?['stars'] as num?)?.toInt() ?? 0;
  List<String> _tags(String appId) => ((_meta[appId]?['tags'] as List?) ?? const []).map((e) => e.toString()).toList();

  Future<void> _export(List<JobApplication> apps) async {
    String cell(Object? v) {
      final t = (v ?? '').toString().replaceAll('"', '""');
      return '"$t"';
    }

    final header = ['Name', 'Email', 'Phone', 'University', 'Major', 'Korean', 'English', 'Job', 'Status', 'Applied', 'Rating', 'Tags', 'Interview', 'Profile %'];
    final lines = <String>[
      header.map(cell).join(','),
      for (final a in apps)
        [
          a.studentName,
          a.studentEmail,
          a.studentPhone,
          a.studentUniversity,
          a.studentMajor,
          a.studentKorean,
          a.studentEnglish,
          a.jobTitle,
          a.status,
          formatDateTime(a.appliedAt),
          _stars(a.id),
          _tags(a.id).join('; '),
          a.interview == null ? '' : formatDateTime(a.interview!.at),
          a.profileCompleteness ?? '',
        ].map(cell).join(','),
    ];
    // BOM so Excel shows Korean names correctly.
    final csv = '﻿${lines.join('\r\n')}';
    final name = 'applicants_${formatDate(DateTime.now())}.csv';
    final ok = await downloadBytes(Uint8List.fromList(utf8.encode(csv)), name, 'text/csv;charset=utf-8');
    if (!mounted) return;
    if (ok) {
      showSnack(context, context.tr('Downloaded {file}.', {'file': name}));
    } else {
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) showSnack(context, context.tr('CSV copied to the clipboard.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = EmployerNav.of(context).store;
    if (store.error != null && store.applications == null) return ErrorState(error: store.error!);
    if (store.applications == null) return const LoadingState();
    final all = store.applications!;

    // Job filter options: the employer's jobs plus titles of any deleted jobs
    // that still have applications.
    final jobOptions = <String, String>{for (final j in store.jobs ?? const []) j.id: j.title};
    for (final a in all) {
      jobOptions.putIfAbsent(a.jobId, () => a.jobTitle);
    }
    if (_job.isNotEmpty && !jobOptions.containsKey(_job)) _job = '';

    final q = _search.text.trim().toLowerCase();
    final byJob = _job.isEmpty ? all : all.where((a) => a.jobId == _job).toList();
    final shown = byJob.where((a) {
      if (_status != 'All' && a.status != _status) return false;
      if (_tag.isNotEmpty && !_tags(a.id).contains(_tag)) return false;
      if (q.isEmpty) return true;
      return [a.studentName, a.studentEmail, a.studentUniversity, a.studentSkills, a.jobTitle].join(' ').toLowerCase().contains(q);
    }).toList();
    switch (_sort) {
      case 'rating':
        shown.sort((a, b) => _stars(b.id).compareTo(_stars(a.id)));
      case 'profile':
        shown.sort((a, b) => (b.profileCompleteness ?? 0).compareTo(a.profileCompleteness ?? 0));
      case 'messages':
        shown.sort((a, b) => (b.lastMessageAt ?? DateTime(1970)).compareTo(a.lastMessageAt ?? DateTime(1970)));
      default:
        break; // newest first already
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        title: context.tr('Applicants'),
        subtitle: context.tr('{n} applications in total', {'n': all.length}),
        trailing: OutlinedButton.icon(
          onPressed: shown.isEmpty ? null : () => _export(shown),
          icon: const Icon(Icons.download_outlined),
          label: Text(context.tr('Export CSV')),
        ),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 12, runSpacing: 12, children: [
        SizedBox(
          width: 260,
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search name, university or skills')),
          ),
        ),
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<String>(
            initialValue: _job,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('Job')),
            items: [
              DropdownMenuItem(value: '', child: Text(context.tr('All jobs'))),
              for (final e in jobOptions.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _job = v ?? ''),
          ),
        ),
        SizedBox(
          width: 180,
          child: DropdownButtonFormField<String>(
            initialValue: _tag,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('Tag')),
            items: [
              DropdownMenuItem(value: '', child: Text(context.tr('All tags'))),
              for (final t in kApplicantTags) DropdownMenuItem(value: t, child: Text(context.tr(t))),
            ],
            onChanged: (v) => setState(() => _tag = v ?? ''),
          ),
        ),
        SizedBox(
          width: 200,
          child: DropdownButtonFormField<String>(
            initialValue: _sort,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('Sort by')),
            items: [
              DropdownMenuItem(value: 'newest', child: Text(context.tr('Newest'))),
              DropdownMenuItem(value: 'rating', child: Text(context.tr('Highest rating'))),
              DropdownMenuItem(value: 'profile', child: Text(context.tr('Most complete profile'))),
              DropdownMenuItem(value: 'messages', child: Text(context.tr('Latest message'))),
            ],
            onChanged: (v) => setState(() => _sort = v ?? 'newest'),
          ),
        ),
      ]),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final s in _statuses)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${context.tr(s)} (${s == 'All' ? byJob.length : byJob.where((a) => a.status == s).length})'),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 16),
      if (all.isEmpty)
        Card(
          child: EmptyState(
            icon: Icons.people_outline,
            title: context.tr('No applications yet'),
            message: context.tr('When students apply to your jobs, they will appear here.'),
          ),
        )
      else if (shown.isEmpty)
        EmptyState(icon: Icons.filter_alt_off_outlined, title: context.tr('No applicants match these filters'))
      else
        for (var i = 0; i < shown.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FadeSlideIn(
              delay: (i % 10) * 30,
              child: _ApplicantRow(
                app: shown[i],
                store: store,
                stars: _stars(shown[i].id),
                tags: _tags(shown[i].id),
                meta: () => _meta,
              ),
            ),
          ),
    ]);
  }
}

class _ApplicantRow extends StatelessWidget {
  const _ApplicantRow({required this.app, required this.store, required this.stars, required this.tags, required this.meta});
  final JobApplication app;
  final EmployerStore store;
  final int stars;
  final List<String> tags;
  final Map<String, Map<String, dynamic>> Function() meta;

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    final unread = app.hasUnreadFor(Session.instance.uid);
    return HoverCard(
      onTap: () => showDialog<void>(context: context, builder: (_) => _ApplicantDialog(applicationId: app.id, store: store, meta: meta)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Badge(isLabelVisible: unread, smallSize: 12, child: UserAvatar(url: app.studentPhotoUrl, name: app.studentName, radius: 24)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(app.studentName.isEmpty ? context.tr('Applicant') : app.studentName, style: const TextStyle(fontWeight: FontWeight.w800)),
              if (app.profileCompleteness != null) _CompletenessBadge(value: app.profileCompleteness!),
              if (unread) PillBadge(label: context.tr('New message'), color: Palette.rose, icon: Icons.chat_bubble),
            ]),
            const SizedBox(height: 2),
            Text(context.tr('Applied for {job}', {'job': app.jobTitle}), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
            const SizedBox(height: 4),
            Wrap(spacing: 14, runSpacing: 4, children: [
              if (app.studentUniversity.isNotEmpty) Text(app.studentUniversity, style: TextStyle(fontSize: 12, color: muted)),
              if (app.studentKorean.isNotEmpty) Text('${context.tr('Korean')}: ${context.tr(app.studentKorean)}', style: TextStyle(fontSize: 12, color: muted)),
              Text(formatDate(app.appliedAt), style: TextStyle(fontSize: 12, color: muted)),
              if (app.interview != null)
                Text('📅 ${formatDateTime(app.interview!.at)}', style: const TextStyle(fontSize: 12, color: Palette.teal, fontWeight: FontWeight.w700)),
            ]),
            if (tags.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (var i = 0; i < tags.length; i++) PillBadge(label: context.tr(tags[i]), color: Palette.accents[kApplicantTags.indexOf(tags[i]).clamp(0, 7).toInt()]),
              ]),
            ],
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          StatusChip(app.status),
          const SizedBox(height: 6),
          StarRating(
            value: stars,
            size: 18,
            onChanged: (v) => HubFirebaseService.instance.setApplicantMeta(app.id, stars: v),
          ),
        ]),
      ]),
    );
  }
}

class _CompletenessBadge extends StatelessWidget {
  const _CompletenessBadge({required this.value});
  final int value;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final color = value >= 80 ? c.success : (value >= 50 ? c.warning : c.danger);
    return Tooltip(
      message: context.tr('Profile completeness when they applied'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(context.tr('Profile {n}%', {'n': value}), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
      ),
    );
  }
}

/// Full applicant details with interview, chat, rating, tags and status
/// actions. Reads the application from the live store so it stays current.
class _ApplicantDialog extends StatefulWidget {
  const _ApplicantDialog({required this.applicationId, required this.store, required this.meta});
  final String applicationId;
  final EmployerStore store;
  final Map<String, Map<String, dynamic>> Function() meta;

  @override
  State<_ApplicantDialog> createState() => _ApplicantDialogState();
}

class _ApplicantDialogState extends State<_ApplicantDialog> {
  bool _busy = false;
  late int _stars = (widget.meta()[widget.applicationId]?['stars'] as num?)?.toInt() ?? 0;
  late final Set<String> _tags = {
    ...((widget.meta()[widget.applicationId]?['tags'] as List?) ?? const []).map((e) => e.toString()),
  };

  Future<void> _decide(JobApplication app, String status) async {
    if (status == app.status) return;
    String? message;
    if (kDefaultTemplates.containsKey(status)) {
      final result = await showDialog<_Decision>(
        context: context,
        builder: (_) => _DecisionDialog(app: app, status: status, store: widget.store),
      );
      if (result == null || !mounted) return;
      message = result.send ? result.message : null;
    }
    setState(() => _busy = true);
    try {
      final closed = await HubFirebaseService.instance.updateApplicationStatus(app.id, status);
      if (message != null && message.trim().isNotEmpty) {
        await HubFirebaseService.instance.sendMessage(app, message);
      }
      if (!mounted) return;
      showSnack(context, context.tr('Status updated to {status}.', {'status': context.tr(status)}));
      if (closed) showSnack(context, context.tr('All vacancies are filled, so the job was closed automatically.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _interview(JobApplication app) async {
    final result = await showDialog<_InterviewResult>(context: context, builder: (_) => _InterviewDialog(existing: app.interview));
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await HubFirebaseService.instance.setInterview(app, at: result.cancel ? null : result.at, mode: result.mode, place: result.place, note: result.note);
      if (mounted) showSnack(context, context.tr(result.cancel ? 'Interview cancelled.' : 'Interview saved. The applicant was notified.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _setStars(int v) {
    setState(() => _stars = v);
    HubFirebaseService.instance.setApplicantMeta(widget.applicationId, stars: v);
  }

  void _toggleTag(String t) {
    setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t));
    HubFirebaseService.instance.setApplicantMeta(widget.applicationId, tags: _tags.toList());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        JobApplication? app;
        for (final a in widget.store.applications ?? const <JobApplication>[]) {
          if (a.id == widget.applicationId) app = a;
        }
        if (app == null) {
          return AlertDialog(
            content: Text(context.tr('This application is no longer available.')),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Close')))],
          );
        }
        return _content(context, app);
      },
    );
  }

  Widget _content(BuildContext context, JobApplication app) {
    final history = (widget.store.applications ?? const <JobApplication>[])
        .where((a) => a.studentId == app.studentId && a.id != app.id)
        .toList();
    final skills = app.studentSkills.split(RegExp(r'[,;/\n]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    final locked = app.isWithdrawn;

    Widget actionButton(String status, IconData icon, String label) => OutlinedButton.icon(
          onPressed: _busy || locked || app.status == status ? null : () => _decide(app, status),
          icon: Icon(icon, size: 18, color: app.status == status || locked ? null : StatusChip.colorFor(context, status)),
          label: Text(context.tr(label)),
        );

    final info = <Widget>[
      InfoTile(icon: Icons.work_outline, label: context.tr('Applied job'), value: app.jobTitle),
      InfoTile(icon: Icons.event_outlined, label: context.tr('Application date'), value: formatDateTime(app.appliedAt)),
      InfoTile(icon: Icons.school_outlined, label: context.tr('University'), value: app.studentUniversity),
      InfoTile(icon: Icons.menu_book_outlined, label: context.tr('Department or major'), value: app.studentMajor),
      InfoTile(icon: Icons.translate, label: context.tr('Korean level'), value: context.tr(app.studentKorean)),
      InfoTile(icon: Icons.language, label: context.tr('English level'), value: context.tr(app.studentEnglish)),
      InfoTile(icon: Icons.schedule, label: context.tr('Preferred time of day'), value: context.tr(app.studentAvailability)),
      InfoTile(icon: Icons.email_outlined, label: context.tr('Email'), value: app.studentEmail),
      if (app.studentPhone.isNotEmpty) InfoTile(icon: Icons.phone_outlined, label: context.tr('Phone number'), value: app.studentPhone),
    ];

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 860),
        child: Column(children: [
          Container(
            decoration: BoxDecoration(gradient: Palette.categoryGradient(app.category)),
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: UserAvatar(url: app.studentPhotoUrl, name: app.studentName, radius: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(app.studentName.isEmpty ? context.tr('Applicant') : app.studentName,
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    StatusChip(app.status),
                    if (app.profileCompleteness != null) _CompletenessBadge(value: app.profileCompleteness!),
                  ]),
                ]),
              ),
              IconButton(tooltip: context.tr('Close'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 16, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(context.tr('Your rating'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  StarRating(value: _stars, onChanged: _setStars, size: 24),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in kApplicantTags)
                    FilterChip(
                      label: Text(context.tr(t)),
                      selected: _tags.contains(t),
                      onSelected: (_) => _toggleTag(t),
                    ),
                ]),
                const SizedBox(height: 4),
                Text(context.tr('Ratings and tags are private to you.'), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
                const SizedBox(height: 18),
                LayoutBuilder(builder: (context, c) {
                  final cols = c.maxWidth > 500 ? 2 : 1;
                  final w = (c.maxWidth - 16 * (cols - 1)) / cols;
                  return Wrap(spacing: 16, runSpacing: 14, children: [for (final i in info) SizedBox(width: w, child: i)]);
                }),
                if (app.answers.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(context.tr('Answers to your questions'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  for (final a in app.answers)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: context.appColors.softBlue, borderRadius: BorderRadius.circular(12)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a.question, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(a.answer.isEmpty ? '-' : a.answer),
                      ]),
                    ),
                ],
                if (skills.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(context.tr('Skills'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final s in skills) Chip(label: Text(s), visualDensity: VisualDensity.compact)]),
                ],
                if (app.studentExperience.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(context.tr('Work experience'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(app.studentExperience, style: const TextStyle(height: 1.5)),
                ],
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Palette.teal.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Palette.teal.withValues(alpha: 0.35)),
                  ),
                  child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    const Icon(Icons.event_available, color: Palette.teal),
                    Text(
                      app.interview == null
                          ? context.tr('No interview scheduled')
                          : context.tr('Interview: {date}', {'date': formatDateTime(app.interview!.at)}),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    if (app.interview != null) Text('${context.tr(app.interview!.mode)} • ${app.interview!.place}'),
                    FilledButton.tonalIcon(
                      onPressed: _busy || locked ? null : () => _interview(app),
                      icon: Icon(app.interview == null ? Icons.add : Icons.edit_calendar_outlined, size: 18),
                      label: Text(context.tr(app.interview == null ? 'Schedule interview' : 'Change interview')),
                    ),
                  ]),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  ChatButton(app: app),
                  if (app.resumeUrl.isNotEmpty)
                    FilledButton.tonalIcon(
                      onPressed: () => openLink(context, app.resumeUrl),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(context.tr('Open résumé')),
                    ),
                  if (app.studentEmail.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => openLink(context, 'mailto:${app.studentEmail}?subject=${Uri.encodeComponent(app.jobTitle)}'),
                      icon: const Icon(Icons.mail_outline),
                      label: Text(context.tr('Email applicant')),
                    ),
                ]),
                if (history.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text(context.tr('Other applications to your jobs'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  for (final h in history)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(JobCategory.iconFor(h.category), color: Palette.category(h.category)),
                      title: Text(h.jobTitle),
                      subtitle: Text(formatDate(h.appliedAt)),
                      trailing: StatusChip(h.status, dense: true),
                    ),
                ],
                const SizedBox(height: 10),
                Text(
                  context.tr(locked ? 'The applicant withdrew this application.' : 'Only the details the student shared when applying are shown.'),
                  style: TextStyle(fontSize: 12, color: context.appColors.muted),
                ),
              ]),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
              if (_busy) const Padding(padding: EdgeInsets.all(8), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
              actionButton('Under Review', Icons.manage_search, 'Mark Under Review'),
              actionButton('Shortlisted', Icons.star_outline, 'Shortlist'),
              actionButton('Accepted', Icons.check_circle_outline, 'Accept'),
              actionButton('Rejected', Icons.cancel_outlined, 'Reject'),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ Decisions

class _Decision {
  const _Decision(this.message, this.send);
  final String message;
  final bool send;
}

/// Confirms a status change and lets the employer edit the message that is
/// sent to the applicant in chat. The text can be saved as a template.
class _DecisionDialog extends StatefulWidget {
  const _DecisionDialog({required this.app, required this.status, required this.store});
  final JobApplication app;
  final String status;
  final EmployerStore store;

  @override
  State<_DecisionDialog> createState() => _DecisionDialogState();
}

class _DecisionDialogState extends State<_DecisionDialog> {
  late final TextEditingController _text;
  bool _send = true;
  bool _saveTemplate = false;

  String get _template {
    final saved = widget.store.profile['templates'];
    if (saved is Map && (saved[widget.status] ?? '').toString().trim().isNotEmpty) return saved[widget.status].toString();
    return kDefaultTemplates[widget.status] ?? '';
  }

  @override
  void initState() {
    super.initState();
    final app = widget.app;
    _text = TextEditingController(
      text: _template
          .replaceAll('{name}', app.studentName.isEmpty ? 'there' : app.studentName)
          .replaceAll('{job}', app.jobTitle)
          .replaceAll('{company}', widget.store.companyName.isEmpty ? app.companyName : widget.store.companyName),
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_saveTemplate) {
      final app = widget.app;
      var t = _text.text;
      if (app.studentName.isNotEmpty) t = t.replaceAll(app.studentName, '{name}');
      if (app.jobTitle.isNotEmpty) t = t.replaceAll(app.jobTitle, '{job}');
      try {
        await HubFirebaseService.instance.saveTemplate(widget.status, t);
      } catch (e) {
        debugPrint('Template not saved: $e');
      }
    }
    if (mounted) Navigator.pop(context, _Decision(_text.text, _send));
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final title = switch (status) {
      'Accepted' => 'Accept this applicant?',
      'Rejected' => 'Reject this applicant?',
      _ => 'Shortlist this applicant?',
    };
    return AlertDialog(
      title: Text(context.tr(title)),
      content: SizedBox(
        width: 480,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr('{name} will be notified that their application is now {status}.',
              {'name': widget.app.studentName.isEmpty ? context.tr('The applicant') : widget.app.studentName, 'status': context.tr(status)})),
          const SizedBox(height: 14),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _send,
            onChanged: (v) => setState(() => _send = v ?? true),
            title: Text(context.tr('Also send this message in chat')),
          ),
          TextField(
            controller: _text,
            enabled: _send,
            maxLines: 6,
            maxLength: 2000,
            decoration: InputDecoration(labelText: context.tr('Message')),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _saveTemplate,
            onChanged: _send ? (v) => setState(() => _saveTemplate = v ?? false) : null,
            title: Text(context.tr('Save as my template for this status')),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel'))),
        FilledButton(
          style: status == 'Rejected' ? FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError) : null,
          onPressed: _confirm,
          child: Text(context.tr(switch (status) { 'Accepted' => 'Accept', 'Rejected' => 'Reject', _ => 'Shortlist' })),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Interviews

class _InterviewResult {
  const _InterviewResult({this.at, this.mode = 'In person', this.place = '', this.note = '', this.cancel = false});
  final DateTime? at;
  final String mode;
  final String place;
  final String note;
  final bool cancel;
}

class _InterviewDialog extends StatefulWidget {
  const _InterviewDialog({this.existing});
  final Interview? existing;

  @override
  State<_InterviewDialog> createState() => _InterviewDialogState();
}

class _InterviewDialogState extends State<_InterviewDialog> {
  static const _modes = ['In person', 'Video call', 'Phone'];
  late DateTime? _date = widget.existing?.at;
  late TimeOfDay _time = widget.existing == null ? const TimeOfDay(hour: 14, minute: 0) : TimeOfDay.fromDateTime(widget.existing!.at);
  late String _mode = _modes.contains(widget.existing?.mode) ? widget.existing!.mode : 'In person';
  late final _place = TextEditingController(text: widget.existing?.place ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');

  @override
  void dispose() {
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final now = DateTime.now();
    return AlertDialog(
      icon: const Icon(Icons.event_available),
      title: Text(context.tr(widget.existing == null ? 'Schedule interview' : 'Change interview')),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date != null && _date!.isAfter(now) ? _date! : now.add(const Duration(days: 1)),
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: now.add(const Duration(days: 180)),
                    );
                    if (d != null) setState(() => _date = d);
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(_date == null ? context.tr('Select date') : formatDate(_date)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: _time);
                    if (t != null) setState(() => _time = t);
                  },
                  icon: const Icon(Icons.schedule),
                  label: Text(loc.formatTimeOfDay(_time, alwaysUse24HourFormat: true)),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: [for (final m in _modes) ButtonSegment(value: m, label: Text(context.tr(m)))],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _place,
              decoration: InputDecoration(
                labelText: context.tr(_mode == 'In person' ? 'Address' : (_mode == 'Video call' ? 'Video link' : 'Phone number')),
              ),
            ),
            const SizedBox(height: 12),
            TextField(controller: _note, maxLines: 2, decoration: InputDecoration(labelText: context.tr('Note for the applicant (optional)'))),
          ]),
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: () => Navigator.pop(context, const _InterviewResult(cancel: true)),
            child: Text(context.tr('Cancel interview'), style: TextStyle(color: context.colors.error)),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Close'))),
        FilledButton(
          onPressed: _date == null
              ? null
              : () {
                  final at = DateTime(_date!.year, _date!.month, _date!.day, _time.hour, _time.minute);
                  Navigator.pop(context, _InterviewResult(at: at, mode: _mode, place: _place.text, note: _note.text));
                },
          child: Text(context.tr('Save')),
        ),
      ],
    );
  }
}
