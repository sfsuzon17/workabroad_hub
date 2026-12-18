import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/site_frame.dart';
import 'employer_register_screen.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// First step of Login / Sign Up: choose Employee (student) or Employer.
class AuthChoiceScreen extends StatelessWidget {
  const AuthChoiceScreen({super.key, required this.signUp});
  final bool signUp;

  void _open(BuildContext context, bool employer) {
    final Widget page;
    if (signUp) {
      page = employer ? const EmployerRegisterScreen() : const RegisterScreen();
    } else {
      page = LoginScreen(employer: employer);
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return SitePage(
      child: ContentWidth(
        maxWidth: 900,
        padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
        child: Column(children: [
          Text(context.tr(signUp ? 'Create your account' : 'Welcome back'),
              textAlign: TextAlign.center, style: context.text.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(context.tr(signUp ? 'Choose the type of account you want to create.' : 'Choose your account type to log in.'),
              textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted)),
          const SizedBox(height: 28),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 640 ? 2 : 1;
            final w = (c.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(spacing: 16, runSpacing: 16, children: [
              SizedBox(
                width: w,
                child: FadeSlideIn(
                  child: _TypeCard(
                    icon: Icons.school_outlined,
                    title: context.tr('Employee'),
                    subtitle: context.tr('International students looking for part-time work.'),
                    action: context.tr(signUp ? 'Sign up as Employee' : 'Log in as Employee'),
                    onTap: () => _open(context, false),
                  ),
                ),
              ),
              SizedBox(
                width: w,
                child: FadeSlideIn(
                  delay: 80,
                  child: _TypeCard(
                    icon: Icons.business_center_outlined,
                    title: context.tr('Employer'),
                    subtitle: context.tr('Businesses hiring part-time staff.'),
                    action: context.tr(signUp ? 'Sign up as Employer' : 'Log in as Employer'),
                    onTap: () => _open(context, true),
                  ),
                ),
              ),
            ]);
          }),
          const SizedBox(height: 20),
          TextButton(
            onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => AuthChoiceScreen(signUp: !signUp))),
            child: Text(context.tr(signUp ? 'Already have an account? Log in' : 'New here? Create an account')),
          ),
          TextButton(onPressed: () => AppNav.home(context), child: Text(context.tr('Back to Home'))),
        ]),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({required this.icon, required this.title, required this.subtitle, required this.action, required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HoverCard(
      onTap: onTap,
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: context.appColors.softBlue, borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, size: 30, color: context.colors.primary),
        ),
        const SizedBox(height: 16),
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(subtitle, style: TextStyle(color: context.appColors.muted, height: 1.4)),
        const SizedBox(height: 18),
        Row(children: [
          Text(action, style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          Icon(Icons.arrow_forward, size: 18, color: context.colors.primary),
        ]),
      ]),
    );
  }
}
