import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../models/job.dart';
import '../portal/employer_portal.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/common.dart';
import '../widgets/job_widgets.dart';
import 'employer_post_job_screen.dart';

/// The employer's own jobs with search, filters, sorting and actions.
class EmployerMyJobsScreen extends StatefulWidget {
  const EmployerMyJobsScreen({super.key});

  @override
  State<EmployerMyJobsScreen> createState() => _EmployerMyJobsScreenState();
}

class _EmployerMyJobsScreenState extends State<EmployerMyJobsScreen> {
  static const _pageSize = 10;
  final _search = TextEditingController();
  String _category = '';
  String _status = '';
  String _sort = 'newest';
  int _visible = _pageSize;
  final Set<String> _busy = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(Job job, Future<void> Function() action, String success) async {
    setState(() => _busy.add(job.id));
    try {
      await action();
      if (mounted) showSnack(context, context.tr(success));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(job.id));
    }
  }

  Future<void> _onAction(Job job, String action) async {
    final s = HubFirebaseService.instance;
    final nav = EmployerNav.of(context);
    switch (action) {
      case 'view':
        await showJobDetails(context, job);
      case 'edit':
        await EmployerPostJobScreen.edit(context, job);
      case 'similar':
        await EmployerPostJobScreen.duplicate(context, job);
      case 'repost':
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final picked = await showDatePicker(
          context: context,
          helpText: context.tr('New application deadline'),
          initialDate: today.add(const Duration(days: 14)),
          firstDate: today.add(const Duration(days: 1)),
          lastDate: today.add(const Duration(days: 365)),
        );
        if (picked != null && mounted) {
          await _run(job, () => s.repostJob(job.id, picked), 'Job reposted with a new deadline.');
        }
      case 'applicants':
        nav.go(EmployerSection.applicants, jobId: job.id);
      case 'pause':
        await _run(job, () => s.setJobStatus(job.id, 'paused'), 'Job paused. It is hidden from students.');
      case 'activate':
        if (job.isPastDeadline) {
          showSnack(context, context.tr('The deadline has passed. Edit the job to set a new deadline first.'), error: true);
          return;
        }
        await _run(job, () => s.setJobStatus(job.id, 'active'), 'Job activated. It is visible to students again.');
      case 'close':
        final ok = await confirmDialog(context,
            title: context.tr('Close this job?'),
            message: context.tr('Students will no longer see it or be able to apply. You can reactivate it later.'),
            confirmLabel: context.tr('Close job'));
        if (ok && mounted) await _run(job, () => s.setJobStatus(job.id, 'closed'), 'Job closed.');
      case 'delete':
        final ok = await confirmDialog(context,
            title: context.tr('Delete this job?'),
            message: context.tr('This permanently deletes "{job}". Existing applications stay in your Applicants list. This cannot be undone.', {'job': job.title}),
            confirmLabel: context.tr('Delete'),
            destructive: true);
        if (ok && mounted) await _run(job, () => s.deleteJob(job.id), 'Job deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = EmployerNav.of(context).store;
    if (store.error != null && store.jobs == null) return ErrorState(error: store.error!);
    if (store.jobs == null) return const LoadingState();

    final q = _search.text.trim().toLowerCase();
    final jobs = store.jobs!.where((j) {
      if (_category.isNotEmpty && j.category != _category) return false;
      if (_status.isNotEmpty && j.effectiveStatus != _status) return false;
      if (q.isNotEmpty && !j.searchText.contains(q)) return false;
      return true;
    }).toList();
    switch (_sort) {
      case 'oldest':
        jobs.sort((a, b) => (a.createdAt ?? DateTime(1970)).compareTo(b.createdAt ?? DateTime(1970)));
      case 'applicants':
        jobs.sort((a, b) => store.applicantCount(b.id).compareTo(store.applicantCount(a.id)));
      case 'deadline':
        jobs.sort((a, b) => (a.applicationDeadline ?? DateTime(9999)).compareTo(b.applicationDeadline ?? DateTime(9999)));
      default:
        break; // already newest first
    }
    final shown = jobs.take(_visible).toList();

    final filters = Wrap(spacing: 12, runSpacing: 12, children: [
      SizedBox(
        width: 280,
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() => _visible = _pageSize),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search your jobs')),
        ),
      ),
      SizedBox(
        width: 180,
        child: DropdownButtonFormField<String>(
          initialValue: _category,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.tr('Category')),
          items: [
            DropdownMenuItem(value: '', child: Text(context.tr('All categories'))),
            for (final c in JobCategory.ids) DropdownMenuItem(value: c, child: Text(context.tr(c))),
          ],
          onChanged: (v) => setState(() {
            _category = v ?? '';
            _visible = _pageSize;
          }),
        ),
      ),
      SizedBox(
        width: 160,
        child: DropdownButtonFormField<String>(
          initialValue: _status,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.tr('Status')),
          items: [
            DropdownMenuItem(value: '', child: Text(context.tr('All statuses'))),
            for (final s in JobOptions.jobStatuses) DropdownMenuItem(value: s, child: Text(StatusChip.labelFor(context, s))),
          ],
          onChanged: (v) => setState(() {
            _status = v ?? '';
            _visible = _pageSize;
          }),
        ),
      ),
      SizedBox(
        width: 190,
        child: DropdownButtonFormField<String>(
          initialValue: _sort,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.tr('Sort by')),
          items: [
            DropdownMenuItem(value: 'newest', child: Text(context.tr('Newest'))),
            DropdownMenuItem(value: 'oldest', child: Text(context.tr('Oldest'))),
            DropdownMenuItem(value: 'applicants', child: Text(context.tr('Most applicants'))),
            DropdownMenuItem(value: 'deadline', child: Text(context.tr('Deadline soonest'))),
          ],
          onChanged: (v) => setState(() => _sort = v ?? 'newest'),
        ),
      ),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(
        title: context.tr('My Jobs'),
        subtitle: context.tr('{n} jobs in total', {'n': store.jobs!.length}),
        trailing: FilledButton.icon(
          onPressed: () => EmployerNav.of(context).go(EmployerSection.postJob),
          icon: const Icon(Icons.add),
          label: Text(context.tr('Post a Job')),
        ),
      ),
      const SizedBox(height: 16),
      filters,
      const SizedBox(height: 16),
      if (store.jobs!.isEmpty)
        Card(
          child: EmptyState(
            icon: Icons.post_add,
            title: context.tr('You have not posted any jobs yet'),
            action: FilledButton(onPressed: () => EmployerNav.of(context).go(EmployerSection.postJob), child: Text(context.tr('Post a Job'))),
          ),
        )
      else if (jobs.isEmpty)
        EmptyState(icon: Icons.filter_alt_off_outlined, title: context.tr('No jobs match these filters'))
      else ...[
        for (var i = 0; i < shown.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FadeSlideIn(delay: (i % 10) * 30, child: _row(context, shown[i], store.applicantCount(shown[i].id))),
          ),
        if (shown.length < jobs.length)
          Center(
            child: OutlinedButton(
              onPressed: () => setState(() => _visible += _pageSize),
              child: Text(context.tr('Load more ({n} remaining)', {'n': jobs.length - shown.length})),
            ),
          ),
      ],
    ]);
  }

  Widget _row(BuildContext context, Job job, int applicants) {
    final status = job.effectiveStatus;
    final muted = context.appColors.muted;
    final busy = _busy.contains(job.id);
    PopupMenuItem<String> item(String value, IconData icon, String label, {bool danger = false}) => PopupMenuItem(
          value: value,
          child: Row(children: [
            Icon(icon, size: 19, color: danger ? context.colors.error : null),
            const SizedBox(width: 10),
            Text(context.tr(label), style: TextStyle(color: danger ? context.colors.error : null)),
          ]),
        );

    final menu = busy
        ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
        : PopupMenuButton<String>(
            tooltip: context.tr('Actions'),
            onSelected: (a) => _onAction(job, a),
            itemBuilder: (_) => [
              item('view', Icons.visibility_outlined, 'View'),
              item('edit', Icons.edit_outlined, 'Edit'),
              item('similar', Icons.copy_all_outlined, 'Post similar job'),
              if (status == 'closed' || status == 'expired') item('repost', Icons.restart_alt, 'Repost'),
              item('applicants', Icons.people_outline, 'View Applicants'),
              const PopupMenuDivider(),
              if (status == 'active') item('pause', Icons.pause_circle_outline, 'Pause'),
              if (status != 'active') item('activate', Icons.play_circle_outline, 'Activate'),
              if (status != 'closed') item('close', Icons.block, 'Close'),
              const PopupMenuDivider(),
              item('delete', Icons.delete_outline, 'Delete', danger: true),
            ],
          );

    return HoverCard(
      onTap: () => showJobDetails(context, job),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CompanyLogo(job: job),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(job.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              StatusChip(status, dense: true),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 16, runSpacing: 6, children: [
              _meta(Icons.category_outlined, context.tr(job.category), muted),
              _meta(Icons.location_on_outlined, job.location, muted),
              _meta(Icons.payments_outlined, salaryLabel(context, job), muted),
              _meta(Icons.groups_outlined, context.tr('{n} vacancies', {'n': job.vacancies ?? 1}), muted),
              _meta(Icons.event_outlined, context.tr('Posted {date}', {'date': formatDate(job.createdAt)}), muted),
              _meta(Icons.event_busy_outlined, context.tr('Deadline {date}', {'date': formatDate(job.applicationDeadline)}), muted),
            ]),
            if (job.data['closedReason'] == 'filled' && status == 'closed') ...[
              const SizedBox(height: 6),
              Text(context.tr('Closed automatically: all vacancies are filled.'),
                  style: TextStyle(fontSize: 12, color: context.appColors.success, fontWeight: FontWeight.w700)),
            ],
            if (status == 'expired') ...[
              const SizedBox(height: 6),
              Text(context.tr('Past its deadline and hidden from students. Edit the job to extend the deadline.'),
                  style: TextStyle(fontSize: 12, color: context.appColors.danger)),
            ],
          ]),
        ),
        const SizedBox(width: 8),
        Column(children: [
          TextButton.icon(
            onPressed: () => EmployerNav.of(context).go(EmployerSection.applicants, jobId: job.id),
            icon: const Icon(Icons.people_outline, size: 18),
            label: Text(context.tr('{n} applicants', {'n': applicants})),
          ),
          menu,
        ]),
      ]),
    );
  }

  Widget _meta(IconData icon, String text, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(text.isEmpty ? '-' : text, style: TextStyle(fontSize: 12.5, color: color)),
      ]);
}
