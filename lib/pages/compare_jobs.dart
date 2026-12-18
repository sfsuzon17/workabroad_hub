import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_matcher.dart';
import '../core/session.dart';
import '../core/work_rules.dart';
import '../models/job.dart';
import '../widgets/job_widgets.dart';

/// Side-by-side comparison of 2–3 saved jobs. The best value in rows with a
/// clear "better" direction (pay, match, hours fit) is highlighted.
Future<void> showCompareDialog(BuildContext context, List<Job> jobs) {
  return showDialog<void>(context: context, builder: (_) => _CompareDialog(jobs: jobs));
}

class _CompareDialog extends StatelessWidget {
  const _CompareDialog({required this.jobs});
  final List<Job> jobs;

  @override
  Widget build(BuildContext context) {
    final profile = Session.instance.profile ?? const <String, dynamic>{};
    final limit = visaLimitFromProfile(profile);
    final match = [for (final j in jobs) JobMatcher.match(profile, j).score];
    final wages = [for (final j in jobs) j.hourlyWage];
    final hours = [for (final j in jobs) estimateWeeklyHours(j)];
    int? bestIndex(List<num?> values) {
      num? best;
      int? idx;
      for (var i = 0; i < values.length; i++) {
        final v = values[i];
        if (v != null && (best == null || v > best)) {
          best = v;
          idx = i;
        }
      }
      return idx;
    }

    final bestWage = bestIndex(wages);
    final bestMatch = bestIndex(match);
    String h(double v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

    final rows = <(String, List<String>, int?)>[
      ('Company', [for (final j in jobs) j.companyName], null),
      ('Category', [for (final j in jobs) context.tr(j.category)], null),
      ('Location', [for (final j in jobs) j.location], null),
      ('Salary', [for (final j in jobs) salaryLabel(context, j)], bestWage),
      ('Working days', [for (final j in jobs) j.workingDays], null),
      ('Working hours', [for (final j in jobs) j.workingHours], null),
      ('Hours per week (estimated)', [for (final x in hours) x == null ? '-' : '${h(x.total)} h'], null),
      ('Estimated weekly pay', [
        for (var i = 0; i < jobs.length; i++)
          (hours[i] == null || wages[i] == null) ? '-' : '₩${formatNumber((hours[i]!.total * wages[i]!).round())}',
      ], null),
      if (limit != null)
        ('Visa limit', [
          for (final j in jobs)
            (switch (checkJobAgainstVisa(j, limit).fit) {
              VisaFit.within => context.tr('Within your limit'),
              VisaFit.near => context.tr('Close to your limit'),
              VisaFit.over => context.tr('Over your limit'),
              VisaFit.unknown => context.tr('Unknown'),
            }),
        ], null),
      ('Korean level', [for (final j in jobs) context.tr(j.koreanLevel.isEmpty ? 'Any' : j.koreanLevel)], null),
      ('Application deadline', [for (final j in jobs) formatDate(j.applicationDeadline)], null),
      ('Match', [for (final m in match) m == null ? context.tr('Complete profile') : '$m%'], bestMatch),
    ];

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 760),
        child: Column(children: [
          Container(
            decoration: const BoxDecoration(gradient: Palette.royal),
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
            child: Row(children: [
              const Icon(Icons.compare_arrows, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(context.tr('Compare jobs'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18))),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white), tooltip: context.tr('Close')),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 64,
                  dataRowMinHeight: 44,
                  dataRowMaxHeight: 72,
                  columns: [
                    DataColumn(label: Text(context.tr('Job'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    for (final j in jobs)
                      DataColumn(
                        label: SizedBox(
                          width: 200,
                          child: Row(children: [
                            CompanyLogo(job: j, size: 32),
                            const SizedBox(width: 8),
                            Expanded(child: Text(j.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
                          ]),
                        ),
                      ),
                  ],
                  rows: [
                    for (final r in rows)
                      DataRow(cells: [
                        DataCell(Text(context.tr(r.$1), style: const TextStyle(fontWeight: FontWeight.w700))),
                        for (var i = 0; i < r.$2.length; i++)
                          DataCell(
                            SizedBox(
                              width: 200,
                              child: Row(children: [
                                if (r.$3 == i) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.emoji_events, size: 16, color: Palette.amber)),
                                Expanded(
                                  child: Text(r.$2[i].isEmpty ? '-' : r.$2[i],
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontWeight: r.$3 == i ? FontWeight.w900 : FontWeight.w500, color: r.$3 == i ? Palette.green : null)),
                                ),
                              ]),
                            ),
                          ),
                      ]),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
              for (final j in jobs)
                OutlinedButton(
                  onPressed: () {
                    final nav = Navigator.of(context);
                    nav.pop();
                    showJobDetails(nav.context, j);
                  },
                  child: Text(context.tr('Open {job}', {'job': j.title.length > 18 ? '${j.title.substring(0, 18)}…' : j.title})),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
