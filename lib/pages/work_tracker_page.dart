import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../core/work_rules.dart';
import '../services/hub_firebase_service.dart';
import '../services/student_activity.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/site_frame.dart';

/// Log of the student's work shifts with weekly totals, estimated pay and
/// the visa weekly limit.
class WorkTrackerPage extends StatefulWidget {
  const WorkTrackerPage({super.key});

  @override
  State<WorkTrackerPage> createState() => _WorkTrackerPageState();
}

class _WorkTrackerPageState extends State<WorkTrackerPage> {
  late final Stream<List<Map<String, dynamic>>> _shifts = HubFirebaseService.instance.shifts();

  static DateTime _monday(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

  Future<void> _delete(Map<String, dynamic> shift) async {
    final ok = await confirmDialog(context,
        title: context.tr('Delete this shift?'),
        message: context.tr('This removes it from your totals.'),
        confirmLabel: context.tr('Delete'),
        destructive: true);
    if (!ok || !mounted) return;
    try {
      await HubFirebaseService.instance.deleteShift(shift['id'].toString());
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final limit = visaLimitFromProfile(Session.instance.profile ?? const {});
    return SitePage(
      child: ContentWidth(
        maxWidth: 1000,
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _shifts,
          builder: (context, snap) {
            final shifts = snap.data ?? const <Map<String, dynamic>>[];
            // Group by week (Monday).
            final weeks = <DateTime, List<Map<String, dynamic>>>{};
            for (final s in shifts) {
              final d = parseDate(s['date']);
              if (d == null) continue;
              weeks.putIfAbsent(_monday(d), () => []).add(s);
            }
            final keys = weeks.keys.toList()..sort((a, b) => b.compareTo(a));
            final now = DateTime.now();
            double hoursOf(Iterable<Map<String, dynamic>> list, {bool weekdaysOnly = false}) => list.fold(0.0, (sum, s) {
                  final d = parseDate(s['date']);
                  if (weekdaysOnly && d != null && d.weekday >= DateTime.saturday) return sum;
                  return sum + ((s['hours'] is num) ? (s['hours'] as num).toDouble() : 0.0);
                });
            int payOf(Iterable<Map<String, dynamic>> list) => list.fold(0, (sum, s) {
                  final h = (s['hours'] is num) ? (s['hours'] as num).toDouble() : 0.0;
                  final w = (s['wage'] is num) ? (s['wage'] as num).toDouble() : 0.0;
                  return sum + (h * w).round();
                });
            final thisWeek = weeks[_monday(now)] ?? const [];
            final thisMonth = shifts.where((s) {
              final d = parseDate(s['date']);
              return d != null && d.year == now.year && d.month == now.month;
            });

            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionHeader(
                title: context.tr('Work Tracker'),
                subtitle: context.tr('Log your shifts to see your weekly hours and estimated pay.'),
                trailing: GradientButton(
                  label: context.tr('Add shift'),
                  icon: Icons.add,
                  onPressed: () => showDialog<void>(context: context, builder: (_) => const _ShiftDialog()),
                ),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 760 ? 3 : 1;
                final w = (c.maxWidth - 14 * (cols - 1)) / cols;
                final counted = limit == null ? hoursOf(thisWeek) : hoursOf(thisWeek, weekdaysOnly: limit.weekendExempt);
                final cards = [
                  _StatCard(
                    gradient: Palette.brand,
                    icon: Icons.timer_outlined,
                    label: context.tr('Hours this week'),
                    value: hoursOf(thisWeek).toStringAsFixed(1),
                    note: limit == null
                        ? context.tr('Set your visa type in the Visa Hours Checker to see your limit.')
                        : context.tr('{hours} of {limit} h count toward your visa limit', {'hours': counted.toStringAsFixed(1), 'limit': limit.weeklyHours}),
                  ),
                  _StatCard(gradient: Palette.fresh, icon: Icons.payments_outlined, label: context.tr('Pay this week'), value: '₩${formatNumber(payOf(thisWeek))}', note: context.tr('Before tax and deductions')),
                  _StatCard(gradient: Palette.warm, icon: Icons.calendar_month_outlined, label: context.tr('Pay this month'), value: '₩${formatNumber(payOf(thisMonth))}',
                      note: context.tr('{hours} hours', {'hours': hoursOf(thisMonth).toStringAsFixed(1)})),
                ];
                return Wrap(spacing: 14, runSpacing: 14, children: [
                  for (var i = 0; i < cards.length; i++) SizedBox(width: w, child: FadeSlideIn(delay: i * 70, child: cards[i])),
                ]);
              }),
              if (limit != null && hoursOf(thisWeek, weekdaysOnly: limit.weekendExempt) > limit.weeklyHours) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: context.appColors.danger.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                  child: Text(context.tr('You are over your limit this week. Working over the limit can lead to losing your work permission.'),
                      style: TextStyle(color: context.appColors.danger, fontWeight: FontWeight.w700)),
                ),
              ],
              const SizedBox(height: 20),
              if (snap.hasError)
                ErrorState(error: snap.error!)
              else if (!snap.hasData)
                const LoadingState()
              else if (shifts.isEmpty)
                EmptyState(
                  icon: Icons.timer_outlined,
                  title: context.tr('No shifts logged yet'),
                  message: context.tr('Add each shift you work to keep track of your hours and pay.'),
                )
              else
                for (final k in keys)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Row(children: [
                            Expanded(
                              child: Text(context.tr('Week of {date}', {'date': formatDate(k)}),
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                            ),
                            Text(context.tr('{hours} h • ₩{pay}', {'hours': hoursOf(weeks[k]!).toStringAsFixed(1), 'pay': formatNumber(payOf(weeks[k]!))}),
                                style: TextStyle(fontWeight: FontWeight.w800, color: context.colors.primary)),
                          ]),
                          const Divider(height: 18),
                          for (final s in weeks[k]!)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: Palette.accents[(parseDate(s['date'])?.weekday ?? 1) % Palette.accents.length],
                                foregroundColor: Colors.white,
                                child: Text(context.tr(JobOptionsShort.dayShort(parseDate(s['date'])?.weekday ?? 1)), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                              ),
                              title: Text('${formatDate(parseDate(s['date']))} • ${(s['workplace'] ?? '').toString().isEmpty ? context.tr('Shift') : s['workplace']}'),
                              subtitle: Text([
                                context.tr('{hours} h', {'hours': ((s['hours'] as num?) ?? 0).toString()}),
                                if (s['wage'] is num && (s['wage'] as num) > 0) '₩${formatNumber((s['wage'] as num).round())}/h',
                                if ((s['note'] ?? '').toString().isNotEmpty) s['note'].toString(),
                              ].join(' • ')),
                              trailing: IconButton(
                                tooltip: context.tr('Delete'),
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(s),
                              ),
                            ),
                        ]),
                      ),
                    ),
                  ),
            ]);
          },
        ),
      ),
    );
  }
}

