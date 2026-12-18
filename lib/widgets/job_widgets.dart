import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_config.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../core/session.dart';
import '../core/work_rules.dart';
import '../models/job.dart';
import '../services/hub_firebase_service.dart';
import '../services/recent_jobs.dart';
import '../services/student_activity.dart';
import '../services/verified_employers.dart';
import 'common.dart';
import 'fx.dart';
import 'map_widgets.dart';
import 'site_frame.dart';

/// "₩12,000 / hour", or the legacy free-text salary.
String salaryLabel(BuildContext context, Job job) {
  final wage = job.hourlyWage;
  if (job.data['hourlyWage'] != null && wage != null) {
    return context.tr('₩{amount} / hour', {'amount': formatNumber(wage)});
  }
  if (job.salaryText.isNotEmpty) return job.salaryText;
  if (wage != null) return context.tr('₩{amount} / hour', {'amount': formatNumber(wage)});
  return context.tr('Salary not specified');
}

/// True when the job's hourly wage is below the legal minimum that applies
/// when the job starts. Shown as a warning to students.
bool isBelowMinimumWage(Job job) {
  final wage = job.hourlyWage;
  if (wage == null) return false;
  return wage < minimumWageForJob(job.startDate);
}

class CompanyLogo extends StatelessWidget {
  const CompanyLogo({super.key, required this.job, this.size = 44});
  final Job job;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: Palette.categoryGradient(job.category),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(JobCategory.iconFor(job.category), color: Colors.white, size: size * 0.55),
    );
    final provider = imageProviderFor(job.companyLogoUrl);
    if (provider == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image(
        image: provider,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => fallback,
      ),
    );
  }
}

/// "Verified employer" tick, shown when the site owner verified the company.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key, required this.employerId, this.compact = false});
  final String employerId;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: VerifiedEmployers.instance,
      builder: (context, _) {
        if (!VerifiedEmployers.instance.isVerified(employerId)) return const SizedBox.shrink();
        final icon = Icon(Icons.verified, size: compact ? 15 : 17, color: Palette.cyan);
        if (compact) return Tooltip(message: context.tr('Verified employer'), child: icon);
        return Row(mainAxisSize: MainAxisSize.min, children: [
          icon,
          const SizedBox(width: 3),
          Text(context.tr('Verified employer'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Palette.cyan)),
        ]);
      },
    );
  }
}

/// Save / unsave toggle. Visitors are asked to log in first.
class SaveJobButton extends StatefulWidget {
  const SaveJobButton({super.key, required this.job, this.showLabel = false});
  final Job job;
  final bool showLabel;

  @override
  State<SaveJobButton> createState() => _SaveJobButtonState();
}

class _SaveJobButtonState extends State<SaveJobButton> {
  bool _busy = false;

  Future<void> _toggle() async {
    final s = Session.instance;
    if (!s.isSignedIn) {
      await promptLoginToContinue(context, widget.job, message: context.tr('Please log in first to save this job.'));
      return;
    }
    if (_busy) return;
    final saved = StudentActivity.instance.isSaved(widget.job.id);
    setState(() => _busy = true);
    try {
      await HubFirebaseService.instance.setSaved(widget.job, !saved);
      if (mounted) showSnack(context, context.tr(saved ? 'Removed from Saved Jobs.' : 'Saved to your Saved Jobs.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    if (s.isSignedIn && !s.isStudent) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: StudentActivity.instance,
      builder: (context, _) {
        final saved = StudentActivity.instance.isSaved(widget.job.id);
        final icon = _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                child: Icon(
                  saved ? Icons.bookmark : Icons.bookmark_border,
                  key: ValueKey(saved),
                  color: saved ? Palette.pink : null,
                ),
              );
        if (widget.showLabel) {
          return OutlinedButton.icon(
            onPressed: _busy ? null : _toggle,
            icon: icon,
            label: Text(context.tr(saved ? 'Saved' : 'Save')),
          );
        }
        return IconButton(
          tooltip: context.tr(saved ? 'Remove from Saved Jobs' : 'Save job'),
          onPressed: _busy ? null : _toggle,
          icon: icon,
        );
      },
    );
  }
}

/// Asks a visitor to log in, remembering the job so it reopens afterwards.
Future<void> promptLoginToContinue(BuildContext context, Job job, {String? message}) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.lock_outline),
      title: Text(context.tr('Login required')),
      content: Text(message ?? context.tr('Please log in first to apply for this job.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(context.tr('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(context.tr('Login'))),
      ],
    ),
  );
  if (go == true && context.mounted) {
    Session.instance.pendingJobId = job.id;
    await AppNav.login(context);
  }
}

