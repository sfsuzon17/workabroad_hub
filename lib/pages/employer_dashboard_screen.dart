import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/job.dart';
import '../models/job_application.dart';
import '../portal/employer_portal.dart';
import '../widgets/common.dart';
import '../widgets/verify_email_banner.dart';

/// Employer dashboard. Every number is calculated from the employer's own
/// Firestore jobs and applications; nothing is estimated or invented.
class EmployerDashboardScreen extends StatelessWidget {
  const EmployerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = EmployerNav.of(context);
    final store = nav.store;
    if (store.error != null && store.loading) return ErrorState(error: store.error!);
    if (store.loading) return const LoadingState();

    final jobs = store.jobs!;
    final apps = store.applications!;
    final active = jobs.where((j) => j.effectiveStatus == 'active').length;
    final expiring = jobs.where((j) => j.expiresSoon).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
        context.tr('Welcome, {name}', {'name': store.companyName.isEmpty ? context.tr('Employer') : store.companyName}),
        style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 4),
      Text(context.tr("Here is what's happening with your job posts."), style: TextStyle(color: context.appColors.muted)),
      const SizedBox(height: 14),
      const VerifyEmailBanner(),
      if (store.profileLoaded && store.companyName.isEmpty) ...[
        const SizedBox(height: 14),
        _Banner(
          icon: Icons.storefront_outlined,
          text: context.tr('Complete your company profile so students can learn about your business.'),
          action: context.tr('Complete profile'),
          onTap: () => nav.go(EmployerSection.company),
        ),
      ],
      const SizedBox(height: 20),
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 1000 ? 4 : (c.maxWidth >= 520 ? 2 : 1);
        final w = (c.maxWidth - 16 * (cols - 1)) / cols;
        final stats = [
          (Icons.work_outline, 'Total Jobs Posted', jobs.length, Palette.brand, EmployerSection.myJobs),
          (Icons.check_circle_outline, 'Active Jobs', active, Palette.fresh, EmployerSection.myJobs),
          (Icons.people_outline, 'Total Applications', apps.length, Palette.royal, EmployerSection.applicants),
          (Icons.timer_outlined, 'Jobs Expiring Soon', expiring.length, Palette.warm, EmployerSection.myJobs),
        ];
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (var i = 0; i < stats.length; i++)
            SizedBox(
              width: w,
              child: FadeSlideIn(
                delay: i * 60,
                child: _GradientTile(
                  gradient: stats[i].$4,
                  onTap: () => nav.go(stats[i].$5),
                  child: Row(children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
                      child: Icon(stats[i].$1, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        CountUpText(stats[i].$3, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
                        Text(context.tr(stats[i].$2), style: const TextStyle(color: Colors.white, fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
        ]);
      }),
      const SizedBox(height: 20),
      if (jobs.isEmpty)
        Card(
          child: EmptyState(
            icon: Icons.post_add,
            title: context.tr('You have not posted any jobs yet'),
            message: context.tr('Publish your first job. It goes live immediately for students.'),
            action: FilledButton.icon(
              onPressed: () => nav.go(EmployerSection.postJob),
              icon: const Icon(Icons.add),
              label: Text(context.tr('Post a Job')),
            ),
          ),
        )
      else
        _TwoColumn(
          left: [
            _Panel(title: context.tr('Applications per week'), subtitle: context.tr('Last 8 weeks, from application dates.'), child: _WeeklyChart(apps: apps)),
            _Panel(title: context.tr('Job Performance'), subtitle: context.tr('Applications received per job, by status.'), child: _Performance(jobs: jobs, apps: apps)),
            _Panel(
              title: context.tr('Recent Job Listings'),
              action: TextButton(onPressed: () => nav.go(EmployerSection.myJobs), child: Text(context.tr('View all'))),
              child: Column(children: [
                for (final j in jobs.take(5))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(j.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text([context.tr(j.category), j.location, formatDate(j.createdAt)].where((e) => e.isNotEmpty).join(' • '),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Tooltip(
                        message: context.tr('Applicants'),
                        child: Chip(
                          avatar: const Icon(Icons.people_outline, size: 16),
                          label: Text('${store.applicantCount(j.id)}'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      StatusChip(j.effectiveStatus, dense: true),
                    ]),
                    onTap: () => nav.go(EmployerSection.applicants, jobId: j.id),
                  ),
              ]),
            ),
          ],
          right: [
            _Panel(title: context.tr('Quick Actions'), child: Wrap(spacing: 10, runSpacing: 10, children: [
              _quick(context, Icons.add_box_outlined, 'Post a Job', () => nav.go(EmployerSection.postJob)),
              _quick(context, Icons.work_outline, 'Manage Jobs', () => nav.go(EmployerSection.myJobs)),
              _quick(context, Icons.people_outline, 'View Applicants', () => nav.go(EmployerSection.applicants)),
              _quick(context, Icons.storefront_outlined, 'Edit Company Profile', () => nav.go(EmployerSection.company)),
            ])),
            _Panel(
              title: context.tr('Recent Applications'),
              action: TextButton(onPressed: () => nav.go(EmployerSection.applicants), child: Text(context.tr('View all'))),
              child: apps.isEmpty
                  ? Padding(padding: const EdgeInsets.all(8), child: Text(context.tr('No applications yet.'), style: TextStyle(color: context.appColors.muted)))
                  : Column(children: [
                      for (final a in apps.take(5))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: UserAvatar(url: a.studentPhotoUrl, name: a.studentName),
                          title: Text(a.studentName.isEmpty ? context.tr('Applicant') : a.studentName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${a.jobTitle} • ${formatDate(a.appliedAt)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: StatusChip(a.status, dense: true),
                          onTap: () => nav.go(EmployerSection.applicants, jobId: a.jobId),
                        ),
                    ]),
            ),
            if (expiring.isNotEmpty)
              _Panel(
                title: context.tr('Expiring within 7 days'),
                child: Column(children: [
                  for (final j in expiring)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.timer_outlined, color: context.appColors.warning),
                      title: Text(j.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(j.daysUntilDeadline == 0
                          ? context.tr('Deadline is today')
                          : context.tr('{n} days left', {'n': j.daysUntilDeadline})),
                    ),
                ]),
              ),
            _Panel(title: context.tr('Activity Timeline'), child: _Timeline(jobs: jobs, apps: apps)),
          ],
        ),
    ]);
  }

  Widget _quick(BuildContext context, IconData icon, String label, VoidCallback onTap) => OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(context.tr(label)),
      );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, required this.action, required this.onTap});
  final IconData icon;
  final String text;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.appColors.warning.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.appColors.warning.withValues(alpha: 0.4)),
        ),
        child: Row(children: [
          Icon(icon, color: context.appColors.warning),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
          TextButton(onPressed: onTap, child: Text(action)),
        ]),
      );
}

