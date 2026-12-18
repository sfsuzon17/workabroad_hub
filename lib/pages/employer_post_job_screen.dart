import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../core/work_rules.dart';
import '../models/job.dart';
import '../portal/employer_portal.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/common.dart';
import '../widgets/job_widgets.dart';
import '../widgets/map_widgets.dart';

/// Five-step job form used for new jobs (inside the portal) and for editing
/// (pushed as its own page). A valid job is published immediately — there is
/// no approval step.
class EmployerPostJobScreen extends StatefulWidget {
  const EmployerPostJobScreen({super.key, this.job, this.template, this.onDone});

  /// Existing job when editing.
  final Job? job;

  /// Job to copy when posting a similar job (a new job is created).
  final Job? template;

  /// Called with the job ID after a successful save.
  final void Function(String jobId)? onDone;

  /// Opens the editor for [job] as a full page.
  static Future<void> edit(BuildContext context, Job job) {
    return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(context.tr('Edit job'))),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: EmployerPostJobScreen(job: job, onDone: (_) => Navigator.of(context).pop()),
        ),
      ),
    ));
  }

  /// Opens the form pre-filled from [job] to post a new, similar job.
  static Future<void> duplicate(BuildContext context, Job job) {
    return Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(context.tr('Post similar job'))),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: EmployerPostJobScreen(template: job, onDone: (_) => Navigator.of(context).pop()),
        ),
      ),
    ));
  }

  @override
  State<EmployerPostJobScreen> createState() => _EmployerPostJobScreenState();
}

class _EmployerPostJobScreenState extends State<EmployerPostJobScreen> {
  static const _textKeys = [
    'title', 'companyName', 'vacancies', 'description', 'responsibilities', 'requirements', 'skills', 'experience',
    'location', 'hourlyWage', 'workingHours', 'contactPerson', 'contactEmail', 'contactPhone', 'instructions',
  ];
  static const _stepTitles = ['Job Information', 'Job Details', 'Employment Information', 'Application Information', 'Preview and Publish'];

  final _forms = List.generate(4, (_) => GlobalKey<FormState>());
  final _c = {for (final k in _textKeys) k: TextEditingController()};
  String _category = '';
  String _korean = 'Any';
  String _english = 'Any';
  String _type = 'Part-time';
  final Set<String> _days = {};
  DateTime? _start;
  DateTime? _deadline;
  int _step = 0;
  bool _saving = false;
  final _questions = List.generate(3, (_) => TextEditingController());
  double? _lat;
  double? _lng;

  bool get _editing => widget.job != null;

