import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_models.dart';
import '../theme/app_theme.dart';
import 'grindx_widgets.dart';

class CardioRouteMap extends StatefulWidget {
  const CardioRouteMap({
    super.key,
    required this.points,
    required this.height,
    this.follow = false,
    this.referencePoints = const [],
  });

  final List<CardioRoutePoint> points;
  final double height;
  final bool follow;
  final List<CardioRoutePoint> referencePoints;

  @override
  State<CardioRouteMap> createState() => _CardioRouteMapState();
}

class _CardioRouteMapState extends State<CardioRouteMap> {
  // Recreated whenever the map is remounted: a controller must not be
  // attached to a second FlutterMap after the first one is gone.
  MapController _map = MapController();
  bool _mapMounted = false;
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
        if (mounted && _mapMounted && _following && widget.points.isNotEmpty) {
          try {
            _map.move(_coordinate(widget.points.last), _map.camera.zoom);
          } catch (_) {}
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
    final guide = <List<LatLng>>[];
    for (final point in widget.referencePoints) {
      if (guide.isEmpty || point.startsSegment) guide.add([]);
      guide.last.add(_coordinate(point));
    }
    if (points.isEmpty && guide.isEmpty) {
      if (_mapMounted) {
        _mapMounted = false;
        final old = _map;
        _map = MapController();
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      return SizedBox(height: widget.height);
    }
    _mapMounted = true;
    final last = points.lastOrNull;
    final end = _coordinate(last ?? widget.referencePoints.last);
    final bounds =
        (last == null ? guide : route).expand((segment) => segment).toList();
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
                initialCameraFit:
                    (!widget.follow || last == null) && bounds.length > 1
                        ? CameraFit.coordinates(
                            coordinates: bounds,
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
                ColorFiltered(
                  colorFilter: grindMonochrome,
                  child: TileLayer(
                    urlTemplate: const String.fromEnvironment(
                      'CARDIO_TILE_URL',
                      defaultValue:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    ),
                    userAgentPackageName: 'www.arav.grindx',
                    panBuffer: 0,
                    maxNativeZoom: 19,
                  ),
                ),
                PolylineLayer(
                  polylines: [
                    for (final segment in guide)
                      if (segment.length > 1)
                        Polyline(
                          points: segment,
                          color: GrindColors.neutralMark,
                          strokeWidth: 5,
                          borderColor: Colors.white,
                          borderStrokeWidth: 2,
                        ),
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
                    if (last != null)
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
              ],
            ),
            Positioned(
              left: 6,
              bottom: 6,
              child: GestureDetector(
                onTap: () =>
                    launchUrl(Uri.https('www.openstreetmap.org', '/copyright')),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    '© OpenStreetMap',
                    style: TextStyle(
                        fontSize: 10,
                        color: Color(0xFF333333),
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              top: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1A1A1A),
                  elevation: 2,
                  shadowColor: Colors.black38,
                ),
                tooltip: widget.follow && last != null
                    ? 'Center on recorded position'
                    : 'Fit route',
                onPressed: () {
                  _following = widget.follow;
                  if ((widget.follow && last != null) || bounds.length == 1) {
                    _map.move(end, 16);
                  } else {
                    _map.fitCamera(CameraFit.coordinates(
                      coordinates: bounds,
                      padding: padding,
                      maxZoom: 17,
                    ));
                  }
                },
                icon: Icon(
                  widget.follow && last != null
                      ? Icons.my_location_rounded
                      : Icons.fit_screen_rounded,
                  color: const Color(0xFF1A1A1A),
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
