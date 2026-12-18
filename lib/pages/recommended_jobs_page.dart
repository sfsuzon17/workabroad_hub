import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/job_matcher.dart';
import '../core/session.dart';
import '../models/job.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/common.dart';
import '../widgets/job_widgets.dart';
import '../widgets/site_frame.dart';

/// Jobs ranked by [JobMatcher] using the student's real profile. Scores update
/// live when the profile or the job list changes.
class RecommendedJobsPage extends StatefulWidget {
  const RecommendedJobsPage({super.key});

  @override
  State<RecommendedJobsPage> createState() => _RecommendedJobsPageState();
}

class _RecommendedJobsPageState extends State<RecommendedJobsPage> {
  late final Stream<List<Job>> _jobs = HubFirebaseService.instance.publicJobs();
  int _minScore = 0;

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SitePage(
      child: ContentWidth(
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: ListenableBuilder(
          listenable: Session.instance,
          builder: (context, _) {
            final profile = Session.instance.profile ?? const <String, dynamic>{};
            final missing = JobMatcher.missingProfileFields(profile);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionHeader(
                title: context.tr('Recommended Jobs'),
                subtitle: context.tr('Ranked by how well each job matches your profile.'),
                trailing: OutlinedButton.icon(
                  onPressed: () => AppNav.profile(context),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(context.tr('Edit preferences')),
                ),
              ),
              const SizedBox(height: 14),
              const _HowScored(),
              const SizedBox(height: 18),
              if (missing.isNotEmpty)
                EmptyState(
                  icon: Icons.person_search_outlined,
                  title: context.tr('Complete your profile to see recommendations'),
                  message: context.tr('Please add: {fields}', {'fields': missing.map(context.tr).join(', ')}),
                  action: FilledButton(onPressed: () => AppNav.profile(context), child: Text(context.tr('Complete profile'))),
                )
              else
                StreamBuilder<List<Job>>(
                  stream: _jobs,
                  builder: (context, snap) {
                    if (snap.hasError) return ErrorState(error: snap.error!);
                    if (!snap.hasData) return const LoadingState();
                    final scored = [
                      for (final j in snap.data!) (job: j, result: JobMatcher.match(profile, j)),
                    ]..sort((a, b) => (b.result.score ?? 0).compareTo(a.result.score ?? 0));
                    final shown = scored.where((s) => (s.result.score ?? 0) >= _minScore).toList();
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(context.tr('Minimum match:'), style: const TextStyle(fontWeight: FontWeight.w600)),
                        for (final v in const [0, 50, 70, 85])
                          ChoiceChip(
                            label: Text(v == 0 ? context.tr('All') : '$v%+'),
                            selected: _minScore == v,
                            onSelected: (_) => setState(() => _minScore = v),
                          ),
                      ]),
                      const SizedBox(height: 16),
                      if (snap.data!.isEmpty)
                        EmptyState(icon: Icons.work_off_outlined, title: context.tr('No open jobs right now'))
                      else if (shown.isEmpty)
                        EmptyState(icon: Icons.filter_alt_off_outlined, title: context.tr('No jobs reach this match level'),
                            action: TextButton(onPressed: () => setState(() => _minScore = 0), child: Text(context.tr('Show all'))))
                      else
                        JobGrid(
                          jobs: shown.map((s) => s.job).toList(),
                          footerBuilder: (job) => _MatchFooter(result: shown.firstWhere((s) => s.job.id == job.id).result),
                        ),
                    ]);
                  },
                ),
            ]);
          },
        ),
      ),
    );
  }
}

class _HowScored extends StatelessWidget {
  const _HowScored();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: context.appColors.softBlue, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, size: 18, color: context.colors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            context.tr('How scores work: category 30%, location 20%, skills 25%, languages 15%, schedule 10%. If a job does not list a requirement, that part is left out instead of counting against you.'),
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ]),
    );
  }
}

class _MatchFooter extends StatelessWidget {
  const _MatchFooter({required this.result});
  final MatchResult result;

  @override
  Widget build(BuildContext context) {
    final score = result.score ?? 0;
    final c = context.appColors;
    final color = score >= 80 ? c.success : (score >= 50 ? c.info : c.warning);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Divider(),
      const SizedBox(height: 6),
      Row(children: [
        Text(context.tr('{n}% match', {'n': score}), style: TextStyle(fontWeight: FontWeight.w900, color: color)),
        const SizedBox(width: 10),
        Expanded(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: score / 100),
            duration: const Duration(milliseconds: 700),
            builder: (context, v, _) => LinearProgressIndicator(value: v, color: color, minHeight: 6, borderRadius: BorderRadius.circular(6)),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      Text(context.tr('Why this matches'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted)),
      const SizedBox(height: 4),
      for (final r in result.reasons)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(r.matched ? Icons.check_circle : Icons.remove_circle_outline, size: 14, color: r.matched ? c.success : c.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                context.tr(r.label, r.params.map((k, v) => MapEntry(k, v is String ? context.tr(v) : v))),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ]),
        ),
    ]);
  }
}
