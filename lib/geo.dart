import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';
import 'store.dart';

/// Yozgat merkez mahalle verisi.
///
/// Kaynak: Sudenur Ceyhan, Yozgat Bozok Üniversitesi Şehir ve Bölge Planlama
/// Bölümü, `NÜFUS YOĞUNLUK HARİTA.NCZ` (bkz. veri/ncz/README.md). Veri paketi
/// `prototype/tools/ncz_to_app.py` ile `assets/yozgat.json` olarak üretilir.

const oilKgPerLiter = 0.92;
const walkLimitMeters = 400.0; // ≈ 5 dk yürüyüş
const classWeight = {'cok': 3.0, 'orta': 2.0, 'az': 1.0};
const classText = {'cok': 'Çok yoğun', 'orta': 'Orta yoğun', 'az': 'Az yoğun'};
const _distance = Distance();

double meters(LatLng a, LatLng b) => _distance.as(LengthUnit.Meter, a, b);

class Mahalle {
  final String ad, sinif;
  final double alan; // km²
  final LatLng merkez;
  const Mahalle(this.ad, this.sinif, this.alan, this.merkez);
  double get demand => (classWeight[sinif] ?? 1) * alan;
}

class _Part {
  final String ad;
  final List<LatLng> ring;
  final double minLat, maxLat, minLon, maxLon;
  _Part(this.ad, this.ring)
    : minLat = ring.map((p) => p.latitude).reduce(math.min),
      maxLat = ring.map((p) => p.latitude).reduce(math.max),
      minLon = ring.map((p) => p.longitude).reduce(math.min),
      maxLon = ring.map((p) => p.longitude).reduce(math.max);

  bool contains(LatLng p) {
    if (p.latitude < minLat ||
        p.latitude > maxLat ||
        p.longitude < minLon ||
        p.longitude > maxLon) {
      return false;
    }
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final yi = ring[i].latitude, xi = ring[i].longitude;
      final yj = ring[j].latitude, xj = ring[j].longitude;
      if ((yi > p.latitude) != (yj > p.latitude) &&
          p.longitude < (xj - xi) * (p.latitude - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
    }
    return inside;
  }
}

class DensityArea {
  final String sinif;
  final List<LatLng> ring;
  const DensityArea(this.sinif, this.ring);
}

class Coverage {
  final double ratio;
  final List<({Mahalle m, double distance})> suggestions;
  const Coverage(this.ratio, this.suggestions);
}

class CapacityRow {
  final DbRow container;
  final double share, litersPerDay, daysToFull, ratio;
  final String status; // danger, warn, ok, off
  const CapacityRow(
    this.container,
    this.share,
    this.litersPerDay,
    this.daysToFull,
    this.ratio,
    this.status,
  );
  bool get needsEmptying => status == 'danger' || status == 'warn';
}

class Geo {
  final List<Mahalle> mahalleler; // ada göre birleşik, alfabetik
  final List<_Part> _parts;
  final List<DensityArea> density;
  final List<List<LatLng>> borders;
  final List<int> monthlyKg;
  final List<String> months;
  final String source;
  late final Map<String, Mahalle> byName = {
    for (final m in mahalleler) m.ad: m,
  };
  late final double totalDemand = mahalleler.fold(0.0, (a, m) => a + m.demand);

  Geo._(
    this.mahalleler,
    this._parts,
    this.density,
    this.borders,
    this.monthlyKg,
    this.months,
    this.source,
  );

  static Future<Geo> load() async =>
      Geo.fromJson(await rootBundle.loadString('assets/yozgat.json'));

  factory Geo.fromJson(String text) {
    final d = jsonDecode(text) as Map<String, dynamic>;
    List<LatLng> ring(List raw) => [
      for (final p in raw)
        LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ];
    final parts = <_Part>[];
    final merged = <String, Mahalle>{};
    final biggest = <String, double>{};
    for (final m in d['mahalleler'] as List) {
      final ad = m['ad'] as String, alan = (m['alan_km2'] as num).toDouble();
      parts.add(_Part(ad, ring(m['sinir'] as List)));
      final c = m['merkez'] as List;
      final merkez = LatLng((c[0] as num).toDouble(), (c[1] as num).toDouble());
      final prev = merged[ad];
      if (prev == null) {
        merged[ad] = Mahalle(ad, m['sinif'] as String, alan, merkez);
        biggest[ad] = alan;
      } else {
        final useNew = alan > biggest[ad]!;
        if (useNew) biggest[ad] = alan;
        merged[ad] = Mahalle(
          ad,
          prev.sinif,
          prev.alan + alan,
          useNew ? merkez : prev.merkez,
        );
      }
    }
    final list = merged.values.toList()..sort((a, b) => a.ad.compareTo(b.ad));
    return Geo._(
      list,
      parts,
      [
        for (final y in d['yogunluk'] as List)
          DensityArea(y['sinif'] as String, ring(y['sinir'] as List)),
      ],
      [for (final p in parts) p.ring],
      [for (final v in d['aylik_kg_2025'] as List) (v as num).toInt()],
      [for (final v in d['aylar'] as List) v as String],
      d['kaynak'] as String,
    );
  }

