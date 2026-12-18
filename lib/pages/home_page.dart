import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/job_categories.dart';
import '../core/session.dart';
import '../models/job.dart';
import '../services/hub_firebase_service.dart';
import '../services/recent_jobs.dart';
import '../services/student_activity.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/job_widgets.dart';
import '../widgets/place_picker.dart';
import '../widgets/onboarding.dart';
import '../widgets/site_frame.dart';
import '../widgets/support_chat.dart';
import '../widgets/verify_email_banner.dart';
import 'auth_choice_screen.dart';

/// Public homepage. When a student is signed in, the same page shows their
/// profile menu, activity summary, tools and Save/Apply actions.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Stream<List<Job>> _jobs = HubFirebaseService.instance.publicJobs();

  @override
  void initState() {
    super.initState();
    final s = Session.instance;
    // A job opened from a shared link, or the job a visitor tried to apply to
    // before logging in.
    String? open;
    if (s.deepLinkJobId != null) {
      open = s.deepLinkJobId;
      s.deepLinkJobId = null;
    } else if (s.pendingJobId != null && s.isStudent) {
      open = s.pendingJobId;
      s.pendingJobId = null;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (open != null) {
        await openJobById(context, open);
      } else if (s.isSignedIn && s.isStudent) {
        await maybeShowTour(context, 'student');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final student = Session.instance.isSignedIn && Session.instance.isStudent;
        return Scaffold(
          floatingActionButton: const ContactUsFab(),
          body: StreamBuilder<List<Job>>(
            stream: _jobs,
            builder: (context, snap) {
              return SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(jobs: snap.data),
                  if (student) const _StudentSummary(),
                  const SizedBox(height: 44),
                  RevealOnScroll(child: _CategorySection(snapshot: snap)),
                  _RecentlyViewed(jobs: snap.data),
                  const SizedBox(height: 48),
                  RevealOnScroll(child: _LatestJobsSection(snapshot: snap)),
                  const SizedBox(height: 56),
                  RevealOnScroll(child: _ToolsSection(student: student)),
                  if (!student) ...[
                    const SizedBox(height: 56),
                    const RevealOnScroll(child: _HowItWorks()),
                    const SizedBox(height: 40),
                    const RevealOnScroll(child: _EmployerCallout()),
                  ],
                  const SiteFooter(),
                ]),
              );
            },
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- Hero

class _Hero extends StatefulWidget {
  const _Hero({required this.jobs});
  final List<Job>? jobs;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final _keyword = TextEditingController();
  String _location = '';
  String _category = '';
  String? _error;

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  void _search() {
    final k = _keyword.text.trim();
    final l = _location;
    if (k.isEmpty && l.isEmpty && _category.isEmpty) {
      setState(() => _error = context.tr('Enter a keyword, a location or choose a category to search.'));
      return;
    }
    setState(() => _error = null);
    AppNav.findJobs(context, query: k, location: l, category: _category);
  }

  @override
  Widget build(BuildContext context) {
    final s = Session.instance;
    final student = s.isSignedIn && s.isStudent;
    final mobile = Breakpoints.isMobile(context);
    final width = MediaQuery.sizeOf(context).width;

    final keyword = TextField(
      controller: _keyword,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _search(),
      decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.tr('Job title, company or keyword')),
    );
    final location = PlacePickerField(
      value: _location,
      onChanged: (v) => setState(() {
        _location = v;
        _error = null;
      }),
    );
    final category = DropdownButtonFormField<String>(
      initialValue: _category,
      isExpanded: true,
      decoration: const InputDecoration(prefixIcon: Icon(Icons.category_outlined)),
      items: [
        DropdownMenuItem(value: '', child: Text(context.tr('All categories'))),
        for (final c in JobCategory.all) DropdownMenuItem(value: c.id, child: Text(context.tr(c.id))),
      ],
      onChanged: (v) => setState(() {
        _category = v ?? '';
        _error = null;
      }),
    );
    final button = GradientButton(label: context.tr('Search'), icon: Icons.search, height: 52, onPressed: _search);

    final searchCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 40, offset: const Offset(0, 16))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (width >= 900)
          Row(children: [
            Expanded(flex: 4, child: keyword),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: location),
            const SizedBox(width: 10),
            Expanded(flex: 3, child: category),
            const SizedBox(width: 10),
            SizedBox(width: 140, child: button),
          ])
        else ...[
          keyword,
          const SizedBox(height: 10),
          location,
          const SizedBox(height: 10),
          category,
          const SizedBox(height: 10),
          button,
        ],
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(children: [
                    Icon(Icons.error_outline, size: 18, color: context.colors.error),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_error!, style: TextStyle(color: context.colors.error, fontWeight: FontWeight.w600))),
                  ]),
                ),
        ),
      ]),
    );

    Widget quick(String label, VoidCallback onTap) => ActionChip(
          label: Text(label),
          onPressed: onTap,
          backgroundColor: Colors.white,
          labelStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600),
          side: const BorderSide(color: Colors.white),
        );

    final headline = student
        ? context.tr('Welcome back, {name}', {'name': s.displayName})
        : context.tr('Find part-time work in Korea, made for international students');

    final jobs = widget.jobs;
    final employers = jobs?.map((j) => j.employerId).where((e) => e.isNotEmpty).toSet().length;

    // Photo background (Busan coastline) with a dark overlay so the white
    // text and the search card stay easy to read.
    return Stack(children: [
      Positioned.fill(
        child: Image.asset(
          'assets/images/home_bg.jpg',
          fit: BoxFit.cover,
          alignment: mobile ? const Alignment(0.35, 0) : Alignment.center,
          errorBuilder: (context, error, stack) => const ColoredBox(color: Color(0xFF0B1026)),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xD90B1026), Color(0x8C0B1026), Color(0xE60B1026)],
              stops: [0, 0.45, 1],
            ),
          ),
        ),
      ),
      SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SiteHeader(transparent: true),
          ContentWidth(
            maxWidth: 1100,
            padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, mobile ? 24 : 56, mobile ? 16 : 28, mobile ? 36 : 64),
            child: FadeSlideIn(
              child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Text(headline,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: mobile ? 28 : 46, height: 1.15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                  Text(context.tr('Jobs in'), style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: mobile ? 18 : 24, fontWeight: FontWeight.w700)),
                  RotatingWords(
                    words: [for (final c in JobCategory.all) context.tr(c.id)],
                    style: TextStyle(fontSize: mobile ? 18 : 24, fontWeight: FontWeight.w900),
                  ),
                ]),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(
                    student
                        ? context.tr('Search new openings, save the ones you like and track every application in one place.')
                        : context.tr('Browse verified part-time openings from local employers, apply in a few clicks and track every application.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: mobile ? 15 : 17, height: 1.5),
                  ),
                ),
                const SizedBox(height: 28),
                searchCard,
                const SizedBox(height: 16),
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                  Text(context.tr('Popular:'), style: const TextStyle(color: Colors.white, height: 2.4)),
                  quick(context.tr('Cafe'), () => AppNav.findJobs(context, category: 'Cafe')),
                  quick(context.tr('Restaurant'), () => AppNav.findJobs(context, category: 'Restaurant')),
                  quick(context.tr('Busan'), () => AppNav.findJobs(context, location: 'Busan')),
                  quick(context.tr('Seoul'), () => AppNav.findJobs(context, location: 'Seoul')),
                ]),
                const SizedBox(height: 28),
                // Live numbers from Firestore; nothing is shown until they load.
                if (jobs != null)
                  Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
                    _HeroStat(value: jobs.length, label: context.tr('open jobs'), icon: Icons.work_outline),
                    _HeroStat(value: employers ?? 0, label: context.tr('employers hiring'), icon: Icons.storefront_outlined),
                    _HeroStat(value: JobCategory.all.length, label: context.tr('categories'), icon: Icons.category_outlined),
                  ]),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label, required this.icon});
  final int value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        CountUpText(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

// ----------------------------------------------------- Student summary

class _StudentSummary extends StatelessWidget {
  const _StudentSummary();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: StudentActivity.instance,
      builder: (context, _) {
        final a = StudentActivity.instance;
        final apps = a.applicationsByJob.values.toList();
        final active = apps.where((x) => const ['Pending', 'Under Review', 'Shortlisted'].contains(x.status)).length;
        final interviews = apps.where((x) => x.interview != null && x.interview!.at.isAfter(DateTime.now())).length;
        final unread = apps.where((x) => x.hasUnreadFor(Session.instance.uid)).length;
        final items = [
          _SummaryItem(Icons.assignment_outlined, context.tr('Applications'), '${apps.length}', Palette.brand, () => AppNav.applications(context)),
          _SummaryItem(Icons.hourglass_top_outlined, context.tr('In progress'), '$active', Palette.royal, () => AppNav.applications(context)),
          _SummaryItem(Icons.event_available_outlined, context.tr('Upcoming interviews'), '$interviews', Palette.fresh, () => AppNav.applications(context)),
          _SummaryItem(Icons.chat_bubble_outline, context.tr('Unread messages'), '$unread', Palette.warm, () => AppNav.applications(context)),
          _SummaryItem(Icons.bookmark_border, context.tr('Saved Jobs'), '${a.savedIds.length}', Palette.sunny, () => AppNav.savedJobs(context)),
        ];
        return Padding(
          padding: const EdgeInsets.only(top: 28),
          child: ContentWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const VerifyEmailBanner(),
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 1000 ? 5 : (c.maxWidth >= 600 ? 3 : 2);
                final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  for (var i = 0; i < items.length; i++)
                    SizedBox(
                      width: w,
                      child: FadeSlideIn(delay: i * 70, child: _GradientStat(item: items[i])),
                    ),
                ]);
              }),
            ]),
          ),
        );
      },
    );
  }
}