/// Apply button with all states: visitor, student (apply / applied),
/// employer (hidden), closed job.
class ApplyButton extends StatefulWidget {
  const ApplyButton({super.key, required this.job, this.expanded = false});
  final Job job;
  final bool expanded;

  @override
  State<ApplyButton> createState() => _ApplyButtonState();
}

class _ApplyButtonState extends State<ApplyButton> {
  bool _busy = false;

  Future<void> _apply() async {
    final s = Session.instance;
    if (!s.isSignedIn) {
      await promptLoginToContinue(context, widget.job);
      return;
    }
    final answers = await showDialog<List<String>>(
      context: context,
      builder: (_) => _ApplyDialog(job: widget.job),
    );
    if (answers == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await HubFirebaseService.instance.applyToJob(widget.job, answers: answers);
      if (mounted) showSnack(context, context.tr('Application submitted. You can track it in Applications.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    if (s.isSignedIn && s.isEmployer) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: StudentActivity.instance,
      builder: (context, _) {
        final existing = StudentActivity.instance.applicationFor(widget.job.id);
        Widget button;
        if (existing != null) {
          button = OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.check_circle_outline),
            label: Text('${context.tr('Applied')} · ${context.tr(existing.status)}'),
          );
        } else if (!widget.job.isPublic) {
          button = FilledButton(onPressed: null, child: Text(context.tr('Applications closed')));
        } else {
          button = GradientButton(
            label: context.tr('Apply'),
            icon: Icons.send_rounded,
            busy: _busy,
            height: 44,
            onPressed: _apply,
          );
        }
        return widget.expanded ? SizedBox(width: double.infinity, child: button) : button;
      },
    );
  }
}

/// Confirms the application and collects answers to screening questions.
/// Returns the answers, or null when cancelled.
class _ApplyDialog extends StatefulWidget {
  const _ApplyDialog({required this.job});
  final Job job;

  @override
  State<_ApplyDialog> createState() => _ApplyDialogState();
}

class _ApplyDialogState extends State<_ApplyDialog> {
  final _form = GlobalKey<FormState>();
  late final List<TextEditingController> _answers = [for (final _ in widget.job.questions) TextEditingController()];

