import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'geo.dart';
import 'store.dart';
import 'ui.dart';

const yozgatCenter = LatLng(39.8181, 34.8147);

/// Harita katmanları bir kez oluşturulur; her yeniden çizimde yüzlerce
/// poligon nesnesi üretilmez.
class _Layers {
  static final _cache = Expando<_Layers>();
  final List<Polygon> density, borders;
  _Layers(Geo geo)
    : density = [
        for (final k in ['az', 'orta', 'cok'])
          for (final a in geo.density.where((a) => a.sinif == k))
            Polygon(
              points: a.ring,
              color: C.density(k).withValues(alpha: k == 'az' ? .32 : .4),
              borderColor: C.density(k),
              borderStrokeWidth: 1,
            ),
      ],
      borders = [
        for (final r in geo.borders)
          Polygon(
            points: r,
            color: Colors.transparent,
            borderColor: const Color(0x8C7F95C8),
            borderStrokeWidth: 1,
            pattern: StrokePattern.dashed(segments: const [4, 5]),
          ),
      ];
  static _Layers of(Geo geo) => _cache[geo] ??= _Layers(geo);
}

class CollectionMap extends StatelessWidget {
  final Geo geo;
  final List<DbRow> containers;
  final LatLng? position;
  final List<LatLng> route;
  final bool dashedRoute;
  final MapController? controller;
  final void Function(LatLng)? onTap;
  final void Function(DbRow)? onContainer;
  final bool showDensity, showCoverage;
  final List<({Mahalle m, double distance})> suggestions;
  final void Function(Mahalle)? onSuggestion;
  final List<DbRow> stops;
  final int? selectedId;
  final double initialZoom;
  const CollectionMap({
    super.key,
    required this.geo,
    required this.containers,
    this.position,
    this.route = const [],
    this.dashedRoute = false,
    this.controller,
    this.onTap,
    this.onContainer,
    this.showDensity = false,
    this.showCoverage = false,
    this.suggestions = const [],
    this.onSuggestion,
    this.stops = const [],
    this.selectedId,
    this.initialZoom = 14,
  });

  static LatLng _pos(DbRow c) =>
      LatLng((c['lat'] as num).toDouble(), (c['lon'] as num).toDouble());

  @override
  Widget build(BuildContext context) {
    final layers = _Layers.of(geo);
    return RepaintBoundary(
      child: FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter: yozgatCenter,
          initialZoom: initialZoom,
          backgroundColor: C.bg,
          onTap: (_, p) => onTap?.call(p),
          // Döndürme kapalı: harita kuzeye sabit, jestler daha az iş yapar.
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.aytos.aytos',
            maxZoom: 19,
            // Yakınlaştırmada eski döşemeler hemen silinmez, titreme azalır.
            keepBuffer: 3,
            panBuffer: 1,
          ),
          if (showDensity) PolygonLayer(polygons: layers.density),
          PolygonLayer(polygons: layers.borders),
          if (showCoverage)
            CircleLayer(
              circles: [
                for (final c in containers.where((c) => c['active'] == 1))
                  CircleMarker(
                    point: _pos(c),
                    radius: walkLimitMeters,
                    useRadiusInMeter: true,
                    color: C.a1.withValues(alpha: .08),
                    borderColor: C.a1,
                    borderStrokeWidth: 1,
                  ),
              ],
            ),
          if (route.isNotEmpty)
            PolylineLayer(
              polylines: [
                Polyline(points: route, strokeWidth: 9, color: Colors.white),
                Polyline(
                  points: route,
                  strokeWidth: 5,
                  color: dashedRoute ? C.ink : C.a1,
                  pattern: dashedRoute
                      ? StrokePattern.dashed(segments: const [8, 8])
                      : const StrokePattern.solid(),
                ),
              ],
            ),
          MarkerLayer(
            markers: [
              for (var i = 0; i < suggestions.length; i++)
                Marker(
                  point: suggestions[i].m.merkez,
                  width: 38,
                  height: 38,
                  child: GestureDetector(
                    onTap: () => onSuggestion?.call(suggestions[i].m),
                    child: _SuggestionPin(i + 1),
                  ),
                ),
              for (final c in containers)
                Marker(
                  point: _pos(c),
                  width: 44,
                  height: 48,
                  alignment: Alignment.topCenter,
                  child: GestureDetector(
                    onTap: () => onContainer?.call(c),
                    child: _ContainerPin(c, selected: c['id'] == selectedId),
                  ),
                ),
              for (var i = 0; i < stops.length; i++)
                Marker(
                  point: _pos(stops[i]),
                  width: 24,
                  height: 24,
                  alignment: const Alignment(2.2, -3.4),
                  child: _StopBadge(i + 1),
                ),
              if (stops.isNotEmpty)
                const Marker(
                  point: LatLng(39.8197, 34.8045),
                  width: 28,
                  height: 28,
                  child: _Depot(),
                ),
              if (position != null)
                Marker(
                  point: position!,
                  width: 26,
                  height: 26,
                  child: const _MePin(),
                ),
            ],
          ),
          RichAttributionWidget(
            alignment: AttributionAlignment.bottomLeft,
            attributions: [
              TextSourceAttribution(
                'OpenStreetMap katkıda bulunanlar',
                onTap: () => launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                ),
              ),
              const TextSourceAttribution(
                'Mahalle verisi: Sudenur Ceyhan, Yozgat Bozok Üniversitesi',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ContainerPin extends StatelessWidget {
  final DbRow c;
  final bool selected;
  const _ContainerPin(this.c, {this.selected = false});
  @override
  Widget build(BuildContext context) {
    final ratio = (c['fill'] as num) / (c['capacity'] as num);
    final g = c['active'] != 1
        ? const LinearGradient(colors: [Color(0xFFA4ABBD), Color(0xFFA4ABBD)])
        : ratio >= .9
        ? kDangerGrad
        : ratio >= .7
        ? kWarnGrad
        : kGrad;
    return Semantics(
      label: '${c['name']}, doluluk yüzde ${(ratio * 100).round()}',
      button: true,
      child: Transform.rotate(
        angle: -0.785398,
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: g,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomRight: Radius.circular(20),
              bottomLeft: Radius.circular(5),
            ),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              if (selected) const BoxShadow(color: C.a3, spreadRadius: 4),
              const BoxShadow(
                color: Color(0x4D3C468C),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Transform.rotate(
              angle: 0.785398,
              child: Text(
                '${(ratio * 100).round()}%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionPin extends StatelessWidget {
  final int n;
  const _SuggestionPin(this.n);
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xE6FFFFFF),
      shape: BoxShape.circle,
      border: Border.all(color: C.a1, width: 2.5),
      boxShadow: kShadow,
    ),
    alignment: Alignment.center,
    child: Text(
      '$n',
      style: const TextStyle(color: C.a1, fontWeight: FontWeight.w800),
    ),
  );
}

class _StopBadge extends StatelessWidget {
  final int n;
  const _StopBadge(this.n);
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: C.ink,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2),
    ),
    alignment: Alignment.center,
    child: Text(
      '$n',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _Depot extends StatelessWidget {
  const _Depot();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: kGrad,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: const Icon(Icons.home_rounded, size: 16, color: Colors.white),
  );
}

class _MePin extends StatelessWidget {
  const _MePin();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: kGrad,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3.5),
      boxShadow: const [
        BoxShadow(color: Color(0x554A76DC), blurRadius: 0, spreadRadius: 6),
      ],
    ),
  );
}