class _SummaryItem {
  const _SummaryItem(this.icon, this.label, this.value, this.gradient, this.onTap);
  final IconData icon;
  final String label;
  final String value;
  final Gradient gradient;
  final VoidCallback onTap;
}

class _GradientStat extends StatefulWidget {
  const _GradientStat({required this.item});
  final _SummaryItem item;

  @override
  State<_GradientStat> createState() => _GradientStatState();
}

class _GradientStatState extends State<_GradientStat> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover ? 1.04 : 1,
        duration: const Duration(milliseconds: 160),
        child: Container(
          decoration: BoxDecoration(
            gradient: item.gradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _hover ? 0.2 : 0.1), blurRadius: _hover ? 18 : 8, offset: const Offset(0, 6))],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: item.onTap,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Icon(item.icon, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(child: Text(item.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  Text(item.value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- Categories

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.snapshot});
  final AsyncSnapshot<List<Job>> snapshot;

  @override
  Widget build(BuildContext context) {
    final jobs = snapshot.data;
    int? count(String id) => jobs?.where((j) => j.category.toLowerCase() == id.toLowerCase()).length;

    return ContentWidth(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: context.tr('Browse by category'), subtitle: context.tr('Choose a category to see open positions.')),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 1000 ? 6 : (c.maxWidth >= 640 ? 3 : 2);
          final w = (c.maxWidth - 14 * (cols - 1)) / cols;
          return Wrap(spacing: 14, runSpacing: 14, children: [
            for (var i = 0; i < JobCategory.all.length; i++)
              SizedBox(
                width: w,
                child: FadeSlideIn(
                  delay: i * 60,
                  child: _CategoryCard(category: JobCategory.all[i], count: count(JobCategory.all[i].id)),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

class _CategoryCard extends StatefulWidget {
  const _CategoryCard({required this.category, required this.count});
  final JobCategory category;
  final int? count;

  @override
  State<_CategoryCard> createState() => _CategoryCardState();
}

class _CategoryCardState extends State<_CategoryCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    final color = Palette.category(c.id);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: HoverCard(
        onTap: () => AppNav.findJobs(context, category: c.id),
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        child: Column(children: [
          AnimatedRotation(
            turns: _hover ? 0.03 : 0,
            duration: const Duration(milliseconds: 200),
            child: AnimatedScale(
              scale: _hover ? 1.12 : 1,
              duration: const Duration(milliseconds: 200),
              child: GradientIcon(icon: c.icon, gradient: Palette.categoryGradient(c.id), size: 54),
            ),
          ),
          const SizedBox(height: 12),
          Text(context.tr(c.id), style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          // Real counts only; nothing is shown while loading or on error.
          SizedBox(
            height: 18,
            child: widget.count == null
                ? null
                : Text(context.tr('{n} open jobs', {'n': widget.count}),
                    style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------ Recently viewed

class _RecentlyViewed extends StatelessWidget {
  const _RecentlyViewed({required this.jobs});
  final List<Job>? jobs;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: RecentJobs.instance,
      builder: (context, _) {
        final all = jobs;
        if (all == null || RecentJobs.instance.ids.isEmpty) return const SizedBox.shrink();
        final byId = {for (final j in all) j.id: j};
        final recent = [for (final id in RecentJobs.instance.ids) if (byId[id] != null) byId[id]!].take(3).toList();
        if (recent.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 48),
          child: ContentWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionHeader(
                title: context.tr('Recently viewed'),
                subtitle: context.tr('Jobs you opened on this device.'),
                trailing: TextButton.icon(
                  onPressed: RecentJobs.instance.clear,
                  icon: const Icon(Icons.history_toggle_off),
                  label: Text(context.tr('Clear')),
                ),
              ),
              const SizedBox(height: 18),
              JobGrid(jobs: recent),
            ]),
          ),
        );
      },
    );
  }
}

// --------------------------------------------------------- Latest jobs

class _LatestJobsSection extends StatelessWidget {
  const _LatestJobsSection({required this.snapshot});
  final AsyncSnapshot<List<Job>> snapshot;

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (snapshot.hasError) {
      body = ErrorState(error: snapshot.error!);
    } else if (!snapshot.hasData) {
      body = const JobGridSkeleton();
    } else if (snapshot.data!.isEmpty) {
      body = EmptyState(
        icon: Icons.work_off_outlined,
        title: context.tr('No open jobs right now'),
        message: context.tr('New part-time jobs appear here as soon as employers publish them.'),
      );
    } else {
      body = JobGrid(jobs: snapshot.data!.take(6).toList());
    }
    return ContentWidth(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          title: context.tr('Latest part-time jobs'),
          subtitle: context.tr('Recently published by employers on WorkAbroad Hub.'),
          trailing: OutlinedButton.icon(
            onPressed: () => AppNav.findJobs(context),
            icon: const Icon(Icons.arrow_forward),
            label: Text(context.tr('View All Jobs')),
          ),
        ),
        const SizedBox(height: 18),
        body,
      ]),
    );
  }
}

// --------------------------------------------------------------- Tools

class _ToolsSection extends StatelessWidget {
  const _ToolsSection({required this.student});
  final bool student;

  @override
  Widget build(BuildContext context) {
    final tools = [
      (Icons.verified_user_outlined, 'Visa Hours Checker', 'See your weekly work limit and whether a job fits it.', Palette.royal, () => student ? AppNav.visaChecker(context) : AppNav.signUp(context)),
      (Icons.timer_outlined, 'Work Tracker', 'Log your shifts, hours and estimated pay each week.', Palette.fresh, () => student ? AppNav.workTracker(context) : AppNav.signUp(context)),
      (Icons.map_outlined, 'Jobs on a map', 'See where open jobs are and find work near you.', Palette.warm, () => AppNav.findJobs(context)),
      (Icons.help_outline, 'FAQ and visa guide', 'Answers about working in Korea as a student.', Palette.sunny, () => AppNav.faq(context)),
    ];
    return ContentWidth(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(
          title: context.tr('Tools for international students'),
          subtitle: context.tr(student ? 'Everything you need to work legally and stay organised.' : 'Create a free account to use the visa checker and work tracker.'),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth >= 1000 ? 4 : (c.maxWidth >= 600 ? 2 : 1);
          final w = (c.maxWidth - 16 * (cols - 1)) / cols;
          return Wrap(spacing: 16, runSpacing: 16, children: [
            for (var i = 0; i < tools.length; i++)
              SizedBox(
                width: w,
                child: FadeSlideIn(
                  delay: i * 70,
                  child: HoverCard(
                    onTap: tools[i].$5,
                    padding: const EdgeInsets.all(20),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      GradientIcon(icon: tools[i].$1, gradient: tools[i].$4),
                      const SizedBox(height: 14),
                      Text(context.tr(tools[i].$2), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(context.tr(tools[i].$3), style: TextStyle(color: context.appColors.muted, height: 1.4)),
                    ]),
                  ),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}

// -------------------------------------------------------- How it works

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final steps = [
      (Icons.person_add_alt_1_outlined, 'Create your profile', 'Add your skills, Korean level and availability.', Palette.brand),
      (Icons.search, 'Find the right job', 'Search by category or location and see how well each job matches you.', Palette.royal),
      (Icons.send_outlined, 'Apply and track', 'Apply in one click and follow every status update.', Palette.warm),
    ];
    return Container(
      color: context.appColors.softBlue,
      padding: const EdgeInsets.symmetric(vertical: 44),
      child: ContentWidth(
        child: Column(children: [
          Text(context.tr('How it works'), style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 24),
          LayoutBuilder(builder: (context, c) {
            final cols = c.maxWidth >= 800 ? 3 : 1;
            final w = (c.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(spacing: 16, runSpacing: 16, children: [
              for (var i = 0; i < steps.length; i++)
                SizedBox(
                  width: w,
                  child: FadeSlideIn(
                    delay: i * 80,
                    child: HoverCard(
                      padding: const EdgeInsets.all(22),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        GradientIcon(icon: steps[i].$1, gradient: steps[i].$4, size: 46),
                        const SizedBox(height: 14),
                        Text('${i + 1}. ${context.tr(steps[i].$2)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 6),
                        Text(context.tr(steps[i].$3), style: TextStyle(color: context.appColors.muted, height: 1.4)),
                      ]),
                    ),
                  ),
                ),
            ]);
          }),
        ]),
      ),
    );
  }
}

class _EmployerCallout extends StatelessWidget {
  const _EmployerCallout();

  @override
  Widget build(BuildContext context) {
    return ContentWidth(
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF1E1B4B), Palette.violet, Palette.pink], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 20,
          runSpacing: 16,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.tr('Hiring part-time staff?'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(context.tr('Create an employer account, publish a job in minutes and review applicants in one dashboard.'),
                    style: const TextStyle(color: Colors.white70, height: 1.4)),
              ]),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF1E1B4B)),
              onPressed: () => AppNav.push(context, const AuthChoiceScreen(signUp: true)),
              child: Text(context.tr('Post a Job')),
            ),
          ],
        ),
      ),
    );
  }
}