  @override
  void dispose() {
    for (final c in _answers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final company = job.companyName.isEmpty ? context.tr('the employer') : job.companyName;
    final profile = Session.instance.profile ?? const <String, dynamic>{};
    final limit = visaLimitFromProfile(profile);
    final check = limit == null ? null : checkJobAgainstVisa(job, limit);
    return AlertDialog(
      title: Text(context.tr('Apply for this job?')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(kStorageEnabled
                  ? context.tr('Your profile details and résumé link will be shared with {company}.', {'company': company})
                  : context.tr('Your profile details will be shared with {company}.', {'company': company})),
              if (check != null && check.fit == VisaFit.over) ...[
                const SizedBox(height: 12),
                VisaFitBanner(check: check),
              ],
              if (job.questions.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(context.tr('The employer asks:'), style: const TextStyle(fontWeight: FontWeight.w800)),
                for (var i = 0; i < job.questions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: TextFormField(
                      controller: _answers[i],
                      maxLines: 2,
                      maxLength: 400,
                      validator: (v) => (v == null || v.trim().isEmpty) ? context.tr('This field is required.') : null,
                      decoration: InputDecoration(labelText: '${i + 1}. ${job.questions[i]}', alignLabelWithHint: true),
                    ),
                  ),
              ],
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel'))),
        FilledButton.icon(
          onPressed: () {
            if (!(_form.currentState?.validate() ?? false)) return;
            Navigator.pop(context, [for (final c in _answers) c.text.trim()]);
          },
          icon: const Icon(Icons.send_rounded, size: 18),
          label: Text(context.tr('Apply')),
        ),
      ],
    );
  }
}

/// Colour-coded summary of how a job fits the student's visa work limit.
class VisaFitBanner extends StatelessWidget {
  const VisaFitBanner({super.key, required this.check, this.compact = false});
  final VisaCheck check;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final (Color color, IconData icon, String text) = switch (check.fit) {
      VisaFit.within => (c.success, Icons.check_circle, 'About {hours} h/week counts toward your visa limit of {limit} h. You are within it.'),
      VisaFit.near => (c.warning, Icons.warning_amber_rounded, 'About {hours} h/week counts toward your visa limit of {limit} h. You are close to it.'),
      VisaFit.over => (c.danger, Icons.error_outline, 'About {hours} h/week counts toward your visa limit of {limit} h. This would go over it.'),
      VisaFit.unknown => (c.muted, Icons.help_outline, 'The working hours of this job are not clear, so they could not be checked against your visa limit.'),
    };
    final message = context.tr(text, {
      'hours': (check.countedHours ?? 0).toStringAsFixed((check.countedHours ?? 0) % 1 == 0 ? 0 : 1),
      'limit': check.limit.weeklyHours,
    });
    return Container(
      padding: EdgeInsets.all(compact ? 8 : 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: TextStyle(fontSize: compact ? 12 : 13, height: 1.35))),
      ]),
    );
  }
}

class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, this.footer});
  final Job job;

  /// Optional extra content, e.g. a match score.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.muted;
    final accent = Palette.category(job.category);
    final days = job.daysUntilDeadline;
    return HoverCard(
      onTap: () => showJobDetails(context, job),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 5, decoration: BoxDecoration(gradient: Palette.categoryGradient(job.category))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CompanyLogo(job: job),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(job.title.isEmpty ? context.tr('Untitled job') : job.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 2),
                    Row(children: [
                      Flexible(
                        child: Text(job.companyName.isEmpty ? context.tr('Employer') : job.companyName,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 13)),
                      ),
                      const SizedBox(width: 4),
                      VerifiedBadge(employerId: job.employerId, compact: true),
                    ]),
                  ]),
                ),
                SaveJobButton(job: job),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (job.isNew && job.isPublic) PillBadge(label: context.tr('NEW'), color: Palette.rose, icon: Icons.bolt),
                if (job.expiresSoon && days != null)
                  PillBadge(
                    label: days == 0 ? context.tr('Closes today') : context.tr('{n} days left', {'n': days}),
                    color: Palette.orange,
                    icon: Icons.timer_outlined,
                  ),
                if (job.category.isNotEmpty) _Tag(icon: JobCategory.iconFor(job.category), label: context.tr(job.category), color: accent),
                if (job.employmentType.isNotEmpty) _Tag(icon: Icons.badge_outlined, label: context.tr(job.employmentType), color: Palette.indigo),
                if (!job.isPublic) StatusChip(job.effectiveStatus, dense: true),
              ]),
              const SizedBox(height: 8),
              _Line(icon: Icons.location_on_outlined, text: job.location.isEmpty ? context.tr('Location not specified') : job.location),
              if (job.schedule.isNotEmpty) _Line(icon: Icons.schedule, text: job.schedule),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Text(salaryLabel(context, job),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: isBelowMinimumWage(job) ? context.appColors.danger : context.colors.primary, fontWeight: FontWeight.w900)),
                ),
                Text(relativeDate(context, job.createdAt), style: TextStyle(fontSize: 12, color: muted)),
              ]),
              if (isBelowMinimumWage(job))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(context.tr('Below the legal minimum wage'),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: context.appColors.danger)),
                ),
              if (footer != null) ...[const SizedBox(height: 10), footer!],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
        ]),
      );
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(icon, size: 15, color: context.appColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: context.appColors.muted))),
        ]),
      );
}

