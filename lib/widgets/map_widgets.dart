import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
// latlong2 also has a class named Path; hide it so dart:ui's Path is used.
import 'package:latlong2/latlong.dart' hide Path;

import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../core/job_categories.dart';
import '../models/job.dart';
import 'common.dart';
import 'job_widgets.dart';

/// OpenStreetMap tiles: free, no API key or billing account needed.
/// Usage policy: https://operations.osmfoundation.org/policies/tiles/
const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'com.workabroadhub.app';

/// Centre of South Korea, used when nothing else is known.
final LatLng kKoreaCenter = LatLng(36.4, 127.9);

/// Quick-jump locations for the map picker.
final Map<String, LatLng> kCityCenters = {
  'Seoul': LatLng(37.5665, 126.9780),
  'Busan': LatLng(35.1796, 129.0756),
  'Daegu': LatLng(35.8714, 128.6014),
  'Daejeon': LatLng(36.3504, 127.3845),
  'Gyeongnam': LatLng(35.2281, 128.6811),
};

List<Widget> _baseLayers() => [
      TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
    ];

Widget _attribution() => RichAttributionWidget(
      attributions: [
        TextSourceAttribution('OpenStreetMap contributors', onTap: () {}),
      ],
    );

class _Pin extends StatelessWidget {
  const _Pin({required this.color, required this.icon, this.label});
  final Color color;
  final IconData icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final pin = Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 3))],
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
      CustomPaint(size: const Size(12, 8), painter: _PinTip(color)),
    ]);
    return label == null ? pin : Tooltip(message: label!, child: pin);
  }
}

class _PinTip extends CustomPainter {
  _PinTip(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinTip oldDelegate) => oldDelegate.color != color;
}

/// Small map with a single pin, shown on job details.
class JobLocationMap extends StatelessWidget {
  const JobLocationMap({super.key, required this.lat, required this.lng, required this.category});
  final double lat;
  final double lng;
  final String category;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(lat, lng);
    return FlutterMap(
      options: MapOptions(
        initialCenter: point,
        initialZoom: 15,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.scrollWheelZoom),
      ),
      children: [
        ..._baseLayers(),
        MarkerLayer(markers: [
          Marker(
            point: point,
            width: 40,
            height: 46,
            alignment: Alignment.topCenter,
            child: _Pin(color: Palette.category(category), icon: JobCategory.iconFor(category)),
          ),
        ]),
        _attribution(),
      ],
    );
  }
}

/// Map of many jobs. Tapping a pin opens the job.
class JobsMap extends StatelessWidget {
  const JobsMap({super.key, required this.jobs});
  final List<Job> jobs;

  @override
  Widget build(BuildContext context) {
    final located = jobs.where((j) => j.hasLocation).toList();
    final points = [for (final j in located) LatLng(j.lat!, j.lng!)];
    final MapOptions options;
    if (points.length >= 2) {
      options = MapOptions(
        initialCameraFit: CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.all(48), maxZoom: 14),
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      );
    } else {
      options = MapOptions(
        initialCenter: points.isEmpty ? kKoreaCenter : points.first,
        initialZoom: points.isEmpty ? 6.8 : 13,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      );
    }
    return Stack(children: [
      FlutterMap(
        options: options,
        children: [
          ..._baseLayers(),
          MarkerLayer(markers: [
            for (final j in located)
              Marker(
                point: LatLng(j.lat!, j.lng!),
                width: 40,
                height: 46,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => showJobDetails(context, j),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: _Pin(color: Palette.category(j.category), icon: JobCategory.iconFor(j.category), label: '${j.title} • ${j.companyName}'),
                  ),
                ),
              ),
          ]),
          _attribution(),
        ],
      ),
      Positioned(
        left: 12,
        top: 12,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: context.colors.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8)],
          ),
          child: Text(
            context.tr('{shown} of {total} jobs have a map location', {'shown': located.length, 'total': jobs.length}),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ]);
  }
}

/// Lets an employer drop a pin for the work location. Returns the chosen
/// point, `null` when cancelled, or [kRemovePin] when the pin is removed.
final LatLng kRemovePin = LatLng(0, 0);

Future<LatLng?> pickLocation(BuildContext context, {LatLng? initial}) {
  return showDialog<LatLng>(context: context, builder: (_) => _LocationPicker(initial: initial));
}

class _LocationPicker extends StatefulWidget {
  const _LocationPicker({this.initial});
  final LatLng? initial;

  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  final _controller = MapController();
  LatLng? _point;

  @override
  void initState() {
    super.initState();
    _point = widget.initial;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Breakpoints.isMobile(context);
    return Dialog(
      insetPadding: EdgeInsets.all(mobile ? 12 : 32),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 680),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 8, 8),
            child: Row(children: [
              const Icon(Icons.add_location_alt_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(context.tr('Tap the map to place the work location'),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close), tooltip: context.tr('Close')),
            ]),
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
              for (final e in kCityCenters.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: const Icon(Icons.location_city, size: 16),
                    label: Text(context.tr(e.key)),
                    onPressed: () => _controller.move(e.value, 12),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: widget.initial ?? kCityCenters['Busan']!,
                initialZoom: widget.initial == null ? 11 : 15,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onTap: (tapPosition, point) => setState(() => _point = point),
              ),
              children: [
                ..._baseLayers(),
                if (_point != null)
                  MarkerLayer(markers: [
                    Marker(
                      point: _point!,
                      width: 40,
                      height: 46,
                      alignment: Alignment.topCenter,
                      child: const _Pin(color: Palette.rose, icon: Icons.work),
                    ),
                  ]),
                _attribution(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(alignment: WrapAlignment.end, spacing: 8, runSpacing: 8, children: [
              if (widget.initial != null)
                TextButton.icon(
                  onPressed: () => Navigator.pop(context, kRemovePin),
                  icon: const Icon(Icons.location_off_outlined),
                  label: Text(context.tr('Remove pin')),
                ),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('Cancel'))),
              FilledButton.icon(
                onPressed: _point == null ? null : () => Navigator.pop(context, _point),
                icon: const Icon(Icons.check),
                label: Text(context.tr('Use this location')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
