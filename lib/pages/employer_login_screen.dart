import 'package:flutter/material.dart';

import 'login_screen.dart';

/// Kept for compatibility with existing imports; uses the shared login form.
class EmployerLoginScreen extends StatelessWidget {
  const EmployerLoginScreen({super.key});

  @override
  Widget build(BuildContext context) => const LoginScreen(employer: true);
}