/// Responsive grid of job cards.
class JobGrid extends StatelessWidget {
  const JobGrid({super.key, required this.jobs, this.footerBuilder});
  final List<Job> jobs;
  final Widget? Function(Job job)? footerBuilder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final w = constraints.maxWidth;
      final columns = w >= 1050 ? 3 : (w >= 680 ? 2 : 1);
      const gap = 16.0;
      final cardWidth = (w - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < jobs.length; i++)
            SizedBox(
              width: cardWidth,
              child: FadeSlideIn(delay: (i % 9) * 50, child: JobCard(job: jobs[i], footer: footerBuilder?.call(jobs[i]))),
            ),
        ],
      );
    });
  }
}

// ------------------------------------------------------------ Actions

/// Copies a link that opens this job directly.
Future<void> shareJob(BuildContext context, Job job) async {
  final origin = kIsWeb ? Uri.base.origin : kSiteUrl;
  final link = '$origin/?job=${job.id}';
  await Clipboard.setData(ClipboardData(text: link));
  if (context.mounted) showSnack(context, context.tr('Link copied. Paste it anywhere to share this job.'));
}

const _reportReasons = <String>[
  'Pay below the minimum wage',
  'Suspicious or fake job',
  'Work not allowed on a student visa',
  'Discrimination or harassment',
  'Wrong or misleading information',
  'Other',
];

Future<void> reportJobDialog(BuildContext context, Job job) async {
  if (!Session.instance.isSignedIn) {
    await promptLoginToContinue(context, job, message: context.tr('Please log in to report a job.'));
    return;
  }
  String reason = _reportReasons.first;
  final details = TextEditingController();
  final send = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.flag_outlined),
      title: Text(context.tr('Report this job')),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr('Reports are reviewed by the WorkAbroad Hub team. The employer does not see who reported.')),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: reason,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('Reason')),
            items: [for (final r in _reportReasons) DropdownMenuItem(value: r, child: Text(context.tr(r)))],
            onChanged: (v) => reason = v ?? reason,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: details,
            maxLines: 3,
            maxLength: 500,
            decoration: InputDecoration(labelText: context.tr('Details (optional)')),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(context.tr('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(context.tr('Send report'))),
      ],
    ),
  );
  final text = details.text;
  details.dispose();
  if (send != true || !context.mounted) return;
  try {
    await HubFirebaseService.instance.reportJob(job, reason, text);
    if (context.mounted) showSnack(context, context.tr('Thank you. Your report was sent.'));
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
  }
}

// --------------------------------------------------------- Job details

/// Opens job details: a dialog on wide screens, a full page on phones.
Future<void> showJobDetails(BuildContext context, Job job) {
  RecentJobs.instance.add(job.id);
  if (Breakpoints.isMobile(context)) {
    return Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(context.tr('Job details'))),
        body: SafeArea(child: JobDetailsView(job: job, inDialog: false)),
      ),
    ));
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.tr('Close'),
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (dialogContext, animation, secondaryAnimation) => Center(
      child: Dialog(
        insetPadding: const EdgeInsets.all(24),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780, maxHeight: 860),
          child: JobDetailsView(job: job, inDialog: true),
        ),
      ),
    ),
    transitionBuilder: (context, anim, secondary, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return FadeTransition(opacity: anim, child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(curved), child: child));
    },
  );
}

/// Opens a job by ID (used after login, from shared links and notifications).
Future<void> openJobById(BuildContext context, String jobId) async {
  try {
    final job = await HubFirebaseService.instance.getJob(jobId);
    if (!context.mounted) return;
    if (job == null) {
      showSnack(context, context.tr('This job is no longer available.'), error: true);
      return;
    }
    await showJobDetails(context, job);
  } on FirebaseException catch (e) {
    // Students cannot read jobs that are paused or closed.
    if (!context.mounted) return;
    showSnack(context, e.code == 'permission-denied' ? context.tr('This job is no longer available.') : friendlyError(context, e), error: true);
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(context, e), error: true);
  }
}

class JobDetailsView extends StatelessWidget {
  const JobDetailsView({super.key, required this.job, required this.inDialog, this.preview = false});
  final Job job;
  final bool inDialog;

