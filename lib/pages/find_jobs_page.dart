import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/job_categories.dart';
import '../core/job_filter.dart';
import '../models/job.dart';
import '../services/hub_firebase_service.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/job_widgets.dart';
import '../widgets/map_widgets.dart';
import '../widgets/place_picker.dart';
import '../widgets/site_frame.dart';

class FindJobsPage extends StatefulWidget {
  const FindJobsPage({super.key, this.initialQuery = '', this.initialLocation = '', this.initialCategory = ''});
  final String initialQuery;
  final String initialLocation;
  final String initialCategory;

  @override
  State<FindJobsPage> createState() => _FindJobsPageState();
}

class _FindJobsPageState extends State<FindJobsPage> {
  static const _pageSize = 12;
  late final Stream<List<Job>> _jobs = HubFirebaseService.instance.publicJobs();
  late final _query = TextEditingController(text: widget.initialQuery);
  late String _location = widget.initialLocation;
  late String _category = JobCategory.ids.contains(widget.initialCategory) ? widget.initialCategory : '';
  String _type = '';
  String _sort = 'newest';
  int _visible = _pageSize;
  bool _map = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  JobFilter get _filter => JobFilter(
        query: _query.text.trim(),
        location: _location,
        category: _category,
        employmentType: _type,
        sort: _sort,
      );

  void _changed() => setState(() => _visible = _pageSize);

  void _clear() {
    _query.clear();
    setState(() {
      _location = '';
      _category = '';
      _type = '';
      _sort = 'newest';
      _visible = _pageSize;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SitePage(
      child: ContentWidth(
        padding: EdgeInsets.fromLTRB(Breakpoints.isMobile(context) ? 16 : 28, 28, Breakpoints.isMobile(context) ? 16 : 28, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(
            title: context.tr('Find Jobs'),
            subtitle: context.tr('Search open part-time positions across Korea.'),
            trailing: SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, icon: const Icon(Icons.view_list_outlined), label: Text(context.tr('List'))),
                ButtonSegment(value: true, icon: const Icon(Icons.map_outlined), label: Text(context.tr('Map'))),
              ],
              selected: {_map},
              onSelectionChanged: (v) => setState(() => _map = v.first),
            ),
          ),
          const SizedBox(height: 18),
          _filters(context),
          const SizedBox(height: 20),
          StreamBuilder<List<Job>>(
            stream: _jobs,
            builder: (context, snap) {
              if (snap.hasError) return ErrorState(error: snap.error!);
              if (!snap.hasData) return const JobGridSkeleton();
              final results = _filter.apply(snap.data!);
              if (results.isEmpty) {
                return EmptyState(
                  icon: Icons.search_off,
                  title: context.tr('No jobs match your search'),
                  message: context.tr('Try a different keyword, location or category.'),
                  action: _filter.isEmpty ? null : OutlinedButton(onPressed: _clear, child: Text(context.tr('Clear filters'))),
                );
              }
              if (_map) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(context.tr('{n} jobs found', {'n': results.length}), style: TextStyle(color: context.appColors.muted, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(height: Breakpoints.isMobile(context) ? 460 : 600, child: JobsMap(jobs: results)),
                  ),
                ]);
              }
              final shown = results.take(_visible).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(context.tr('{n} jobs found', {'n': results.length}), style: TextStyle(color: context.appColors.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                JobGrid(jobs: shown),
                if (shown.length < results.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Center(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _visible += _pageSize),
                        child: Text(context.tr('Load more ({n} remaining)', {'n': results.length - shown.length})),
                      ),
                    ),
                  ),
              ]);
            },
          ),
        ]),
      ),
    );
  }

  Widget _filters(BuildContext context) {
    final query = TextField(
      controller: _query,
      onChanged: (_) => _changed(),
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: context.tr('Job title, company or keyword'),
        suffixIcon: _query.text.isEmpty ? null : IconButton(tooltip: context.tr('Clear'), icon: const Icon(Icons.close), onPressed: () { _query.clear(); _changed(); }),
      ),
    );
    final location = PlacePickerField(
      value: _location,
      onChanged: (v) {
        _location = v;
        _changed();
      },
    );
    final category = DropdownButtonFormField<String>(
      key: ValueKey('cat-$_category'),
      initialValue: _category,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.tr('Category')),
      items: [
        DropdownMenuItem(value: '', child: Text(context.tr('All categories'))),
        for (final c in JobCategory.all) DropdownMenuItem(value: c.id, child: Text(context.tr(c.id))),
      ],
      onChanged: (v) { _category = v ?? ''; _changed(); },
    );
    final type = DropdownButtonFormField<String>(
      key: ValueKey('type-$_type'),
      initialValue: _type,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.tr('Employment type')),
      items: [
        DropdownMenuItem(value: '', child: Text(context.tr('All types'))),
        for (final t in JobOptions.employmentTypes) DropdownMenuItem(value: t, child: Text(context.tr(t))),
      ],
      onChanged: (v) { _type = v ?? ''; _changed(); },
    );
    final sort = DropdownButtonFormField<String>(
      key: ValueKey('sort-$_sort'),
      initialValue: _sort,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.tr('Sort by')),
      items: [
        DropdownMenuItem(value: 'newest', child: Text(context.tr('Newest'))),
        DropdownMenuItem(value: 'wage', child: Text(context.tr('Highest pay'))),
        DropdownMenuItem(value: 'deadline', child: Text(context.tr('Deadline soonest'))),
      ],
      onChanged: (v) { _sort = v ?? 'newest'; _changed(); },
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 900;
          final fields = [query, location, category, type, sort];
          final clear = TextButton.icon(onPressed: _filter.isEmpty && _sort == 'newest' ? null : _clear, icon: const Icon(Icons.filter_alt_off_outlined), label: Text(context.tr('Clear filters')));
          if (wide) {
            return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(children: [
                Expanded(flex: 3, child: query),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: location),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: category),
                const SizedBox(width: 10),
                Expanded(child: type),
                const SizedBox(width: 10),
                Expanded(child: sort),
              ]),
              const SizedBox(height: 4),
              clear,
            ]);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final f in fields) Padding(padding: const EdgeInsets.only(bottom: 10), child: f),
            Align(alignment: Alignment.centerRight, child: clear),
          ]);
        }),
      ),
    );
  }
}