  @override
  void initState() {
    super.initState();
    final j = widget.job ?? widget.template;
    if (j != null) {
      final d = j.data;
      String v(String k) => (d[k] ?? '').toString();
      for (final k in _textKeys) {
        _c[k]!.text = v(k);
      }
      _c['vacancies']!.text = j.vacancies?.toString() ?? '';
      _c['hourlyWage']!.text = j.hourlyWage?.toString() ?? '';
      _c['skills']!.text = j.skills.join(', ');
      _category = JobCategory.ids.contains(j.category) ? j.category : '';
      _korean = _normaliseLevel(j.koreanLevel);
      _english = _normaliseLevel(j.englishLevel);
      _type = JobOptions.employmentTypes.contains(j.employmentType) ? j.employmentType : 'Part-time';
      _days.addAll(JobOptions.weekdays.where((day) => j.workingDays.toLowerCase().contains(day.toLowerCase())));
      for (var i = 0; i < j.questions.length && i < 3; i++) {
        _questions[i].text = j.questions[i];
      }
      _lat = j.lat;
      _lng = j.lng;
      // A copied job gets new dates.
      _start = widget.template == null ? j.startDate : null;
      _deadline = widget.template == null ? j.applicationDeadline : null;
    } else {
      // Pre-fill company details from the employer profile.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final store = EmployerNav.of(context).store;
        if (_c['companyName']!.text.isEmpty) _c['companyName']!.text = store.companyName;
        if (_c['contactPerson']!.text.isEmpty) _c['contactPerson']!.text = (store.profile['contactPerson'] ?? '').toString();
        if (_c['contactEmail']!.text.isEmpty) _c['contactEmail']!.text = (store.profile['email'] ?? '').toString();
        if (_c['contactPhone']!.text.isEmpty) _c['contactPhone']!.text = (store.profile['phone'] ?? '').toString();
        if (_c['location']!.text.isEmpty) _c['location']!.text = (store.profile['address'] ?? '').toString();
        setState(() {});
      });
    }
  }

  static String _normaliseLevel(String v) {
    final i = JobOptions.levelIndex(v);
    final last = JobOptions.requirementLevels.length - 1;
    return JobOptions.requirementLevels[i < 0 ? 0 : (i > last ? last : i)];
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final c in _questions) {
      c.dispose();
    }
    super.dispose();
  }

  String _v(String k) => _c[k]!.text.trim();

  /// Share of fields filled in, shown as the completion percentage.
  int get _completion {
    final checks = [
      ..._textKeys.map((k) => _v(k).isNotEmpty),
      _category.isNotEmpty,
      _days.isNotEmpty,
      _start != null,
      _deadline != null,
    ];
    return (checks.where((c) => c).length / checks.length * 100).round();
  }

  Map<String, dynamic> _payload() {
    final wage = int.tryParse(_v('hourlyWage').replaceAll(',', ''));
    final days = JobOptions.weekdays.where(_days.contains).toList();
    return {
      'title': _v('title'),
      'category': _category,
      'companyName': _v('companyName'),
      'vacancies': int.tryParse(_v('vacancies')) ?? 1,
      'description': _v('description'),
      'responsibilities': _v('responsibilities'),
      'requirements': _v('requirements'),
      'skills': _v('skills'),
      'korean': _korean,
      'english': _english,
      'experience': _v('experience').isEmpty ? 'Any' : _v('experience'),
      'location': _v('location'),
      'hourlyWage': wage,
      'salary': wage == null ? '' : '₩${formatNumber(wage)} / hour',
      'employmentType': _type,
      'workingDays': days.join(', '),
      'workingHours': _v('workingHours'),
      'schedule': [days.map((d) => d.substring(0, 3)).join(', '), _v('workingHours')].where((e) => e.isNotEmpty).join(' • '),
      'startDate': _start == null ? '' : formatDate(_start),
      'applicationDeadline': _deadline == null ? '' : formatDate(_deadline),
      'contactPerson': _v('contactPerson'),
      'contactEmail': _v('contactEmail'),
      'contactPhone': _v('contactPhone'),
      'instructions': _v('instructions'),
      'questions': [for (final q in _questions) if (q.text.trim().isNotEmpty) q.text.trim()],
      'lat': _lat,
      'lng': _lng,
    };
  }

  bool _validateStep(int step) {
    if (step >= 4) return true;
    final ok = _forms[step].currentState?.validate() ?? false;
    if (step == 2 && _days.isEmpty) {
      showSnack(context, context.tr('Select at least one working day.'), error: true);
      return false;
    }
    if (step == 3 && _deadline == null) {
      showSnack(context, context.tr('Choose an application deadline.'), error: true);
      return false;
    }
    return ok;
  }

  void _next() {
    if (!_validateStep(_step)) return;
    setState(() => _step++);
  }

  void _goTo(int step) {
    if (step <= _step) {
      setState(() => _step = step);
      return;
    }
    for (var s = _step; s < step; s++) {
      if (!_validateStep(s)) {
        setState(() => _step = s);
        return;
      }
    }
    setState(() => _step = step);
  }

  Future<void> _publish() async {
    if (_saving) return;
    // Every step was validated on the way here; re-check the key fields in
    // case the user jumped back and cleared one.
    if (_v('title').isEmpty || _category.isEmpty || _v('description').isEmpty || _v('location').isEmpty ||
        _v('hourlyWage').isEmpty || _days.isEmpty || _deadline == null || _v('contactEmail').isEmpty) {
      showSnack(context, context.tr('Some required fields are empty. Please review the steps.'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      String id;
      if (_editing) {
        id = widget.job!.id;
        await HubFirebaseService.instance.updateJob(id, _payload());
      } else {
        id = await HubFirebaseService.instance.createJob(_payload());
      }
      if (!mounted) return;
      showSnack(context, context.tr(_editing ? 'Your job listing has been updated.' : 'Your job is published and now visible to students.'));
      widget.onDone?.call(id);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate({required bool deadline}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = deadline ? _deadline : _start;
    final first = deadline ? today.add(const Duration(days: 1)) : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(first) ? current : first,
      firstDate: first,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      if (deadline) {
        _deadline = picked;
      } else {
        _start = picked;
      }
    });
  }

  Future<void> _pickOnMap() async {
    final picked = await pickLocation(context, initial: _lat == null ? null : LatLng(_lat!, _lng!));
    if (picked == null || !mounted) return;
    setState(() {
      if (picked == kRemovePin) {
        _lat = null;
        _lng = null;
      } else {
        _lat = picked.latitude;
        _lng = picked.longitude;
      }
    });
  }

  // ------------------------------------------------------------------ UI

  Widget _field(String key, String label, {int lines = 1, String? hint, TextInputType? type, bool required = true, FormFieldValidator<String>? validator}) {
    return TextFormField(
      controller: _c[key],
      maxLines: lines,
      keyboardType: type,
      onChanged: (_) => setState(() {}),
      validator: validator ?? (required ? (v) => Validators.required(context, v) : null),
      decoration: InputDecoration(
        labelText: required ? '${context.tr(label)} *' : context.tr(label),
        hintText: hint == null ? null : context.tr(hint),
        alignLabelWithHint: lines > 1,
      ),
    );
  }

  Widget _dropdown(String label, String value, List<String> options, ValueChanged<String> onChanged, {bool required = false}) {
    return DropdownButtonFormField<String>(
      initialValue: value.isEmpty ? null : value,
      isExpanded: true,
      validator: required ? (v) => (v == null || v.isEmpty) ? context.tr('This field is required.') : null : null,
      decoration: InputDecoration(labelText: required ? '${context.tr(label)} *' : context.tr(label)),
      items: [for (final o in options) DropdownMenuItem(value: o, child: Text(context.tr(o)))],
      onChanged: (v) => setState(() => onChanged(v ?? '')),
    );
  }

  Widget _grid(List<Widget> children) => LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 620 ? 2 : 1;
        final w = (c.maxWidth - 14 * (cols - 1)) / cols;
        return Wrap(spacing: 14, runSpacing: 14, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });

  Widget _dateField(String label, DateTime? value, VoidCallback onTap, {bool required = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: required ? '${context.tr(label)} *' : context.tr(label),
          suffixIcon: const Icon(Icons.calendar_month_outlined),
        ),
        child: Text(value == null ? context.tr('Select date') : formatDate(value)),
      ),
    );
  }

  Widget _stepBody(int step) {
    switch (step) {
      case 0:
        return Form(
          key: _forms[0],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field('title', 'Job title', hint: 'e.g. Cafe Barista (weekends)'),
            const SizedBox(height: 14),
            _grid([
              _dropdown('Job category', _category, JobCategory.ids, (v) => _category = v, required: true),
              _field('companyName', 'Company name'),
              _field('vacancies', 'Number of vacancies', type: TextInputType.number, validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                if (n == null || n < 1) return context.tr('Enter a number of 1 or more.');
                return null;
              }),
            ]),
            const SizedBox(height: 14),
            _field('description', 'Job description', lines: 5, hint: 'What the job is about and what a typical shift looks like'),
          ]),
        );
      case 1:
        return Form(
          key: _forms[1],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field('responsibilities', 'Responsibilities', lines: 4, required: false, hint: 'One per line'),
            const SizedBox(height: 14),
            _field('requirements', 'Requirements', lines: 4, required: false, hint: 'One per line'),
            const SizedBox(height: 14),
            _field('skills', 'Required skills', required: false, hint: 'Separate with commas, e.g. customer service, barista'),
            const SizedBox(height: 14),
            _grid([
              _dropdown('Korean language requirement', _korean, JobOptions.requirementLevels, (v) => _korean = v),
              _dropdown('English language requirement', _english, JobOptions.requirementLevels, (v) => _english = v),
            ]),
            const SizedBox(height: 14),
            _field('experience', 'Experience requirement', required: false, hint: 'e.g. No experience needed'),
            const SizedBox(height: 18),
            Text(context.tr('Screening questions (optional)'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(context.tr('Applicants must answer these when they apply. Up to three.'), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextFormField(
                  controller: _questions[i],
                  maxLength: 200,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: context.tr('Question {n}', {'n': i + 1}),
                    hintText: i == 0 ? context.tr('e.g. Can you work on weekends?') : null,
                    counterText: '',
                  ),
                ),
              ),
          ]),
        );
      case 2:
        return Form(
          key: _forms[2],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field('location', 'Work location', hint: 'e.g. Haeundae-gu, Busan'),
            const SizedBox(height: 14),
            _grid([
              _field('hourlyWage', 'Hourly wage (KRW)', type: TextInputType.number, hint: 'e.g. 11000', validator: (v) {
                final n = int.tryParse((v ?? '').replaceAll(',', '').trim());
                if (n == null || n <= 0) return context.tr('Enter the hourly wage in won.');
                final min = minimumWageForJob(_start);
                if (n < min) return context.tr('Must be at least the legal minimum wage of ₩{min}/hour.', {'min': formatNumber(min)});
                return null;
              }),
              _dropdown('Employment type', _type, JobOptions.employmentTypes, (v) => _type = v, required: true),
              _field('workingHours', 'Working hours', hint: 'e.g. 18:00 - 22:00'),
              _dateField('Start date', _start, () => _pickDate(deadline: false)),
            ]),
            const SizedBox(height: 6),
            Text(
              context.tr('Legal minimum wage: ₩{y2026}/hour in 2026, ₩{y2027}/hour from 1 January 2027.',
                  {'y2026': formatNumber(minimumWageOn(DateTime(2026))), 'y2027': formatNumber(minimumWageOn(DateTime(2027)))}),
              style: TextStyle(fontSize: 12, color: context.appColors.muted),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              OutlinedButton.icon(
                onPressed: _pickOnMap,
                icon: Icon(_lat == null ? Icons.add_location_alt_outlined : Icons.edit_location_alt_outlined),
                label: Text(context.tr(_lat == null ? 'Pin location on map (optional)' : 'Change map pin')),
              ),
              if (_lat != null)
                Text(context.tr('Pinned: {lat}, {lng}', {'lat': _lat!.toStringAsFixed(4), 'lng': _lng!.toStringAsFixed(4)}),
                    style: TextStyle(fontSize: 12, color: context.appColors.muted)),
            ]),
            const SizedBox(height: 14),
            Text('${context.tr('Working days')} *', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final d in JobOptions.weekdays)
                FilterChip(
                  label: Text(context.tr(d)),
                  selected: _days.contains(d),
                  onSelected: (on) => setState(() => on ? _days.add(d) : _days.remove(d)),
                ),
            ]),
          ]),
        );
      case 3:
        return Form(
          key: _forms[3],
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _grid([
              _dateField('Application deadline', _deadline, () => _pickDate(deadline: true), required: true),
              _field('contactPerson', 'Contact person'),
              _field('contactEmail', 'Contact email', type: TextInputType.emailAddress, validator: (v) => Validators.email(context, v)),
              _field('contactPhone', 'Company contact number', type: TextInputType.phone, required: false,
                  hint: 'e.g. 051-123-4567', validator: (v) => Validators.phone(context, v)),
            ]),
            const SizedBox(height: 14),
            _field('instructions', 'Additional instructions', lines: 3, required: false, hint: 'e.g. Bring your alien registration card to the interview'),
          ]),
        );
      default:
        final preview = Job(widget.job?.id ?? 'preview', {
          ..._payload(),
          'companyLogoUrl': widget.job?.companyLogoUrl ?? '',
          'status': 'active',
          'createdAt': widget.job?.createdAt ?? DateTime.now(),
        });
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr('Review everything before publishing. Tap a step above to make changes.'), style: TextStyle(color: context.appColors.muted)),
          const SizedBox(height: 14),
          Container(
            constraints: const BoxConstraints(maxHeight: 640),
            decoration: BoxDecoration(border: Border.all(color: context.appColors.border), borderRadius: BorderRadius.circular(16)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _PreviewOnly(child: JobDetailsView(job: preview, inDialog: false, preview: true)),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Icon(Icons.bolt, color: context.appColors.success),
            const SizedBox(width: 6),
            Expanded(child: Text(context.tr('Your job goes live immediately after publishing. No approval is needed.'))),
          ]),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1200;
    final completion = _completion;

    final stepper = Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(context.tr('Step {n} of {total}', {'n': _step + 1, 'total': 5}), style: const TextStyle(fontWeight: FontWeight.w700))),
            Text(context.tr('{n}% complete', {'n': completion}), style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: (_step + 1) / 5),
            duration: const Duration(milliseconds: 350),
            builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8)),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (var i = 0; i < 5; i++) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _goTo(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= _step ? context.colors.primary : context.appColors.border,
                        ),
                        child: i < _step
                            ? Icon(Icons.check, size: 16, color: context.colors.onPrimary)
                            : Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w800, color: i <= _step ? context.colors.onPrimary : context.appColors.muted)),
                      ),
                      const SizedBox(width: 6),
                      Text(context.tr(_stepTitles[i]), style: TextStyle(fontWeight: i == _step ? FontWeight.w800 : FontWeight.w500)),
                    ]),
                  ),
                ),
                if (i < 4) Container(width: 18, height: 2, color: context.appColors.border),
              ],
            ]),
          ),
        ]),
      ),
    );

    final formCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr(_stepTitles[_step]), style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(key: ValueKey(_step), child: _stepBody(_step)),
          ),
          const SizedBox(height: 20),
          Row(children: [
            if (_step > 0)
              OutlinedButton.icon(
                onPressed: _saving ? null : () => setState(() => _step--),
                icon: const Icon(Icons.arrow_back),
                label: Text(context.tr('Back')),
              ),
            const Spacer(),
            if (_step < 4)
              FilledButton.icon(onPressed: _next, icon: const Icon(Icons.arrow_forward), label: Text(context.tr('Next')))
            else
              FilledButton.icon(
                onPressed: _saving ? null : _publish,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(_editing ? Icons.save_outlined : Icons.publish),
                label: Text(context.tr(_editing ? 'Save changes' : 'Publish Job')),
              ),
          ]),
        ]),
      ),
    );

    final livePreview = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.tr('Live preview'), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(context.tr('This is how students will see your job card.'), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
          const SizedBox(height: 12),
          IgnorePointer(
            child: JobCard(job: Job('preview', {..._payload(), 'status': 'active', 'createdAt': DateTime.now()})),
          ),
        ]),
      ),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!_editing) ...[
        Text(context.tr('Post a Job'), style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(context.tr('Fill in the five steps. Fields marked * are required.'), style: TextStyle(color: context.appColors.muted)),
        const SizedBox(height: 16),
      ],
      stepper,
      const SizedBox(height: 16),
      if (wide && _step < 4)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 3, child: formCard),
          const SizedBox(width: 16),
          Expanded(flex: 2, child: livePreview),
        ])
      else ...[
        formCard,
        if (_step < 4) ...[const SizedBox(height: 16), livePreview],
      ],
    ]);
  }
}

/// Hides the action bar of [JobDetailsView] in the preview (no Apply/Save).
class _PreviewOnly extends StatelessWidget {
  const _PreviewOnly({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(height: 620, child: IgnorePointer(child: child));
}
