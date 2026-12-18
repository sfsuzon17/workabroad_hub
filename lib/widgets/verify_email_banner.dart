import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../services/hub_firebase_service.dart';
import 'common.dart';

/// Reminds email/password users to verify their email address. Hidden for
/// Google accounts (already verified) and once verified.
class VerifyEmailBanner extends StatefulWidget {
  const VerifyEmailBanner({super.key});

  @override
  State<VerifyEmailBanner> createState() => _VerifyEmailBannerState();
}

class _VerifyEmailBannerState extends State<VerifyEmailBanner> {
  bool _verified = false;
  bool _busy = false;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _verified = Session.instance.user?.emailVerified ?? true;
  }

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await HubFirebaseService.instance.sendEmailVerification();
      if (mounted) showSnack(context, context.tr('Verification email sent. Check your inbox and spam folder.'));
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    try {
      final ok = await HubFirebaseService.instance.refreshEmailVerified();
      if (!mounted) return;
      setState(() => _verified = ok);
      showSnack(context, context.tr(ok ? 'Thank you! Your email is verified.' : 'Not verified yet. Open the link in the email first.'), error: !ok);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(context, e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_verified || _hidden || !Session.instance.isSignedIn || !HubFirebaseService.instance.hasPasswordLogin) {
      return const SizedBox.shrink();
    }
    final c = context.appColors.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Icon(Icons.mark_email_unread_outlined, color: c),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(context.tr('Please verify your email address ({email}). It helps keep accounts safe.',
              {'email': Session.instance.user?.email ?? ''})),
        ),
        TextButton(onPressed: _busy ? null : _resend, child: Text(context.tr('Resend email'))),
        FilledButton.tonal(onPressed: _busy ? null : _check, child: Text(context.tr("I've verified"))),
        IconButton(tooltip: context.tr('Hide'), onPressed: () => setState(() => _hidden = true), icon: const Icon(Icons.close, size: 18)),
      ]),
    );
  }
}