class _TwoColumn extends StatelessWidget {
  const _TwoColumn({required this.left, required this.right});
  final List<Widget> left;
  final List<Widget> right;

  @override
  Widget build(BuildContext context) {
    Widget col(List<Widget> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final w in items) Padding(padding: const EdgeInsets.only(bottom: 16), child: w),
        ]);
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 1000) return col([...left, ...right]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 3, child: col(left)),
        const SizedBox(width: 16),
        Expanded(flex: 2, child: col(right)),
      ]);
    });
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.subtitle, this.action});
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: context.appColors.muted)),
                ]),
              ),
                            ?action,
            ]),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );
}

/// Horizontal stacked bars: applications per job split by status.
class _Performance extends StatelessWidget {
  const _Performance({required this.jobs, required this.apps});
  final List<Job> jobs;
  final List<JobApplication> apps;

  static const _order = ['Accepted', 'Shortlisted', 'Under Review', 'Pending', 'Rejected'];

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final j in jobs) (job: j, apps: apps.where((a) => a.jobId == j.id).toList()),
    ]..sort((a, b) => b.apps.length.compareTo(a.apps.length));
    final top = rows.take(6).toList();
    final maxCount = top.isEmpty ? 0 : top.first.apps.length;
    if (maxCount == 0) {
      return Text(context.tr('No applications yet. Statistics will appear when students apply.'), style: TextStyle(color: context.appColors.muted));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in top)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(r.job.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${r.apps.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 4),
            LayoutBuilder(builder: (context, c) {
              final full = c.maxWidth * (r.apps.length / maxCount);
              return Row(children: [
                for (final s in _order)
                  if (r.apps.any((a) => a.status == s))
                    Tooltip(
                      message: '${context.tr(s)}: ${r.apps.where((a) => a.status == s).length}',
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: full * r.apps.where((a) => a.status == s).length / r.apps.length),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, w, _) => Container(height: 10, width: w, color: StatusChip.colorFor(context, s)),
                      ),
                    ),
              ]);
            }),
          ]),
        ),
      Wrap(spacing: 12, runSpacing: 6, children: [
        for (final s in _order)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: StatusChip.colorFor(context, s), borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 4),
            Text(context.tr(s), style: const TextStyle(fontSize: 12)),
          ]),
      ]),
    ]);
  }
}

