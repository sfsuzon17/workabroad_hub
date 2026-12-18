import 'package:flutter/material.dart';

import '../core/app_preferences.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../services/hub_firebase_service.dart';
import 'auth_layout.dart';
import 'common.dart';
import 'onboarding.dart';
import 'site_frame.dart';

/// Settings shared by the student and employer portals. Every control here
/// changes real behaviour; nothing is shown that is not implemented.
class SettingsBody extends StatelessWidget {
  const SettingsBody({super.key, required this.employer});
  final bool employer;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) {
        final prefs = AppPreferences.instance;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(title: context.tr('Settings'), subtitle: context.tr('Changes are applied immediately and saved on this device.')),
          const SizedBox(height: 18),
          _Section(
            icon: Icons.palette_outlined,
            title: context.tr('Appearance'),
            children: [
              Text(context.tr('Theme'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined), label: Text(context.tr('Light'))),
                  ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined), label: Text(context.tr('Dark'))),
                ],
                selected: {prefs.themeMode},
                onSelectionChanged: (s) => prefs.setTheme(s.first),
              ),
              const SizedBox(height: 18),
              Text(context.tr('Language'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'en', label: Text('English')),
                  ButtonSegment(value: 'ko', label: Text('한국어')),
                ],
                selected: {prefs.locale.languageCode},
                onSelectionChanged: (s) => prefs.setLanguage(s.first),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.notifications_outlined,
            title: context.tr('Notifications'),
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr(employer ? 'New applicant notifications' : 'Application status notifications')),
                subtitle: Text(context.tr(employer
                    ? 'Show a notification and badge when someone applies to your job.'
                    : 'Show a notification and badge when an employer updates your application.')),
                value: employer ? prefs.applicantAlerts : prefs.applicationAlerts,
                onChanged: (v) => employer ? prefs.setApplicantAlerts(v) : prefs.setApplicationAlerts(v),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Section(
            icon: Icons.manage_accounts_outlined,
            title: context.tr('Account and security'),
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.email_outlined),
                title: Text(context.tr('Email')),
                subtitle: Text(Session.instance.user?.email ?? '-'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined),
                title: Text(context.tr('Account type')),
                subtitle: Text(context.tr(employer ? 'Employer' : 'Employee')),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.key_outlined),
                title: Text(context.tr('Sign-in method')),
                subtitle: Text(HubFirebaseService.instance.hasPasswordLogin ? context.tr('Email and password') : context.tr('Google account')),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 10, runSpacing: 10, children: [
                // Google accounts have no password to change.
                if (HubFirebaseService.instance.hasPasswordLogin)
                  OutlinedButton.icon(
                    onPressed: () => showDialog<void>(context: context, builder: (_) => const _ChangePasswordDialog()),
                    icon: const Icon(Icons.lock_reset),
                    label: Text(context.tr('Change password')),
                  ),
                OutlinedButton.icon(
                  onPressed: () => showTour(context, employer ? 'employer' : 'student'),
                  icon: const Icon(Icons.tour_outlined),
                  label: Text(context.tr('Show the tour again')),
                ),
                if (Session.instance.isOwner)
                  OutlinedButton.icon(
                    onPressed: () => AppNav.ownerAnalytics(context),
                    icon: const Icon(Icons.insights_outlined),
                    label: Text(context.tr('Admin panel')),
                  ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: context.colors.error, foregroundColor: context.colors.onError),
                  onPressed: () => confirmAndSignOut(context),
                  icon: const Icon(Icons.logout),
                  label: Text(context.tr('Log Out')),
                ),
              ]),
            ],
          ),
        ]);
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.children});
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: context.colors.primary),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
          const SizedBox(height: 16),
          ...children,
        ]),
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await HubFirebaseService.instance.changePassword(_current.text, _next.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final msg = context.tr('Your password has been changed.');
      Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('Change password')),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            PasswordField(controller: _current, label: context.tr('Current password'), validator: (v) => Validators.required(context, v)),
            const SizedBox(height: 12),
            PasswordField(controller: _next, label: context.tr('New password'), validator: (v) => Validators.password(context, v)),
            const SizedBox(height: 12),
            PasswordField(
              controller: _confirm,
              label: context.tr('Confirm new password'),
              validator: (v) => v != _next.text ? context.tr('Passwords do not match.') : null,
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: context.colors.error, fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(context.tr('Cancel'))),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(context.tr('Update password')),
        ),
      ],
    );
  }
}
