import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../core/work_rules.dart';
import '../models/job.dart';
import '../services/hub_firebase_service.dart';
import '../services/student_activity.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/job_widgets.dart';
import '../widgets/site_frame.dart';

/// Hours worked in the current Monday–Sunday week, split weekday/weekend.
WeeklyHours loggedThisWeek(List<Map<String, dynamic>> shifts, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final monday = DateTime(today.year, today.month, today.day).subtract(Duration(days: today.weekday - 1));
  final nextMonday = monday.add(const Duration(days: 7));
  var weekday = 0.0;
  var weekend = 0.0;
  for (final s in shifts) {
    final d = parseDate(s['date']);
    if (d == null || d.isBefore(monday) || !d.isBefore(nextMonday)) continue;
    final h = (s['hours'] is num) ? (s['hours'] as num).toDouble() : 0.0;
    if (d.weekday >= DateTime.saturday) {
      weekend += h;
    } else {
      weekday += h;
    }
  }
  return WeeklyHours(weekday: weekday, weekend: weekend);
}

class VisaCheckerPage extends StatefulWidget {
  const VisaCheckerPage({super.key});

  @override
  State<VisaCheckerPage> createState() => _VisaCheckerPageState();
}

class _VisaCheckerPageState extends State<VisaCheckerPage> {
  late final Stream<List<Job>> _jobs = HubFirebaseService.instance.publicJobs();
  late final Stream<List<Map<String, dynamic>>> _shifts = HubFirebaseService.instance.shifts();
  String? _program;
  int? _topik;
  bool? _preferential;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await HubFirebaseService.instance.saveStudentProfile({
        'visaProgram': _program ?? '',
        'topikLevel': _topik ?? 0,
        'visaPreferential': _preferential ?? false,
      });
      if (mounted) showSnack(context, context.tr('Your visa details have been saved.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SitePage(
      child: ContentWidth(
        maxWidth: 1000,
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: ListenableBuilder(
          listenable: Session.instance,
          builder: (context, _) {
            final profile = Session.instance.profile ?? const <String, dynamic>{};
            final program = _program ?? (profile['visaProgram'] ?? '').toString();
            final topik = _topik ?? (int.tryParse('${profile['topikLevel'] ?? 0}') ?? 0);
            final pref = _preferential ?? (profile['visaPreferential'] == true);
            final limit = visaLimitFor(programId: program, topikLevel: topik, preferential: pref);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionHeader(
                title: context.tr('Visa Hours Checker'),
                subtitle: context.tr('Check your weekly part-time work limit and whether jobs fit it.'),
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(context.tr('Your visa details'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 14),
                    Wrap(spacing: 14, runSpacing: 14, children: [
                      SizedBox(
                        width: 320,
                        child: DropdownButtonFormField<String>(
                          initialValue: VisaProgram.byId(program) == null ? null : program,
                          isExpanded: true,
                          decoration: InputDecoration(labelText: context.tr('Visa type and programme')),
                          items: [for (final p in VisaProgram.all) DropdownMenuItem(value: p.id, child: Text(context.tr(p.label)))],
                          onChanged: (v) => setState(() => _program = v),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: DropdownButtonFormField<int>(
                          initialValue: topik.clamp(0, 6).toInt(),
                          isExpanded: true,
                          decoration: InputDecoration(labelText: context.tr('TOPIK / KIIP level')),
                          items: [
                            for (var i = 0; i <= 6; i++)
                              DropdownMenuItem(value: i, child: Text(i == 0 ? context.tr('None') : context.tr('Level {n}', {'n': i}))),
                          ],
                          onChanged: (v) => setState(() => _topik = v),
                        ),
                      ),
                    ]),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: pref,
                      onChanged: (v) => setState(() => _preferential = v),
                      title: Text(context.tr('I qualify for extra hours')),
                      subtitle: Text(context.tr('Certified university, A average last semester, TOPIK 5, or KIIP stage 5.')),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: _saving || VisaProgram.byId(program) == null ? null : _save,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(context.tr('Save to my profile')),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              if (limit == null)
                EmptyState(icon: Icons.badge_outlined, title: context.tr('Choose your visa type to see your limit'))
              else ...[
                _LimitCard(limit: limit),
                const SizedBox(height: 16),
                StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _shifts,
                  builder: (context, snap) {
                    final week = loggedThisWeek(snap.data ?? const []);
                    final counted = limit.weekendExempt ? week.weekday : week.total;
                    return _ThisWeek(counted: counted, limit: limit);
                  },
                ),
                const SizedBox(height: 16),
                StreamBuilder<List<Job>>(
                  stream: _jobs,
                  builder: (context, snap) {
                    if (!snap.hasData) return const LoadingState();
                    return ListenableBuilder(
                      listenable: StudentActivity.instance,
                      builder: (context, _) {
                        final a = StudentActivity.instance;
                        final ids = {
                          ...a.savedIds,
                          for (final app in a.applicationsByJob.values)
                            if (!app.isWithdrawn && app.status != 'Rejected') app.jobId,
                        };
                        final jobs = snap.data!.where((j) => ids.contains(j.id)).toList();
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Text(context.tr('Your saved and applied jobs'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              const SizedBox(height: 4),
                              Text(context.tr('Each job is checked on its own against your weekly limit.'), style: TextStyle(color: context.appColors.muted)),
                              const SizedBox(height: 12),
                              if (jobs.isEmpty)
                                Text(context.tr('Save or apply to jobs to check them here.'), style: TextStyle(color: context.appColors.muted))
                              else
                                for (final j in jobs)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => showJobDetails(context, j),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text('${j.title} • ${j.companyName}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                        const SizedBox(height: 6),
                                        VisaFitBanner(check: checkJobAgainstVisa(j, limit), compact: true),
                                      ]),
                                    ),
                                  ),
                            ]),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
              const SizedBox(height: 16),
              const _RulesTable(),
            ]);
          },
        ),
      ),
    );
  }
}

class _LimitCard extends StatelessWidget {
  const _LimitCard({required this.limit});
  final VisaLimit limit;

  @override
  Widget build(BuildContext context) {
    final p = limit.program;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(gradient: Palette.royal, borderRadius: BorderRadius.circular(18)),
      child: Wrap(spacing: 24, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(context.tr('Your weekly limit'), style: const TextStyle(color: Colors.white70)),
          Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            CountUpText(limit.weeklyHours, style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w900, height: 1)),
            const SizedBox(width: 6),
            Text(context.tr('hours / week'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ]),
        ]),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(context.tr(p.label), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              limit.standardMet
                  ? context.tr('You meet the Korean requirement (TOPIK {n} or higher).', {'n': p.topikRequired})
                  : context.tr('You do not meet the Korean requirement yet (TOPIK {n}). Reaching it raises your limit to {hours} hours.',
                      {'n': p.topikRequired, 'hours': p.hoursMet}),
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              limit.weekendExempt
                  ? context.tr('The limit applies to weekdays. Weekends, public holidays and vacations have no separate limit.')
                  : context.tr('The limit applies to every day, including weekends and vacations.'),
              style: const TextStyle(color: Colors.white),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _ThisWeek extends StatelessWidget {
  const _ThisWeek({required this.counted, required this.limit});
  final double counted;
  final VisaLimit limit;

  @override
  Widget build(BuildContext context) {
    final ratio = limit.weeklyHours == 0 ? 0.0 : counted / limit.weeklyHours;
    final c = context.appColors;
    final color = ratio > 1 ? c.danger : (ratio > 0.85 ? c.warning : c.success);
    final shown = ratio > 1 ? 1.0 : ratio;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(context.tr('This week (from your Work Tracker)'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            TextButton(onPressed: () => AppNav.workTracker(context), child: Text(context.tr('Open Work Tracker'))),
          ]),
          const SizedBox(height: 8),
          Text(context.tr('{hours} of {limit} hours used', {'hours': counted.toStringAsFixed(counted % 1 == 0 ? 0 : 1), 'limit': limit.weeklyHours}),
              style: TextStyle(fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: shown),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 12, color: color, borderRadius: BorderRadius.circular(12)),
          ),
          if (ratio > 1) ...[
            const SizedBox(height: 8),
            Text(context.tr('You are over your limit this week. Working over the limit can lead to losing your work permission.'),
                style: TextStyle(color: c.danger, fontWeight: FontWeight.w700)),
          ],
        ]),
      ),
    );
  }
}

