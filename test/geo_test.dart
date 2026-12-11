import 'dart:io';
import 'package:aytos/geo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final geo = Geo.fromJson(File('assets/yozgat.json').readAsStringSync());

  DbRowLike c(
    int id,
    double lat,
    double lon, {
    double fill = 0,
    int active = 1,
  }) => {
    'id': id,
    'name': 'K$id',
    'lat': lat,
    'lon': lon,
    'capacity': 100.0,
    'fill': fill,
    'active': active,
  };

  test('data pack has 23 named neighbourhoods and the 2025 monthly table', () {
    expect(geo.mahalleler.length, 23); // Taşköprü iki parça, tek mahalle
    expect(geo.byName['Çapanoğlu']!.sinif, 'cok');
    expect(geo.monthlyKg.reduce((a, b) => a + b), 4913);
    expect(geo.source, contains('Sudenur Ceyhan'));
  });

  test('automatic neighbourhood lookup matches the demo containers', () {
    expect(geo.mahalleAt(const LatLng(39.8180, 34.8147)), 'Fatih');
    expect(geo.mahalleAt(const LatLng(39.8222, 34.8087)), 'Medrese');
    expect(geo.mahalleAt(const LatLng(39.8240, 34.8202)), 'Erdoğan Akdağ');
  });

  test('service area uses real boundaries instead of a rectangle', () {
    // Eski dikdörtgenin içinde ama mahalle sınırlarının dışında.
    const outside = LatLng(39.70, 34.60);
    expect(geo.inArea(outside), isFalse);
    expect(geo.nearest(outside).distance, greaterThan(1000));
  });

  test('coverage rises when a container is placed at the top suggestion', () {
    final demo = [
      c(1, 39.8180, 34.8147),
      c(2, 39.8222, 34.8087),
      c(3, 39.8240, 34.8202),
    ];
    final before = geo.coverage(demo);
    expect(before.ratio, lessThan(.15));
    final top = before.suggestions.first.m;
    final after = geo.coverage([
      ...demo,
      c(4, top.merkez.latitude, top.merkez.longitude),
    ]);
    expect(after.ratio, greaterThan(before.ratio + .1));
  });

  test(
    'capacity plan flags a nearly full container and is faster in January',
    () {
      final demo = [
        c(1, 39.8180, 34.8147, fill: 20),
        c(3, 39.8240, 34.8202, fill: 95),
      ];
      final dec = geo.capacityPlan(demo, 11);
      expect(dec.first.container['id'], 3);
      expect(dec.first.status, 'danger');
      final jan = geo.capacityPlan(demo, 0);
      expect(jan.last.litersPerDay, greaterThan(dec.last.litersPerDay));
    },
  );
}

typedef DbRowLike = Map<String, Object?>;