/// Activity built only from real timestamps on jobs and applications.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.jobs, required this.apps});
  final List<Job> jobs;
  final List<JobApplication> apps;

  @override
  Widget build(BuildContext context) {
    final events = <(DateTime, IconData, String)>[];
    for (final j in jobs) {
      if (j.createdAt != null) events.add((j.createdAt!, Icons.campaign_outlined, context.tr('Job published: {job}', {'job': j.title})));
      final u = j.updatedAt;
      if (u != null && j.createdAt != null && u.difference(j.createdAt!).inMinutes > 1) {
        final s = j.status;
        final label = s == 'closed'
            ? 'Job closed: {job}'
            : s == 'paused'
                ? 'Job paused: {job}'
                : 'Job updated: {job}';
        events.add((u, Icons.edit_note, context.tr(label, {'job': j.title})));
      }
    }
    for (final a in apps) {
      final name = a.studentName.isEmpty ? context.tr('Applicant') : a.studentName;
      if (a.appliedAt != null) {
        events.add((a.appliedAt!, Icons.person_add_alt_1_outlined, context.tr('{name} applied for {job}.', {'name': name, 'job': a.jobTitle})));
      }
      final u = a.updatedAt;
      if (u != null && a.appliedAt != null && a.status != 'Pending' && u.difference(a.appliedAt!).inSeconds > 5) {
        events.add((u, Icons.assignment_turned_in_outlined,
            context.tr('{name} marked as {status} for {job}', {'name': name, 'status': context.tr(a.status), 'job': a.jobTitle})));
      }
    }
    events.sort((a, b) => b.$1.compareTo(a.$1));
    if (events.isEmpty) return Text(context.tr('No activity yet.'), style: TextStyle(color: context.appColors.muted));
    return Column(children: [
      for (final e in events.take(10))
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(children: [
            CircleAvatar(radius: 14, backgroundColor: context.appColors.softBlue, child: Icon(e.$2, size: 15, color: context.colors.primary)),
            Container(width: 2, height: 22, color: context.appColors.border),
          ]),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.$3, style: const TextStyle(fontSize: 13)),
                Text(relativeDate(context, e.$1), style: TextStyle(fontSize: 11, color: context.appColors.muted)),
              ]),
            ),
          ),
        ]),
    ]);
  }
}

class _GradientTile extends StatefulWidget {
  const _GradientTile({required this.gradient, required this.onTap, required this.child});
  final Gradient gradient;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_GradientTile> createState() => _GradientTileState();
}

class _GradientTileState extends State<_GradientTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover ? 1.03 : 1,
        duration: const Duration(milliseconds: 160),
        child: Container(
          decoration: BoxDecoration(
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _hover ? 0.22 : 0.10), blurRadius: _hover ? 20 : 10, offset: const Offset(0, 6))],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: widget.onTap,
              child: Padding(padding: const EdgeInsets.all(18), child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bar chart of applications received in each of the last eight weeks.
class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.apps});
  final List<JobApplication> apps;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final thisMonday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final weeks = [for (var i = 7; i >= 0; i--) thisMonday.subtract(Duration(days: 7 * i))];
    final counts = [
      for (final w in weeks)
        apps.where((a) {
          final d = a.appliedAt;
          return d != null && !d.isBefore(w) && d.isBefore(w.add(const Duration(days: 7)));
        }).length,
    ];
    final maxCount = counts.fold(0, (m, c) => c > m ? c : m);
    if (maxCount == 0) {
      return Text(context.tr('No applications in the last 8 weeks.'), style: TextStyle(color: context.appColors.muted));
    }
    return SizedBox(
      height: 190,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < weeks.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text('${counts[i]}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                const SizedBox(height: 4),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: counts[i] / maxCount),
                  duration: Duration(milliseconds: 500 + i * 80),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => Container(
                    height: 130 * v + 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Palette.accents[i % Palette.accents.length], Palette.accents[(i + 1) % Palette.accents.length]],
                      ),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text('${two(weeks[i].month)}/${two(weeks[i].day)}', style: TextStyle(fontSize: 10.5, color: context.appColors.muted)),
              ]),
            ),
          ),
      ]),
    );
  }
}