/// Short weekday labels used in the tracker.
class JobOptionsShort {
  JobOptionsShort._();
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static String dayShort(int weekday) => _days[(weekday - 1).clamp(0, 6).toInt()];
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.gradient, required this.icon, required this.label, required this.value, required this.note});
  final Gradient gradient;
  final IconData icon;
  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 10),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(note, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
      ]),
    );
  }
}

class _ShiftDialog extends StatefulWidget {
  const _ShiftDialog();

  @override
  State<_ShiftDialog> createState() => _ShiftDialogState();
}

class _ShiftDialogState extends State<_ShiftDialog> {
  final _form = GlobalKey<FormState>();
  final _workplace = TextEditingController();
  final _wage = TextEditingController();
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  TimeOfDay _start = const TimeOfDay(hour: 18, minute: 0);
  TimeOfDay _end = const TimeOfDay(hour: 22, minute: 0);
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Suggest the workplace and wage of an accepted job.
    for (final a in StudentActivity.instance.applicationsByJob.values) {
      if (a.status == 'Accepted') {
        _workplace.text = a.companyName;
        final wage = a.data['hourlyWage'];
        if (wage is num) _wage.text = wage.round().toString();
        break;
      }
    }
  }

  @override
  void dispose() {
    _workplace.dispose();
    _wage.dispose();
    _note.dispose();
    super.dispose();
  }

  double get _hours {
    var minutes = (_end.hour * 60 + _end.minute) - (_start.hour * 60 + _start.minute);
    if (minutes <= 0) minutes += 24 * 60;
    return minutes / 60.0;
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await HubFirebaseService.instance.addShift(
        date: _date,
        hours: double.parse(_hours.toStringAsFixed(2)),
        wage: int.tryParse(_wage.text.replaceAll(',', '').trim()) ?? 0,
        workplace: _workplace.text,
        note: _note.text,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(context.tr('Add shift')),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_outlined),
                title: Text(context.tr('Date')),
                subtitle: Text(formatDate(_date)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime.now().subtract(const Duration(days: 365)),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              Row(children: [
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.tr('Start')),
                    subtitle: Text(loc.formatTimeOfDay(_start, alwaysUse24HourFormat: true)),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: _start);
                      if (t != null) setState(() => _start = t);
                    },
                  ),
                ),
                Expanded(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(context.tr('End')),
                    subtitle: Text(loc.formatTimeOfDay(_end, alwaysUse24HourFormat: true)),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: _end);
                      if (t != null) setState(() => _end = t);
                    },
                  ),
                ),
              ]),
              Text(context.tr('{hours} hours', {'hours': _hours.toStringAsFixed(1)}), style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextFormField(controller: _workplace, decoration: InputDecoration(labelText: context.tr('Workplace'))),
              const SizedBox(height: 12),
              TextFormField(
                controller: _wage,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: context.tr('Hourly wage (KRW)')),
                validator: (v) {
                  final t = (v ?? '').replaceAll(',', '').trim();
                  if (t.isEmpty) return null;
                  return int.tryParse(t) == null ? context.tr('Enter the hourly wage in won.') : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _note, decoration: InputDecoration(labelText: context.tr('Note (optional)'))),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel'))),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(context.tr('Save')),
        ),
      ],
    );
  }
}
