import 'package:flutter/material.dart';

import '../core/app_strings.dart';
import '../core/korea_places.dart';
import 'common.dart';

/// A "City or district" field for job search. Tapping it opens a list of every
/// region, city, county and district in South Korea. [value] is what is sent
/// to the search (English, e.g. "Haeundae-gu, Busan"); empty means anywhere.
class PlacePickerField extends StatelessWidget {
  const PlacePickerField({super.key, required this.value, required this.onChanged, this.labelText});

  final String value;
  final ValueChanged<String> onChanged;
  final String? labelText;

  @override
  Widget build(BuildContext context) {
    final korean = AppStrings.of(context).isKorean;
    final choice = KoreaPlaces.parse(value);
    final shown = choice?.label(korean: korean) ?? value;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked = await showPlacePicker(context, current: value);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        isEmpty: shown.isEmpty,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.location_on_outlined),
          labelText: labelText,
          hintText: context.tr('City or district'),
          suffixIcon: shown.isEmpty
              ? const Icon(Icons.arrow_drop_down)
              : IconButton(tooltip: context.tr('Clear'), icon: const Icon(Icons.close), onPressed: () => onChanged('')),
        ),
        child: Text(shown, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Opens the picker. Returns the chosen value ('' for anywhere in Korea), or
/// null when it was closed without a choice.
Future<String?> showPlacePicker(BuildContext context, {String current = ''}) {
  final panel = _PlacePicker(current: current);
  if (Breakpoints.isMobile(context)) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => SizedBox(height: MediaQuery.sizeOf(context).height * 0.85, child: panel),
    );
  }
  return showDialog<String>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640), child: panel),
    ),
  );
}

class _PlacePicker extends StatefulWidget {
  const _PlacePicker({required this.current});
  final String current;

  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  final _search = TextEditingController();
  late KoreaRegion? _region = KoreaPlaces.parse(widget.current)?.region;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(String value) => Navigator.of(context).pop(value);

  @override
  Widget build(BuildContext context) {
    final korean = AppStrings.of(context).isKorean;
    final q = _search.text.trim().toLowerCase();
    final current = KoreaPlaces.parse(widget.current)?.value ?? '';

    String regionName(KoreaRegion r) => korean ? r.ko : r.en;
    String placeName(KoreaPlace p) => korean ? p.ko : p.en;

    Widget tile(String title, String value, {String? subtitle, Widget? trailing, VoidCallback? onTap}) => ListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          selected: value == current && onTap == null,
          trailing: trailing ?? (value == current ? const Icon(Icons.check) : null),
          onTap: onTap ?? () => _pick(value),
        );

    final List<Widget> rows;
    if (q.isNotEmpty) {
      bool hit(String en, String ko) => en.toLowerCase().contains(q) || ko.contains(q);
      rows = [
        for (final r in KoreaPlaces.regions) ...[
          if (r.allNames.any((n) => n.toLowerCase().contains(q)))
            tile(context.tr('All of {region}', {'region': regionName(r)}), KoreaPlaceChoice(r).value),
          for (final p in r.places)
            if (hit(p.en, p.ko)) tile(placeName(p), KoreaPlaceChoice(r, p).value, subtitle: regionName(r)),
        ],
      ];
    } else if (_region == null) {
      rows = [
        tile(context.tr('Anywhere in Korea'), ''),
        const Divider(height: 1),
        for (final r in KoreaPlaces.regions)
          r.places.isEmpty
              ? tile(regionName(r), KoreaPlaceChoice(r).value, subtitle: korean ? r.en : r.ko)
              : tile(regionName(r), KoreaPlaceChoice(r).value,
                  subtitle: korean ? r.en : r.ko,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (current == r.en || current.endsWith(', ${r.en}')) const Icon(Icons.check),
                    const Icon(Icons.chevron_right),
                  ]),
                  onTap: () => setState(() => _region = r)),
      ];
    } else {
      final r = _region!;
      rows = [
        tile(context.tr('All of {region}', {'region': regionName(r)}), KoreaPlaceChoice(r).value),
        const Divider(height: 1),
        for (final p in r.places) tile(placeName(p), KoreaPlaceChoice(r, p).value, subtitle: korean ? p.en : p.ko),
      ];
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Row(children: [
          if (_region != null && q.isEmpty)
            IconButton(tooltip: context.tr('Back'), icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _region = null))
          else
            const SizedBox(width: 12),
          Expanded(
            child: Text(
              _region != null && q.isEmpty ? regionName(_region!) : context.tr('Choose a city or district'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(tooltip: context.tr('Close'), icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).pop()),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: TextField(
          controller: _search,
          autofocus: !Breakpoints.isMobile(context),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: context.tr('Search, e.g. Haeundae or 해운대'),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(tooltip: context.tr('Clear'), icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
          ),
        ),
      ),
      Expanded(
        child: rows.isEmpty
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(context.tr('No places match your search.'))))
            : ListView(children: rows),
      ),
    ]);
  }
}
