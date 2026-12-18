import 'package:flutter/material.dart';

import '../core/app_preferences.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import 'fx.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.body, this.gradient);
  final IconData icon;
  final String title;
  final String body;
  final Gradient gradient;
}

const _studentSlides = [
  _Slide(Icons.waving_hand_outlined, 'Welcome to WorkAbroad Hub', 'Find part-time jobs made for international students in Korea.', Palette.brand),
  _Slide(Icons.person_outline, 'Complete your profile', 'Add your skills, Korean level, visa type and availability to get better matches.', Palette.royal),
  _Slide(Icons.auto_awesome_outlined, 'See how well jobs match', 'Recommended Jobs scores every job and the Visa Hours Checker warns you before you go over your limit.', Palette.fresh),
  _Slide(Icons.forum_outlined, 'Apply, chat and track', 'Apply in one click, message employers, see interview times and log your hours in the Work Tracker.', Palette.warm),
];

const _employerSlides = [
  _Slide(Icons.waving_hand_outlined, 'Welcome to your Employer Portal', 'Hire international students in a few steps.', Palette.brand),
  _Slide(Icons.add_box_outlined, 'Post a job in five steps', 'It goes live immediately. Add screening questions and pin the location on the map.', Palette.royal),
  _Slide(Icons.people_outline, 'Review applicants', 'Rate and tag applicants, schedule interviews, chat and send ready-made messages.', Palette.fresh),
  _Slide(Icons.insights_outlined, 'Track your results', 'Your dashboard shows applications per week, expiring jobs and recent activity.', Palette.warm),
];

/// Shows the tour once per device for [role] ('student' or 'employer').
Future<void> maybeShowTour(BuildContext context, String role) async {
  final seen = await AppPreferences.instance.tourSeen(role);
  if (seen || !context.mounted) return;
  await showTour(context, role);
}

Future<void> showTour(BuildContext context, String role) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _TourDialog(slides: role == 'employer' ? _employerSlides : _studentSlides),
  );
  await AppPreferences.instance.setTourSeen(role, true);
}

class _TourDialog extends StatefulWidget {
  const _TourDialog({required this.slides});
  final List<_Slide> slides;

  @override
  State<_TourDialog> createState() => _TourDialogState();
}

class _TourDialogState extends State<_TourDialog> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_index >= widget.slides.length - 1) {
      Navigator.pop(context);
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _index == widget.slides.length - 1;
    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 520),
        child: Column(children: [
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: widget.slides.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final s = widget.slides[i];
                return Column(children: [
                  Expanded(
                    flex: 5,
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(gradient: s.gradient),
                      child: Center(
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(i),
                          tween: Tween(begin: 0.6, end: 1),
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.elasticOut,
                          builder: (context, v, child) => Transform.scale(scale: v, child: child),
                          child: Container(
                            padding: const EdgeInsets.all(26),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), shape: BoxShape.circle),
                            child: Icon(s.icon, size: 64, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
                      child: Column(children: [
                        Text(context.tr(s.title), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 10),
                        Text(context.tr(s.body), textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted, height: 1.45)),
                      ]),
                    ),
                  ),
                ]);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(children: [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Skip'))),
              const Spacer(),
              for (var i = 0; i < widget.slides.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _index ? Palette.indigo : context.appColors.border,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              const Spacer(),
              SizedBox(
                width: 130,
                child: GradientButton(label: context.tr(last ? 'Get started' : 'Next'), height: 42, onPressed: _next),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
