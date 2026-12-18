import 'package:flutter/material.dart';

import '../widgets/common.dart';
import '../widgets/settings_body.dart';
import '../widgets/site_frame.dart';

/// Student settings page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return SitePage(
      child: ContentWidth(
        maxWidth: 820,
        padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 28, mobile ? 16 : 28, 0),
        child: const SettingsBody(employer: false),
      ),
    );
  }
}