  /// Employer's preview while posting: no actions, no similar jobs.
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final deadline = job.applicationDeadline;
    String levelText(String v) => v.isEmpty ? context.tr('Any') : context.tr(v);
    final s = Session.instance;
    final limit = s.isSignedIn && s.isStudent ? visaLimitFromProfile(s.profile ?? const {}) : null;
    final hours = estimateWeeklyHours(job);

    final info = <Widget>[
      InfoTile(icon: Icons.payments_outlined, label: context.tr('Salary'), value: salaryLabel(context, job)),
      InfoTile(icon: Icons.location_on_outlined, label: context.tr('Location'), value: job.location),
      InfoTile(icon: Icons.badge_outlined, label: context.tr('Employment type'), value: context.tr(job.employmentType)),
      InfoTile(icon: Icons.calendar_view_week_outlined, label: context.tr('Working days'), value: job.workingDays),
      InfoTile(icon: Icons.schedule, label: context.tr('Working hours'), value: job.workingHours.isNotEmpty ? job.workingHours : job.schedule),
      if (hours != null)
        InfoTile(
          icon: Icons.timelapse,
          label: context.tr('Hours per week (estimated)'),
          value: context.tr('{total} h ({weekday} h weekdays, {weekend} h weekends)', {
            'total': _h(hours.total),
            'weekday': _h(hours.weekday),
            'weekend': _h(hours.weekend),
          }),
        ),
      InfoTile(icon: Icons.groups_outlined, label: context.tr('Vacancies'), value: job.vacancies?.toString() ?? ''),
      InfoTile(icon: Icons.event_outlined, label: context.tr('Start date'), value: job.startDate == null ? '' : formatDate(job.startDate)),
      InfoTile(icon: Icons.event_busy_outlined, label: context.tr('Application deadline'), value: deadline == null ? '' : formatDate(deadline)),
      InfoTile(icon: Icons.translate, label: context.tr('Korean level'), value: levelText(job.koreanLevel)),
      InfoTile(icon: Icons.language, label: context.tr('English level'), value: levelText(job.englishLevel)),
    ];