  Iterable<String> get names => mahalleler.map((m) => m.ad);

  /// Noktanın bulunduğu mahalle; çalışma alanı dışındaysa null.
  String? mahalleAt(LatLng p) {
    for (final part in _parts) {
      if (part.contains(p)) return part.ad;
    }
    return null;
  }

  bool inArea(LatLng p) => mahalleAt(p) != null;

  /// En yakın mahalle sınırı ve uzaklığı (alan dışı uyarısı için).
  ({String ad, double distance}) nearest(LatLng p) {
    var best = _parts.first.ad;
    var bd = double.infinity;
    for (final part in _parts) {
      for (final q in part.ring) {
        final d = meters(p, q);
        if (d < bd) {
          bd = d;
          best = part.ad;
        }
      }
    }
    return (ad: best, distance: bd);
  }

  static LatLng _pos(DbRow c) =>
      LatLng((c['lat'] as num).toDouble(), (c['lon'] as num).toDouble());

  /// İP-2: talebin yüzde kaçı 400 m içinde; kapsam dışı en yüksek talepli 5 mahalle.
  Coverage coverage(List<DbRow> containers) {
    final active = containers.where((c) => c['active'] == 1).toList();
    var covered = 0.0;
    final out = <({Mahalle m, double distance})>[];
    for (final m in mahalleler) {
      var d = double.infinity;
      for (final c in active) {
        d = math.min(d, meters(m.merkez, _pos(c)));
      }
      if (d <= walkLimitMeters) {
        covered += m.demand;
      } else {
        out.add((m: m, distance: d));
      }
    }
    out.sort((a, b) => b.m.demand.compareTo(a.m.demand));
    return Coverage(
      totalDemand == 0 ? 0 : covered / totalDemand,
      out.take(5).toList(),
    );
  }

  /// İP-3: 2025 aylık verisi ve yoğunluk payına göre dolma tahmini.
  List<CapacityRow> capacityPlan(List<DbRow> containers, int month0) {
    final active = containers.where((c) => c['active'] == 1).toList();
    final share = {for (final c in active) c['id']: 0.0};
    for (final m in mahalleler) {
      DbRow? best;
      var bd = double.infinity;
      for (final c in active) {
        final d = meters(m.merkez, _pos(c));
        if (d < bd) {
          bd = d;
          best = c;
        }
      }
      if (best != null) share[best['id']] = share[best['id']]! + m.demand;
    }
    final monthLiters = monthlyKg[month0] / oilKgPerLiter;
    final days = DateTime(2026, month0 + 2, 0).day;
    final rows = <CapacityRow>[];
    for (final c in containers) {
      final isActive = c['active'] == 1;
      final sh = isActive ? share[c['id']]! / totalDemand : 0.0;
      final rate = monthLiters * sh / days;
      final cap = (c['capacity'] as num).toDouble();
      final fill = (c['fill'] as num).toDouble();
      final dtf = rate > 0 ? (cap - fill) / rate : double.infinity;
      final ratio = cap == 0 ? 0.0 : fill / cap;
      final status = !isActive
          ? 'off'
          : (dtf < 3 || ratio >= .9)
          ? 'danger'
          : (dtf < 7 || ratio >= .7)
          ? 'warn'
          : 'ok';
      rows.add(CapacityRow(c, sh, rate, dtf, ratio, status));
    }
    rows.sort((a, b) => a.daysToFull.compareTo(b.daysToFull));
    return rows;
  }

  /// 2025 verisine göre bir mahalleden o ay beklenen litre.
  double expectedLiters(String mahalle, int month0) {
    final m = byName[mahalle];
    if (m == null || totalDemand == 0) return 0;
    return monthlyKg[month0] / oilKgPerLiter * m.demand / totalDemand;
  }

  double get monthlyAverage => monthlyKg.reduce((a, b) => a + b) / 12;
}
