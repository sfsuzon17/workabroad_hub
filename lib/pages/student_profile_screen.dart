import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/job_categories.dart';
import '../core/session.dart';
import '../core/work_rules.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/common.dart';
import '../widgets/site_frame.dart';

/// Student profile: loaded from and saved to `users/{uid}`. Existing field
/// names (korean, english, preferredCategory, preferredLocation, availability,
/// availableDays, skills, expectedSalary, university, major) are kept.
class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({super.key});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{
    for (final k in ['name', 'phone', 'university', 'major', 'location', 'skills', 'languages', 'experience', 'expectedSalary'])
      k: TextEditingController(),
  };
  String _korean = '';
  String _english = '';
  String _category = '';
  String _region = '';
  String _availability = 'Flexible';
  String _visaProgram = '';
  int _topik = 0;
  bool _visaPreferential = false;
  final Set<String> _days = {};
  String _photoUrl = '';
  String _resumeUrl = '';
  String _resumeName = '';
  bool _saving = false;
  bool _uploadingPhoto = false;
  bool _uploadingResume = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load(Session.instance.profile);
  }

  void _load(Map<String, dynamic>? p) {
    if (p == null) return;
    String v(String k) => (p[k] ?? '').toString();
    for (final e in _c.entries) {
      e.value.text = v(e.key);
    }
    if (_c['name']!.text.isEmpty) _c['name']!.text = Session.instance.displayName;
    _korean = JobOptions.languageLevels.contains(v('korean')) ? v('korean') : '';
    _english = JobOptions.languageLevels.contains(v('english')) ? v('english') : '';
    _category = JobCategory.ids.contains(v('preferredCategory')) ? v('preferredCategory') : '';
    _region = JobOptions.regions.contains(v('preferredLocation')) ? v('preferredLocation') : '';
    _availability = JobOptions.availability.contains(v('availability')) ? v('availability') : 'Flexible';
    _days
      ..clear()
      ..addAll(((p['availableDays'] as List?) ?? const []).map((e) => e.toString()));
    _photoUrl = v('photoUrl');
    _resumeUrl = v('resumeUrl');
    _resumeName = v('resumeFileName');
    _visaProgram = VisaProgram.byId(v('visaProgram')) == null ? '' : v('visaProgram');
    _topik = int.tryParse(v('topikLevel')) ?? 0;
    _visaPreferential = p['visaPreferential'] == true;
    _loaded = true;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _completeness => profileCompleteness({
        for (final e in _c.entries) e.key: e.value.text,
        'photoUrl': _photoUrl,
        'resumeUrl': _resumeUrl,
        'korean': _korean,
        'english': _english,
        'preferredCategory': _category,
        'preferredLocation': _region,
        'availableDays': _days.toList(),
        'visaProgram': _visaProgram,
      }, includeResume: kStorageEnabled);

  Future<void> _pickPhoto() async {
    if (_uploadingPhoto) return;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'], withData: true);
      if (result == null || result.files.single.bytes == null) return;
      setState(() => _uploadingPhoto = true);
      final file = result.files.single;
      final url = await HubFirebaseService.instance.uploadUserImage(file.bytes!, file.name, employerLogo: false);
      await HubFirebaseService.instance.saveStudentProfile({'photoUrl': url});
      if (!mounted) return;
      setState(() => _photoUrl = url);
      showSnack(context, context.tr('Profile photo updated.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    final ok = await confirmDialog(
      context,
      title: context.tr('Remove profile photo?'),
      message: context.tr('Your initials will be shown instead.'),
      confirmLabel: context.tr('Remove'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _uploadingPhoto = true);
    try {
      await HubFirebaseService.instance.removeProfilePhoto(_photoUrl);
      if (!mounted) return;
      setState(() => _photoUrl = '');
      showSnack(context, context.tr('Profile photo removed.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _pickResume() async {
    if (_uploadingResume) return;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf'], withData: true);
      if (result == null || result.files.single.bytes == null) return;
      setState(() => _uploadingResume = true);
      final file = result.files.single;
      final url = await HubFirebaseService.instance.uploadResume(file.bytes!, file.name);
      await HubFirebaseService.instance.saveStudentProfile({'resumeUrl': url, 'resumeFileName': file.name});
      if (!mounted) return;
      setState(() {
        _resumeUrl = url;
        _resumeName = file.name;
      });
      showSnack(context, context.tr('Résumé uploaded.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _uploadingResume = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_form.currentState?.validate() ?? false)) {
      showSnack(context, context.tr('Please fix the highlighted fields.'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await HubFirebaseService.instance.saveStudentProfile({
        for (final e in _c.entries) e.key: e.value.text.trim(),
        'korean': _korean,
        'english': _english,
        'preferredCategory': _category,
        'preferredLocation': _region,
        'availability': _availability,
        'availableDays': JobOptions.weekdays.where(_days.contains).toList(),
        'visaProgram': _visaProgram,
        'topikLevel': _topik,
        'visaPreferential': _visaPreferential,
      });
      if (mounted) showSnack(context, context.tr('Your profile has been saved.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded && Session.instance.profile != null) _load(Session.instance.profile);
    final mobile = Breakpoints.isMobile(context);

    Widget text(String key, String label, {IconData? icon, int lines = 1, bool required = false, TextInputType? type, String? hint, FormFieldValidator<String>? validator}) {
      return TextFormField(
        controller: _c[key],
        maxLines: lines,
        keyboardType: type,
        onChanged: (_) => setState(() {}),
        validator: validator ?? (required ? (v) => Validators.required(context, v) : null),
        decoration: InputDecoration(labelText: required ? '${context.tr(label)} *' : context.tr(label), hintText: hint == null ? null : context.tr(hint), prefixIcon: icon == null ? null : Icon(icon)),
      );
    }

    Widget dropdown(String label, String value, List<String> options, ValueChanged<String> onChanged,
        {bool required = false, Map<String, String> labels = const {}}) {
      return DropdownButtonFormField<String>(
        initialValue: value.isEmpty ? null : value,
        isExpanded: true,
        validator: required ? (v) => (v == null || v.isEmpty) ? context.tr('This field is required.') : null : null,
        decoration: InputDecoration(labelText: required ? '${context.tr(label)} *' : context.tr(label)),
        items: [for (final o in options) DropdownMenuItem(value: o, child: Text(context.tr(labels[o] ?? o)))],
        onChanged: (v) => setState(() => onChanged(v ?? '')),
      );
    }

    Widget grid(List<Widget> children) => LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 640 ? 2 : 1;
          final w = (c.maxWidth - 14 * (cols - 1)) / cols;
          return Wrap(spacing: 14, runSpacing: 14, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
        });

    Widget card(String title, IconData icon, Widget child) => Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: context.colors.primary),
                const SizedBox(width: 8),
                Text(context.tr(title), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
              const SizedBox(height: 16),
              child,
            ]),
          ),
        );

    final completeness = _completeness;
    return SitePage(
      child: ContentWidth(
        maxWidth: 980,
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionHeader(title: context.tr('My Profile'), subtitle: context.tr('A complete profile gives you better job recommendations.')),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Wrap(spacing: 20, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Stack(children: [
                    UserAvatar(url: _photoUrl, name: _c['name']!.text, radius: 46),
                    if (_uploadingPhoto)
                      const Positioned.fill(child: Center(child: CircularProgressIndicator())),
                  ]),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_c['name']!.text.isEmpty ? Session.instance.displayName : _c['name']!.text,
                          style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                      Text(Session.instance.user?.email ?? '', style: TextStyle(color: context.appColors.muted)),
                      const SizedBox(height: 10),
                      Text(context.tr('Profile {n}% complete', {'n': completeness}), style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: 260,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: completeness / 100),
                          duration: const Duration(milliseconds: 500),
                          builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        OutlinedButton.icon(
                          onPressed: _uploadingPhoto ? null : _pickPhoto,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(context.tr(_photoUrl.isEmpty ? 'Upload photo' : 'Change photo')),
                        ),
                        if (_photoUrl.isNotEmpty)
                          TextButton.icon(
                            onPressed: _uploadingPhoto ? null : _removePhoto,
                            icon: Icon(Icons.delete_outline, color: context.colors.error),
                            label: Text(context.tr('Remove photo'), style: TextStyle(color: context.colors.error)),
                          ),
                      ]),
                      const SizedBox(height: 4),
                      Text(context.tr('JPG, PNG or WEBP, up to 5 MB.'), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            card('Personal information', Icons.person_outline, grid([
              text('name', 'Full name', icon: Icons.badge_outlined, required: true),
              TextFormField(
                initialValue: Session.instance.user?.email ?? '',
                readOnly: true,
                decoration: InputDecoration(labelText: context.tr('Email'), prefixIcon: const Icon(Icons.email_outlined), helperText: context.tr('Email cannot be changed here.')),
              ),
              text('phone', 'Phone number', icon: Icons.phone_outlined, type: TextInputType.phone, validator: (v) => Validators.phone(context, v)),
              text('location', 'Current location', icon: Icons.home_outlined, hint: 'e.g. Nam-gu, Busan'),
              text('university', 'University', icon: Icons.school_outlined),
              text('major', 'Department or major', icon: Icons.menu_book_outlined),
            ])),
            const SizedBox(height: 16),
            card('Job preferences', Icons.tune, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              grid([
                dropdown('Preferred job category', _category, JobCategory.ids, (v) => _category = v, required: true),
                dropdown('Preferred location', _region, JobOptions.regions, (v) => _region = v, required: true),
                dropdown('Preferred time of day', _availability, JobOptions.availability, (v) => _availability = v),
                text('expectedSalary', 'Expected hourly pay (KRW)', icon: Icons.payments_outlined, type: TextInputType.number, hint: 'e.g. 11000'),
              ]),
              const SizedBox(height: 16),
              Text(context.tr('Available days'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final d in JobOptions.weekdays)
                  FilterChip(
                    label: Text(context.tr(d)),
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() => on ? _days.add(d) : _days.remove(d)),
                  ),
              ]),
            ])),
            const SizedBox(height: 16),
            card('Visa and work permission', Icons.verified_user_outlined, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              grid([
                dropdown('Visa type and programme', _visaProgram, [for (final p in VisaProgram.all) p.id], (v) => _visaProgram = v,
                    labels: {for (final p in VisaProgram.all) p.id: p.label}),
                DropdownButtonFormField<int>(
                  initialValue: _topik,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('TOPIK / KIIP level')),
                  items: [
                    for (var i = 0; i <= 6; i++)
                      DropdownMenuItem(value: i, child: Text(i == 0 ? context.tr('None') : context.tr('Level {n}', {'n': i}))),
                  ],
                  onChanged: (v) => setState(() => _topik = v ?? 0),
                ),
              ]),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _visaPreferential,
                onChanged: (v) => setState(() => _visaPreferential = v),
                title: Text(context.tr('I qualify for extra hours')),
                subtitle: Text(context.tr('Certified university, A average last semester, TOPIK 5, or KIIP stage 5.')),
              ),
              Text(context.tr('Used by the Visa Hours Checker. Your visa details are private and not shared with employers.'),
                  style: TextStyle(fontSize: 12, color: context.appColors.muted)),
            ])),
            const SizedBox(height: 16),
            card('Skills and languages', Icons.psychology_outlined, Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              text('skills', 'Skills', icon: Icons.star_outline, required: true, hint: 'Separate with commas, e.g. customer service, barista, Excel'),
              const SizedBox(height: 14),
              grid([
                dropdown('Korean level', _korean, JobOptions.languageLevels, (v) => _korean = v, required: true),
                dropdown('English level', _english, JobOptions.languageLevels, (v) => _english = v),
              ]),
              const SizedBox(height: 14),
              text('languages', 'Other languages', icon: Icons.translate, hint: 'e.g. Vietnamese (native), Chinese (intermediate)'),
              const SizedBox(height: 14),
              text('experience', 'Work experience', lines: 4, hint: 'Previous jobs, roles and how long you worked there'),
            ])),
            if (kStorageEnabled) ...[
            const SizedBox(height: 16),
            card('Résumé', Icons.description_outlined, Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (_resumeUrl.isNotEmpty)
                ActionChip(
                  avatar: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(_resumeName.isEmpty ? context.tr('View résumé') : _resumeName),
                  onPressed: () => openLink(context, _resumeUrl),
                )
              else
                Text(context.tr('No résumé uploaded yet.'), style: TextStyle(color: context.appColors.muted)),
              OutlinedButton.icon(
                onPressed: _uploadingResume ? null : _pickResume,
                icon: _uploadingResume
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.upload_file),
                label: Text(context.tr(_resumeUrl.isEmpty ? 'Upload PDF' : 'Replace PDF')),
              ),
              Text(context.tr('PDF only, up to 10 MB. Employers can open it when you apply.'), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
            ])),
            ],
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_outlined),
                label: Text(context.tr('Save profile')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