    Widget section(String title, String body, {IconData icon = Icons.notes}) {
      if (body.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, size: 18, color: Palette.category(job.category)),
            const SizedBox(width: 6),
            Text(context.tr(title), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ]),
          const SizedBox(height: 6),
          Text(body, style: const TextStyle(height: 1.5)),
        ]),
      );
    }

    final header = Container(
      decoration: BoxDecoration(gradient: Palette.categoryGradient(job.category)),
      padding: const EdgeInsets.fromLTRB(22, 18, 12, 18),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: CompanyLogo(job: job, size: 56),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(job.title.isEmpty ? context.tr('Untitled job') : job.title,
                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(job.companyName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (job.category.isNotEmpty) PillBadge(label: context.tr(job.category), color: Colors.black26, icon: JobCategory.iconFor(job.category)),
              if (!job.isPublic) StatusChip(job.effectiveStatus),
              if (job.isNew && job.isPublic) PillBadge(label: context.tr('NEW'), color: Palette.rose, icon: Icons.bolt),
              Text(context.tr('Posted {date}', {'date': relativeDate(context, job.createdAt)}), style: const TextStyle(color: Colors.white, fontSize: 12)),
            ]),
          ]),
        ),
        if (!preview) ...[
          IconButton(
            tooltip: context.tr('Share'),
            onPressed: () => shareJob(context, job),
            icon: const Icon(Icons.share_outlined, color: Colors.white),
          ),
          if (!(s.isSignedIn && s.isEmployer))
            IconButton(
              tooltip: context.tr('Report this job'),
              onPressed: () => reportJobDialog(context, job),
              icon: const Icon(Icons.flag_outlined, color: Colors.white),
            ),
        ],
        if (inDialog && !preview)
          IconButton(tooltip: context.tr('Close'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
      ]),
    );

    return Column(children: [
      header,
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            VerifiedBadge(employerId: job.employerId),
            if (isBelowMinimumWage(job)) ...[
              const SizedBox(height: 10),
              _Warning(text: context.tr('The listed pay is below Korea\'s legal minimum wage of ₩{min}/hour. You can report this job.',
                  {'min': formatNumber(minimumWageForJob(job.startDate))})),
            ],
            if (limit != null) ...[
              const SizedBox(height: 10),
              VisaFitBanner(check: checkJobAgainstVisa(job, limit)),
            ],
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth > 520 ? 2 : 1;
              final w = (c.maxWidth - 16 * (cols - 1)) / cols;
              return Wrap(spacing: 16, runSpacing: 14, children: [for (final i in info) SizedBox(width: w, child: i)]);
            }),
            section('Job description', job.description, icon: Icons.description_outlined),
            section('Responsibilities', job.responsibilities, icon: Icons.checklist),
            section('Requirements', job.requirements, icon: Icons.rule),
            if (job.skills.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('Required skills'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (var i = 0; i < job.skills.length; i++)
                      Chip(
                        label: Text(job.skills[i], style: TextStyle(color: Palette.accents[i % Palette.accents.length], fontWeight: FontWeight.w700)),
                        backgroundColor: Palette.accents[i % Palette.accents.length].withValues(alpha: 0.10),
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                      ),
                  ]),
                ]),
              ),
            section('Experience', job.experience == 'Any' ? '' : job.experience, icon: Icons.work_history_outlined),
            if (job.questions.isNotEmpty)
              section('Screening questions', [for (var i = 0; i < job.questions.length; i++) '${i + 1}. ${job.questions[i]}'].join('\n'),
                  icon: Icons.quiz_outlined),
            section('How to apply', job.instructions, icon: Icons.info_outline),
            if (job.hasLocation) ...[
              const SizedBox(height: 18),
              Text(context.tr('On the map'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(height: 220, child: JobLocationMap(lat: job.lat!, lng: job.lng!, category: job.category)),
              ),
            ],
            if (job.contactPerson.isNotEmpty || job.contactEmail.isNotEmpty || job.contactPhone.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.tr('Contact'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 6),
                  if (job.contactPerson.isNotEmpty) Text(job.contactPerson),
                  if (job.contactPhone.isNotEmpty)
                    _ContactLine(
                      icon: Icons.phone_outlined,
                      text: job.contactPhone,
                      onTap: () => openLink(context, 'tel:${job.contactPhone.replaceAll(RegExp(r'[^0-9+]'), '')}'),
                    ),
                  if (job.contactEmail.isNotEmpty)
                    _ContactLine(icon: Icons.email_outlined, text: job.contactEmail, onTap: () => openLink(context, 'mailto:${job.contactEmail}')),
                ]),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: context.appColors.softBlue, borderRadius: BorderRadius.circular(12)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, size: 18, color: context.colors.primary),
                const SizedBox(width: 8),
                Expanded(child: Text(context.tr('Check that your visa allows this work and the hours before you start.'), style: const TextStyle(fontSize: 12.5))),
              ]),
            ),
            if (!preview) _SimilarJobs(job: job),
          ]),
        ),
      ),
      if (!preview) ...[
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 8, children: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel'))),
            SaveJobButton(job: job, showLabel: true),
            ApplyButton(job: job),
          ]),
        ),
      ],
    ]);
  }

  static String _h(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);
}

class _Warning extends StatelessWidget {
  const _Warning({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors.danger;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.withValues(alpha: 0.4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.gpp_maybe_outlined, size: 18, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}

/// Up to three open jobs in the same category.
class _SimilarJobs extends StatefulWidget {
  const _SimilarJobs({required this.job});
  final Job job;

  @override
  State<_SimilarJobs> createState() => _SimilarJobsState();
}

class _SimilarJobsState extends State<_SimilarJobs> {
  late final Future<List<Job>> _future = HubFirebaseService.instance.similarJobs(widget.job);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Job>>(
      future: _future,
      builder: (context, snap) {
        final jobs = snap.data ?? const <Job>[];
        if (jobs.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('Similar jobs'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            for (final j in jobs)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CompanyLogo(job: j, size: 38),
                  title: Text(j.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${j.companyName} • ${salaryLabel(context, j)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    showJobDetails(nav.context, j);
                  },
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _ContactLine extends StatelessWidget {
  const _ContactLine({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: InkWell(
        onTap: onTap,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: context.colors.primary),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: context.colors.primary, decoration: TextDecoration.underline)),
        ]),
      ),
    );
  }
}
