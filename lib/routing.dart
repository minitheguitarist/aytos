import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'geo.dart';
import 'store.dart';

class RouteResult {
  final DbRow container;
  final List<LatLng> line;
  final double meters, seconds;
  final int candidates;
  RouteResult(
    this.container,
    this.line,
    this.meters,
    this.seconds, {
    this.candidates = 1,
  });
}

class CollectionRoute {
  final List<DbRow> stops;
  final List<LatLng> line;
  final double meters, seconds;
  const CollectionRoute(this.stops, this.line, this.meters, this.seconds);
}

/// Toplama aracının çıkış noktası (varsayım; belediye ile netleştirilecek).
const depot = LatLng(39.8197, 34.8045);

class Routing {
  // Tek istemci: bağlantılar yeniden kullanılır.
  final http.Client _client;
  Routing([http.Client? client]) : _client = client ?? http.Client();

  Future<({List<LatLng> line, double meters, double seconds})> _osrm(
    String service,
    List<LatLng> points,
  ) async {
    final coords = points.map((p) => '${p.longitude},${p.latitude}').join(';');
    final url = Uri.parse(
      'https://routing.openstreetmap.de/$service/route/v1/driving/$coords?overview=full&geometries=geojson',
    );
    final response = await _client
        .get(url)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception(
        'Rota servisine ulaşılamadı. İnternet bağlantısını kontrol edin.',
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['code'] != 'Ok' || (data['routes'] as List).isEmpty) {
      throw Exception('Bu konteynıra uygun bir yol bulunamadı.');
    }
    final r = data['routes'][0];
    return (
      line: [
        for (final p in r['geometry']['coordinates'] as List)
          LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
      ],
      meters: (r['distance'] as num).toDouble(),
      seconds: (r['duration'] as num).toDouble(),
    );
  }

  Future<RouteResult> route(LatLng start, DbRow container, bool walking) async {
    final r = await _osrm(walking ? 'routed-foot' : 'routed-car', [
      start,
      LatLng(
        (container['lat'] as num).toDouble(),
        (container['lon'] as num).toDouble(),
      ),
    ]);
    return RouteResult(container, r.line, r.meters, r.seconds);
  }

  Future<RouteResult> best(
    LatLng start,
    List<DbRow> containers,
    double liters,
    bool walking,
  ) async {
    final candidates = containers
        .where(
          (c) =>
              c['active'] == 1 &&
              (c['capacity'] as num) - (c['fill'] as num) >= liters,
        )
        .toList();
    if (candidates.isEmpty) {
      throw Exception(
        'Bu miktar için yeterli kapasitesi olan aktif konteynır bulunamadı.',
      );
    }
    // Bütün adaylar aynı anda sorgulanır; bekleme en yavaş tek sorgu kadardır.
    // Biri başarısız olursa eksik veriyle "en yakın" denmez, hata gösterilir.
    final results = await Future.wait(
      candidates.map((c) => route(start, c, walking)),
    );
    results.sort((a, b) => a.meters.compareTo(b.meters));
    final r = results.first;
    return RouteResult(
      r.container,
      r.line,
      r.meters,
      r.seconds,
      candidates: results.length,
    );
  }

  /// İP-4: boşaltılacak konteynırlar en yakın komşu sırasıyla dizilir,
  /// çıkış noktasına dönen tek araç rotası hesaplanır.
  Future<CollectionRoute> collection(List<DbRow> containers) async {
    if (containers.isEmpty) {
      throw Exception('Bu hafta boşaltılması gereken konteynır yok.');
    }
    LatLng pos(DbRow c) =>
        LatLng((c['lat'] as num).toDouble(), (c['lon'] as num).toDouble());
    final left = [...containers];
    final stops = <DbRow>[];
    var cur = depot;
    while (left.isNotEmpty) {
      left.sort((a, b) => meters(cur, pos(a)).compareTo(meters(cur, pos(b))));
      final next = left.removeAt(0);
      stops.add(next);
      cur = pos(next);
    }
    final r = await _osrm('routed-car', [depot, ...stops.map(pos), depot]);
    return CollectionRoute(stops, r.line, r.meters, r.seconds);
  }
}

String litersText(num n) =>
    n.toStringAsFixed(n == n.roundToDouble() ? 0 : 1).replaceAll('.', ',');
