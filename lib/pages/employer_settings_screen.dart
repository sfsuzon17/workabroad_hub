import 'package:flutter/material.dart';

import '../widgets/settings_body.dart';

/// Employer settings, shown inside the employer portal.
class EmployerSettingsScreen extends StatelessWidget {
  const EmployerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => const SettingsBody(employer: true);
}
