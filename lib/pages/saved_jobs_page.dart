import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../models/job.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/common.dart';
import '../widgets/job_widgets.dart';
import '../widgets/site_frame.dart';
import 'compare_jobs.dart';

/// Saved jobs from `users/{uid}/savedJobs`, joined with the live job list so
/// jobs that are no longer open are clearly marked.
class SavedJobsPage extends StatefulWidget {
  const SavedJobsPage({super.key});

  @override
  State<SavedJobsPage> createState() => _SavedJobsPageState();
}

class _SavedJobsPageState extends State<SavedJobsPage> {
  late final Stream<List<Map<String, dynamic>>> _saved = HubFirebaseService.instance.savedJobDocs();
  late final Stream<List<Job>> _public = HubFirebaseService.instance.publicJobs();
  final Set<String> _removing = {};
  final Set<String> _compare = {};

  Future<void> _remove(String jobId) async {
    setState(() => _removing.add(jobId));
    try {
      await HubFirebaseService.instance.removeSaved(jobId);
      if (mounted) showSnack(context, context.tr('Removed from Saved Jobs.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _removing.remove(jobId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SitePage(
      child: ContentWidth(
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(title: context.tr('Saved Jobs'), subtitle: context.tr('Jobs you bookmarked to review or apply to later.')),
          const SizedBox(height: 18),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _saved,
            builder: (context, savedSnap) => StreamBuilder<List<Job>>(
              stream: _public,
              builder: (context, jobsSnap) {
                if (savedSnap.hasError) return ErrorState(error: savedSnap.error!);
                if (jobsSnap.hasError) return ErrorState(error: jobsSnap.error!);
                if (!savedSnap.hasData || !jobsSnap.hasData) return const LoadingState();
                final saved = savedSnap.data!;
                if (saved.isEmpty) {
                  return EmptyState(
                    icon: Icons.bookmark_border,
                    title: context.tr('No saved jobs yet'),
                    message: context.tr('Tap the bookmark icon on any job to save it here.'),
                    action: FilledButton(onPressed: () => AppNav.findJobs(context), child: Text(context.tr('Find Jobs'))),
                  );
                }
                final live = {for (final j in jobsSnap.data!) j.id: j};
                final open = <Job>[];
                final closed = <Map<String, dynamic>>[];
                for (final s in saved) {
                  final job = live[s['jobId']];
                  if (job != null) {
                    open.add(job);
                  } else {
                    closed.add(s);
                  }
                }
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (open.length >= 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Icon(Icons.compare_arrows, color: context.colors.primary),
                        Text(context.tr('Select 2 or 3 jobs to compare them side by side.')),
                        FilledButton.icon(
                          onPressed: _compare.length >= 2
                              ? () => showCompareDialog(context, open.where((j) => _compare.contains(j.id)).toList())
                              : null,
                          icon: const Icon(Icons.table_chart_outlined, size: 18),
                          label: Text(context.tr('Compare ({n})', {'n': _compare.length})),
                        ),
                        if (_compare.isNotEmpty)
                          TextButton(onPressed: () => setState(_compare.clear), child: Text(context.tr('Clear'))),
                      ]),
                    ),
                  if (open.isNotEmpty)
                    JobGrid(
                      jobs: open,
                      footerBuilder: open.length < 2
                          ? null
                          : (job) => CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity: ListTileControlAffinity.leading,
                                title: Text(context.tr('Compare')),
                                value: _compare.contains(job.id),
                                onChanged: (v) {
                                  if (v == true && _compare.length >= 3) {
                                    showSnack(context, context.tr('You can compare up to 3 jobs.'));
                                    return;
                                  }
                                  setState(() => v == true ? _compare.add(job.id) : _compare.remove(job.id));
                                },
                              ),
                    ),
                  if (closed.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    Text(context.tr('No longer available'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 10),
                    for (final s in closed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            leading: Icon(JobCategory.iconFor((s['category'] ?? '').toString()), color: context.appColors.muted),
                            title: Text((s['title'] ?? '').toString(), style: TextStyle(color: context.appColors.muted)),
                            subtitle: Text(context.tr('This job was closed, paused or has passed its deadline.')),
                            trailing: _removing.contains(s['jobId'])
                                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                : TextButton(onPressed: () => _remove(s['jobId'].toString()), child: Text(context.tr('Remove'))),
                          ),
                        ),
                      ),
                  ],
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }
}
