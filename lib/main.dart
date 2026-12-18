import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_preferences.dart';
import 'core/app_strings.dart';
import 'core/app_theme.dart';
import 'core/auth_gate.dart';
import 'core/session.dart';
import 'firebase_options.dart';
import 'services/app_check/app_check_setup.dart';
import 'services/recent_jobs.dart';
import 'services/verified_employers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await startAppCheck();
  await AppPreferences.instance.load();
  await RecentJobs.instance.load();
  // A shared job link looks like https://…/?job=JOB_ID
  final sharedJob = Uri.base.queryParameters['job'];
  if (sharedJob != null && sharedJob.trim().isNotEmpty) Session.instance.deepLinkJobId = sharedJob.trim();
  Session.instance.start();
  VerifiedEmployers.instance.start();
  runApp(const WorkAbroadHub());
}

class WorkAbroadHub extends StatelessWidget {
  const WorkAbroadHub({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) {
        final prefs = AppPreferences.instance;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          onGenerateTitle: (context) => context.tr('WorkAbroad Hub'),
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: prefs.themeMode,
          locale: prefs.locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const AuthGate(),
        );
      },
    );
  }
}
