import 'package:flutter/material.dart';

import '../pages/home_page.dart';
import '../portal/employer_portal.dart';
import 'app_strings.dart';
import 'session.dart';

/// Chooses the start screen from the signed-in user's role:
/// - signed out → public homepage
/// - student/employee → signed-in homepage (same page, personalised header)
/// - employer → employer portal
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final s = Session.instance;
        if (s.loading) return const _Loading();
        if (!s.isSignedIn) return const HomePage(key: ValueKey('home-public'));
        if (s.isEmployer) return EmployerPortal(key: ValueKey('employer-${s.uid}'));
        if (s.isStudent) return HomePage(key: ValueKey('home-${s.uid}'));
        return _Problem(
          message: s.profileUnavailable
              ? context.tr('Your account profile could not be loaded.')
              : context.tr('This account has no valid portal role.'),
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _Problem extends StatelessWidget {
  const _Problem({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: Session.instance.signOut, child: Text(context.tr('Sign out'))),
          ]),
        ),
      ),
    );
  }
}
