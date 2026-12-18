import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../widgets/common.dart';
import '../services/support_service.dart';
import '../widgets/fx.dart';
import '../widgets/site_frame.dart';
import '../widgets/support_chat.dart';

class AboutUsPage extends StatelessWidget {
  const AboutUsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final features = [
      (Icons.search, 'Live job search', 'Every listing comes straight from employers and disappears when it is paused, closed or past its deadline.'),
      (Icons.auto_awesome_outlined, 'Explainable matching', 'Recommendations are scored from your profile — category, location, skills, languages and schedule — and we show why.'),
      (Icons.assignment_turned_in_outlined, 'Application tracking', 'Follow each application from Pending to Accepted and get notified when the employer updates it.'),
      (Icons.dashboard_customize_outlined, 'Employer dashboard', 'Employers publish jobs instantly, manage listings and review applicants in one place.'),
      (Icons.translate, 'English and Korean', 'Switch the whole interface between English and Korean at any time.'),
      (Icons.lock_outline, 'Privacy by design', 'Employers only see the details you share when you apply. Your account data stays private.'),
    ];

    return SitePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: EdgeInsets.symmetric(vertical: mobile ? 40 : 72),
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF0B1F44), Color(0xFF155EEF)])),
          child: ContentWidth(
            maxWidth: 900,
            child: FadeSlideIn(
              child: Column(children: [
                Text(context.tr('About WorkAbroad Hub'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: mobile ? 28 : 40, fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                Text(
                  context.tr('WorkAbroad Hub connects international students in South Korea with employers offering part-time work, with clear information, honest matching and simple applications.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 17, height: 1.5),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 44),
        ContentWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionHeader(title: context.tr('Our mission'), subtitle: context.tr('Make finding legal, fair part-time work in Korea simple for students from abroad.')),
            const SizedBox(height: 14),
            Text(
              context.tr('Many international students struggle to find part-time work because listings are scattered, written only in Korean, or unclear about language and visa requirements. WorkAbroad Hub brings openings into one bilingual place and shows the requirements up front.'),
              style: const TextStyle(height: 1.6, fontSize: 15.5),
            ),
            const SizedBox(height: 40),
            SectionHeader(title: context.tr('What the platform offers')),
            const SizedBox(height: 18),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 1000 ? 3 : (c.maxWidth >= 640 ? 2 : 1);
              final w = (c.maxWidth - 16 * (cols - 1)) / cols;
              return Wrap(spacing: 16, runSpacing: 16, children: [
                for (var i = 0; i < features.length; i++)
                  SizedBox(
                    width: w,
                    child: FadeSlideIn(
                      delay: i * 50,
                      child: HoverCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(features[i].$1, color: context.colors.primary, size: 28),
                          const SizedBox(height: 12),
                          Text(context.tr(features[i].$2), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          const SizedBox(height: 6),
                          Text(context.tr(features[i].$3), style: TextStyle(color: context.appColors.muted, height: 1.45)),
                        ]),
                      ),
                    ),
                  ),
              ]);
            }),
            const SizedBox(height: 40),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.appColors.warning.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.appColors.warning.withValues(alpha: 0.4)),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.gavel_outlined, color: context.appColors.warning),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(context.tr('Work permission reminder'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(context.tr('Students on D-2 or D-4 visas usually need permission from immigration and their university before working, and weekly hours are limited. WorkAbroad Hub does not check visa eligibility — always confirm with your international office or immigration before starting a job.'),
                        style: const TextStyle(height: 1.5)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 32),
            const _ContactSection(),
            const SizedBox(height: 32),
            Wrap(spacing: 12, runSpacing: 12, children: [
              FilledButton.icon(onPressed: () => AppNav.findJobs(context), icon: const Icon(Icons.search), label: Text(context.tr('Find Jobs'))),
              OutlinedButton(onPressed: () => AppNav.home(context), child: Text(context.tr('Back to Home'))),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// Contact details set by the site owner in the Admin panel
/// (`config/site`), plus a button that opens the live chat.
class _ContactSection extends StatelessWidget {
  const _ContactSection();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: SupportService.instance.siteInfo(),
      builder: (context, snap) {
        final d = snap.data ?? const <String, dynamic>{};
        String v(String k) => (d[k] ?? '').toString().trim();
        final items = <(IconData, String, String, String?)>[
          if (v('contactName').isNotEmpty) (Icons.badge_outlined, 'Name', v('contactName'), null),
          if (v('contactPhone').isNotEmpty) (Icons.phone_outlined, 'Phone', v('contactPhone'), 'tel:${v('contactPhone').replaceAll(RegExp(r'[^0-9+]'), '')}'),
          if (v('contactEmail').isNotEmpty) (Icons.email_outlined, 'Email', v('contactEmail'), 'mailto:${v('contactEmail')}'),
          if (v('contactAddress').isNotEmpty)
            (Icons.location_on_outlined, 'Address', v('contactAddress'), 'https://map.naver.com/p/search/${Uri.encodeComponent(v('contactAddress'))}'),
          if (v('contactHours').isNotEmpty) (Icons.schedule, 'Office hours', v('contactHours'), null),
        ];
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(gradient: Palette.royal, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('Contact us'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(context.tr('Questions, feedback or problems with a job? Get in touch.'), style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            LayoutBuilder(builder: (context, c) {
              final cols = c.maxWidth >= 760 ? 2 : 1;
              final w = (c.maxWidth - 14 * (cols - 1)) / cols;
              return Wrap(spacing: 14, runSpacing: 14, children: [
                for (final it in items)
                  SizedBox(
                    width: w,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: it.$4 == null ? null : () => openLink(context, it.$4!),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          Icon(it.$1, color: Colors.white),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(context.tr(it.$2), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              SelectableText(it.$3, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                          if (it.$4 != null) const Icon(Icons.open_in_new, color: Colors.white70, size: 18),
                        ]),
                      ),
                    ),
                  ),
              ]);
            }),
            const SizedBox(height: 16),
            GradientButton(
              label: context.tr('Chat with us'),
              icon: Icons.support_agent,
              gradient: Palette.warm,
              onPressed: () => showSupportChat(context),
            ),
          ]),
        );
      },
    );
  }
}
