import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/work_rules.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/site_frame.dart';

class _Faq {
  const _Faq(this.question, this.answer, [this.params = const {}]);
  final String question;
  final String answer;
  final Map<String, Object?> params;
}

/// Frequently asked questions and a short visa/work guide (English/Korean).
class FaqPage extends StatefulWidget {
  const FaqPage({super.key});

  @override
  State<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    final min2026 = formatNumber(minimumWageOn(DateTime(2026)));
    final min2027 = formatNumber(minimumWageOn(DateTime(2027)));
    final groups = <(String, IconData, Gradient, List<_Faq>)>[
      ('Using WorkAbroad Hub', Icons.lightbulb_outline, Palette.brand, const [
        _Faq('Is WorkAbroad Hub free?', 'Yes. Creating an account, searching, applying and posting jobs are all free.'),
        _Faq('Do I need an account to look at jobs?', 'No. Anyone can browse and search jobs. You need an Employee account to save jobs and apply.'),
        _Faq('Can I sign up with Google?', 'Yes. Choose Employee or Employer first, then press "Continue with Google". Use the same account type every time.'),
        _Faq('How are recommended jobs scored?', 'We compare the job with your profile: category 30%, location 20%, skills 25%, languages 15% and schedule 10%. Requirements the job does not list are left out.'),
        _Faq('Can I cancel an application?', 'Yes. In Applications, press Withdraw while the status is Pending, Under Review or Shortlisted. You cannot apply to the same job again.'),
        _Faq('How do I talk to an employer?', 'After you apply, press Messages on the application. The employer can also send you interview details there.'),
      ]),
      ('Visa and working hours', Icons.verified_user_outlined, Palette.royal, const [
        _Faq('Can I work on a D-2 or D-4 visa?', 'Only with permission. You must get part-time work permission from immigration (through your school and HiKorea) before you start.'),
        _Faq('How many hours can I work?', 'It depends on your programme and Korean level, from 10 to 35 hours a week. Open the Visa Hours Checker to see your own limit.'),
        _Faq('Do weekends count toward my limit?', 'For D-2 degree students who meet the Korean requirement, weekends, holidays and vacations have no separate limit. For D-4 trainees every day counts.'),
        _Faq('Where can I check the official rules?', 'HiKorea (www.hikorea.go.kr), your university\'s international office, or the Immigration Contact Center on 1345.'),
      ]),
      ('Pay and your rights', Icons.payments_outlined, Palette.fresh, [
        _Faq('What is the minimum wage?', 'The legal minimum hourly wage is ₩{min2026} in 2026 and ₩{min2027} from 1 January 2027. It applies to international students too.',
            {'min2026': min2026, 'min2027': min2027}),
        _Faq('What if a job pays less than the minimum wage?', 'Do not accept it. Use "Report this job" on the job page so we can review it. Jobs below the minimum wage cannot be posted.'),
        _Faq('Do I need a written contract?', 'Yes. Employers must give you a written employment contract that shows your pay, hours and duties. Keep a copy.'),
        _Faq('How can I keep track of my pay?', 'Use the Work Tracker to log each shift. It adds up your hours and estimated pay each week and month.'),
      ]),
      ('For employers', Icons.storefront_outlined, Palette.warm, const [
        _Faq('Does a job need approval before it goes live?', 'No. A valid job is published immediately. You can pause, close, repost or edit it any time.'),
        _Faq('Can I ask applicants questions?', 'Yes. Add up to three screening questions when you post a job. Answers appear with each application.'),
        _Faq('How do I get a verified badge?', 'The WorkAbroad Hub team verifies employers after checking the business details. Complete your company profile first.'),
      ]),
    ];

    final q = _search.text.trim().toLowerCase();
    final visible = [
      for (final g in groups)
        (
          g,
          g.$4
              .where((f) => q.isEmpty || '${context.tr(f.question)} ${context.tr(f.answer, f.params)}'.toLowerCase().contains(q))
              .toList(),
        ),
    ].where((e) => e.$2.isNotEmpty).toList();
    return SitePage(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          decoration: const BoxDecoration(gradient: Palette.brand),
          padding: EdgeInsets.symmetric(vertical: mobile ? 36 : 56),
          child: ContentWidth(
            maxWidth: 760,
            child: Column(children: [
              Text(context.tr('Frequently asked questions'),
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: mobile ? 26 : 36, fontWeight: FontWeight.w900)),
              const SizedBox(height: 18),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Search questions')),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 28),
        ContentWidth(
          maxWidth: 900,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final e in visible)
              RevealOnScroll(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(
                        decoration: BoxDecoration(gradient: e.$1.$3),
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          Icon(e.$1.$2, color: Colors.white),
                          const SizedBox(width: 10),
                          Text(context.tr(e.$1.$1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                        ]),
                      ),
                      for (final f in e.$2)
                        ExpansionTile(
                          title: Text(context.tr(f.question), style: const TextStyle(fontWeight: FontWeight.w700)),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          expandedCrossAxisAlignment: CrossAxisAlignment.start,
                          children: [Text(context.tr(f.answer, f.params), style: const TextStyle(height: 1.5))],
                        ),
                    ]),
                  ),
                ),
              ),
            if (visible.isEmpty) EmptyState(icon: Icons.search_off, title: context.tr('No questions match your search')),
            Wrap(spacing: 10, runSpacing: 10, children: [
              OutlinedButton.icon(onPressed: () => AppNav.findJobs(context), icon: const Icon(Icons.search), label: Text(context.tr('Find Jobs'))),
              OutlinedButton.icon(
                onPressed: () => openLink(context, 'https://www.hikorea.go.kr'),
                icon: const Icon(Icons.open_in_new),
                label: Text(context.tr('Open HiKorea')),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
