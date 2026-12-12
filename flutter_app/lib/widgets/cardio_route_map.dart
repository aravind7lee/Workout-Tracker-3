import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_models.dart';
import '../theme/app_theme.dart';

class CardioRouteMap extends StatefulWidget {
  const CardioRouteMap({
    super.key,
    required this.points,
    required this.height,
    this.follow = false,
  });

  final List<CardioRoutePoint> points;
  final double height;
  final bool follow;

  @override
  State<CardioRouteMap> createState() => _CardioRouteMapState();
}

class _CardioRouteMapState extends State<CardioRouteMap> {
  final MapController _map = MapController();
  late bool _following = widget.follow;

  LatLng _coordinate(CardioRoutePoint point) => LatLng(
        point.lat.clamp(-85.05, 85.05),
        point.lng,
      );

  @override
  void didUpdateWidget(CardioRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_following &&
        widget.points.isNotEmpty &&
        oldWidget.points.lastOrNull != widget.points.last) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _following && widget.points.isNotEmpty) {
          _map.move(_coordinate(widget.points.last), _map.camera.zoom);
        }
      });
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    final color = GrindColors.red;
    final route = <List<LatLng>>[];
    for (final point in points) {
      if (route.isEmpty || point.startsSegment) route.add([]);
      route.last.add(_coordinate(point));
    }
    final end = _coordinate(points.last);
    final padding = const EdgeInsets.all(30);
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(GrindRadii.md),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: end,
                initialZoom: 16,
                maxZoom: 19,
                initialCameraFit: !widget.follow && points.length > 1
                    ? CameraFit.coordinates(
                        coordinates:
                            route.expand((segment) => segment).toList(),
                        padding: padding,
                        maxZoom: 17,
                      )
                    : null,
                backgroundColor: GrindColors.surfaceOf(context),
                onPositionChanged: (_, gesture) {
                  if (gesture) _following = false;
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: const String.fromEnvironment(
                    'CARDIO_TILE_URL',
                    defaultValue:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  ),
                  userAgentPackageName: 'www.arav.grindx',
                  panBuffer: 0,
                  maxNativeZoom: 19,
                ),
                PolylineLayer(
                  polylines: [
                    for (final segment in route)
                      if (segment.length > 1)
                        Polyline(
                          points: segment,
                          color: color,
                          strokeWidth: 4,
                          borderColor: Colors.white,
                          borderStrokeWidth: 2,
                        ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: end,
                      width: 20,
                      height: 20,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  ],
                ),
                SimpleAttributionWidget(
                  source: const Text('© OpenStreetMap contributors'),
                  onTap: () => launchUrl(
                      Uri.https('www.openstreetmap.org', '/copyright')),
                ),
              ],
            ),
            Positioned(
              right: 8,
              top: 8,
              child: IconButton.filledTonal(
                tooltip:
                    widget.follow ? 'Center on recorded position' : 'Fit route',
                onPressed: () {
                  _following = widget.follow;
                  if (widget.follow || points.length == 1) {
                    _map.move(end, 16);
                  } else {
                    _map.fitCamera(CameraFit.coordinates(
                      coordinates: route.expand((segment) => segment).toList(),
                      padding: padding,
                      maxZoom: 17,
                    ));
                  }
                },
                icon:
                    Icon(widget.follow ? Icons.my_location : Icons.fit_screen),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
