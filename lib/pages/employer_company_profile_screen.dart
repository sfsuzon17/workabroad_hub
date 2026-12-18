import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../portal/employer_portal.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/auth_layout.dart';
import '../widgets/common.dart';

/// Company profile (`employers/{uid}`). Saving also updates the company name
/// and logo shown on the employer's job listings.
class EmployerCompanyProfileScreen extends StatefulWidget {
  const EmployerCompanyProfileScreen({super.key});

  @override
  State<EmployerCompanyProfileScreen> createState() => _EmployerCompanyProfileScreenState();
}

class _EmployerCompanyProfileScreenState extends State<EmployerCompanyProfileScreen> {
  static const _keys = ['companyName', 'businessType', 'contactPerson', 'email', 'phone', 'address', 'website', 'description'];
  final _form = GlobalKey<FormState>();
  final _c = {for (final k in _keys) k: TextEditingController()};
  String _logo = '';
  bool _editing = false;
  bool _saving = false;
  bool _uploading = false;
  bool _initialised = false;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Map<String, dynamic> p) {
    for (final k in _keys) {
      _c[k]!.text = (p[k] ?? '').toString();
    }
    _logo = (p['logoUrl'] ?? '').toString();
  }

  Future<void> _pickLogo() async {
    if (_uploading) return;
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'], withData: true);
      if (result == null || result.files.single.bytes == null) return;
      setState(() => _uploading = true);
      final f = result.files.single;
      final url = await HubFirebaseService.instance.uploadUserImage(f.bytes!, f.name, employerLogo: true);
      if (!mounted) return;
      setState(() => _logo = url);
      showSnack(context, context.tr('Logo ready. Press Save to apply it.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await HubFirebaseService.instance.saveEmployerProfile({
        for (final k in _keys) k: _c[k]!.text.trim(),
        'logoUrl': _logo,
      });
      if (!mounted) return;
      setState(() => _editing = false);
      showSnack(context, context.tr('Company profile saved.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = EmployerNav.of(context).store;
    if (!store.profileLoaded) return const LoadingState();
    if (!_initialised || !_editing) {
      _fill(store.profile);
      _initialised = true;
    }

    Widget field(String key, String label, {int lines = 1, bool required = false, TextInputType? type, FormFieldValidator<String>? validator, IconData? icon}) {
      return TextFormField(
        controller: _c[key],
        readOnly: !_editing,
        maxLines: lines,
        keyboardType: type,
        validator: validator ?? (required ? (v) => Validators.required(context, v) : null),
        decoration: InputDecoration(
          labelText: required ? '${context.tr(label)} *' : context.tr(label),
          prefixIcon: icon == null ? null : Icon(icon),
          alignLabelWithHint: lines > 1,
        ),
      );
    }

    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(
          title: context.tr('Company Profile'),
          subtitle: context.tr('Students see this information on your job listings.'),
          trailing: _editing
              ? Wrap(spacing: 8, children: [
                  OutlinedButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _editing = false;
                              _fill(store.profile);
                            }),
                    child: Text(context.tr('Cancel')),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save_outlined),
                    label: Text(context.tr('Save')),
                  ),
                ])
              : FilledButton.icon(onPressed: () => setState(() => _editing = true), icon: const Icon(Icons.edit_outlined), label: Text(context.tr('Edit'))),
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(spacing: 20, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: 96,
                    height: 96,
                    color: context.appColors.softBlue,
                    child: imageProviderFor(_logo) == null
                        ? Icon(Icons.storefront_outlined, size: 44, color: context.colors.primary)
                        : Image(
                            image: imageProviderFor(_logo)!,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => Icon(Icons.broken_image_outlined, color: context.appColors.muted),
                          ),
                  ),
                ),
                if (_uploading) const Positioned.fill(child: Center(child: CircularProgressIndicator())),
              ]),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_c['companyName']!.text.isEmpty ? context.tr('Your company') : _c['companyName']!.text,
                      style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  if (_editing)
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      OutlinedButton.icon(
                        onPressed: _uploading ? null : _pickLogo,
                        icon: const Icon(Icons.upload_outlined),
                        label: Text(context.tr(_logo.isEmpty ? 'Upload logo' : 'Change logo')),
                      ),
                      if (_logo.isNotEmpty)
                        TextButton.icon(
                          onPressed: _uploading
                              ? null
                              : () {
                                  setState(() => _logo = '');
                                  showSnack(context, context.tr('Logo removed. Press Save to apply it.'));
                                },
                          icon: Icon(Icons.delete_outline, color: context.colors.error),
                          label: Text(context.tr('Remove logo'), style: TextStyle(color: context.colors.error)),
                        ),
                    ])
                  else
                    Text(context.tr('Press Edit to change your logo and details.'), style: TextStyle(color: context.appColors.muted)),
                  const SizedBox(height: 4),
                  Text(context.tr('JPG, PNG or WEBP, up to 5 MB.'), style: TextStyle(fontSize: 12, color: context.appColors.muted)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 640 ? 2 : 1;
              final w = (c.maxWidth - 14 * (cols - 1)) / cols;
              final fields = [
                field('companyName', 'Company name', required: true, icon: Icons.storefront_outlined),
                field('businessType', 'Business type', icon: Icons.category_outlined),
                field('contactPerson', 'Contact person', required: true, icon: Icons.person_outline),
                field('email', 'Business email', type: TextInputType.emailAddress, validator: (v) => Validators.optionalEmail(context, v), icon: Icons.email_outlined),
                field('phone', 'Phone number', type: TextInputType.phone, validator: (v) => Validators.phone(context, v), icon: Icons.phone_outlined),
                field('website', 'Website', type: TextInputType.url, icon: Icons.public, validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  final uri = Uri.tryParse(t.startsWith('http') ? t : 'https://$t');
                  return uri == null || !uri.host.contains('.') ? context.tr('Please enter a valid website address.') : null;
                }),
              ];
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 14, runSpacing: 14, children: [for (final f in fields) SizedBox(width: w, child: f)]),
                const SizedBox(height: 14),
                field('address', 'Address', icon: Icons.location_on_outlined),
                const SizedBox(height: 14),
                field('description', 'Company description', lines: 5),
              ]);
            }),
          ),
        ),
      ]),
    );
  }
}