class _RulesTable extends StatelessWidget {
  const _RulesTable();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr('Weekly limits by programme'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                DataColumn(label: Text(context.tr('Programme'))),
                DataColumn(label: Text(context.tr('Korean requirement'))),
                DataColumn(label: Text(context.tr('Not met')), numeric: true),
                DataColumn(label: Text(context.tr('Met')), numeric: true),
                DataColumn(label: Text(context.tr('Extra hours')), numeric: true),
              ],
              rows: [
                for (final p in VisaProgram.all)
                  DataRow(cells: [
                    DataCell(Text(context.tr(p.label))),
                    DataCell(Text('TOPIK ${p.topikRequired}')),
                    DataCell(Text('${p.hoursNotMet} h')),
                    DataCell(Text('${p.hoursMet} h')),
                    DataCell(Text('${p.hoursPreferential} h')),
                  ]),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: context.appColors.softBlue, borderRadius: BorderRadius.circular(12)),
            child: Text(
              context.tr('Based on the HiKorea guidance updated on 9 July 2026. You always need permission from immigration before you start work, and rules can change. Confirm with your university\'s international office or call 1345.'),
              style: const TextStyle(fontSize: 12.5, height: 1.45),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openLink(context, 'https://www.hikorea.go.kr'),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text(context.tr('Open HiKorea')),
            ),
          ),
          const SizedBox(height: 4),
          const PillBadge(label: '1345', color: Palette.indigo, icon: Icons.phone),
        ]),
      ),
    );
  }
}
