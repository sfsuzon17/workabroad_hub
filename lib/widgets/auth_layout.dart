import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../services/auth_service.dart';
import 'site_frame.dart';

/// Focused layout for the login and registration forms (no site header or
/// footer), with language and theme controls in the corner.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, required this.subtitle, required this.icon, required this.child});
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => Navigator.of(context).maybePop()),
        title: BrandLogo(onTap: () => AppNav.home(context)),
        actions: const [LanguageButton(), ThemeToggleButton(), SizedBox(width: 8)],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(26),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: context.appColors.softBlue, shape: BoxShape.circle),
                        child: Icon(icon, size: 30, color: context.colors.primary),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(title, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted)),
                    const SizedBox(height: 22),
                    child,
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared validators. They return translation keys, translated by the caller.
class Validators {
  Validators._();

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? required(BuildContext context, String? v) =>
      (v == null || v.trim().isEmpty) ? context.tr('This field is required.') : null;

  static String? email(BuildContext context, String? v) {
    if (v == null || v.trim().isEmpty) return context.tr('This field is required.');
    return _email.hasMatch(v.trim()) ? null : context.tr('Please enter a valid email address.');
  }

  static String? password(BuildContext context, String? v) {
    if (v == null || v.isEmpty) return context.tr('This field is required.');
    return v.length < 6 ? context.tr('Password must be at least 6 characters.') : null;
  }

  static String? optionalEmail(BuildContext context, String? v) =>
      (v == null || v.trim().isEmpty) ? null : email(context, v);

  static String? phone(BuildContext context, String? v) {
    if (v == null || v.trim().isEmpty) return null;
    return RegExp(r'^[0-9+\-\s()]{7,20}$').hasMatch(v.trim()) ? null : context.tr('Please enter a valid phone number.');
  }
}

/// Password field with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, required this.label, this.validator, this.onSubmitted});
  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      validator: widget.validator,
      onFieldSubmitted: widget.onSubmitted,
      autofillHints: const [AutofillHints.password],
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: context.tr(_hidden ? 'Show password' : 'Hide password'),
          icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

/// "Continue with Google" button. The first
/// sign-in creates an Employee or Employer account (as chosen); later
/// sign-ins must use the same account type.
class SocialSignInButtons extends StatefulWidget {
  const SocialSignInButtons({super.key, required this.employer, this.onError});
  final bool employer;
  final ValueChanged<String>? onError;

  @override
  State<SocialSignInButtons> createState() => _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends State<SocialSignInButtons> {
  SocialProvider? _busy;

  Future<void> _go(SocialProvider p) async {
    if (_busy != null) return;
    setState(() => _busy = p);
    try {
      await AuthService.instance.signInWithSocial(p, employer: widget.employer);
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (!mounted) return;
      final msg = friendlyError(context, e);
      if (widget.onError != null) {
        widget.onError!(msg);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget button(SocialProvider p, Widget icon, String label) => OutlinedButton(
          onPressed: _busy == null ? () => _go(p) : null,
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _busy == p ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : icon,
            const SizedBox(width: 10),
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      button(SocialProvider.google, const _GoogleMark(), context.tr('Continue with Google')),
      const SizedBox(height: 16),
      Row(children: [
        const Expanded(child: Divider()),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(context.tr('or use email'), style: TextStyle(color: context.appColors.muted))),
        const Expanded(child: Divider()),
      ]),
      const SizedBox(height: 16),
    ]);
  }
}

/// Simple four-colour "G" mark (drawn, not an image asset).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) => SizedBox(width: 22, height: 22, child: CustomPaint(painter: _GooglePainter()));
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    Paint p(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    const pi = 3.1415926535;
    canvas.drawArc(rect, -pi / 4, -pi / 2, false, p(const Color(0xFFEA4335)));
    canvas.drawArc(rect, -3 * pi / 4, -pi / 2, false, p(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 3 * pi / 4, -pi / 2, false, p(const Color(0xFF34A853)));
    canvas.drawArc(rect, pi / 4, -pi / 4, false, p(const Color(0xFF4285F4)));
    canvas.drawLine(Offset(size.width / 2, size.height / 2), Offset(size.width - stroke / 2, size.height / 2), p(const Color(0xFF4285F4)));
  }

  @override
  bool shouldRepaint(_GooglePainter oldDelegate) => false;
}
