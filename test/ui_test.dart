import 'dart:io';
import 'package:aytos/geo.dart';
import 'package:aytos/main.dart';
import 'package:aytos/store.dart';
import 'package:aytos/user_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

class UnusedDatabase implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class DemoStore extends Store {
  DemoStore() : super(UnusedDatabase());
  @override
  Future<List<DbRow>> containers() async => [];
  @override
  Future<List<DbRow>> deliveries({int? userId}) async => [];
  @override
  Future<List<DbRow>> ranking() async => [
    {'id': 2, 'name': 'Test Kullanıcı', 'points': 0},
  ];
  @override
  Future<List<DbRow>> ledger(int userId) async => [];
  @override
  Future<DbRow> settings() async => {
    'bonus': 5,
    'penalty': 200,
    'low_on': 1,
    'low_bonus': 1,
    'camp_months': '7,8,10,11',
    'camp_mult': 1.5,
  };
  @override
  Future<Map<String, ({double liters, int count})>> mahalleStats({
    int days = 90,
  }) async => {};
  @override
  Future<Set<String>> lowParticipation(
    Iterable<String> names, {
    DateTime? at,
  }) async => {};
  @override
  Future<PointBreakdown> previewPoints(
    double liters, {
    String? mahalle,
    Iterable<String> names = const [],
    DateTime? at,
  }) async => PointBreakdown((liters * 10).round(), 0, 0);
}

final geo = Geo.fromJson(File('assets/yozgat.json').readAsStringSync());

void main() {
  testWidgets(
    'login fits a small Android screen with registration and admin entry',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(AytosApp(store: DemoStore(), geo: geo));
      expect(find.text('Giriş yap'), findsOneWidget);
      expect(find.text('Demo admin girişi'), findsOneWidget);
      await tester.tap(find.text('Hesap oluştur'));
      await tester.pump();
      expect(find.text('Kayıt ol'), findsOneWidget);
      expect(find.text('Ad soyad'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('quantity, walking and car controls fit a narrow screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: UserHome(
          store: DemoStore(),
          geo: geo,
          user: const {'id': 2, 'name': 'Test Kullanıcı', 'role': 'user'},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Yürüyerek'), findsOneWidget);
    expect(find.text('Araçla'), findsOneWidget);
    expect(find.text('Uygun konteynırı bul'), findsOneWidget);
    expect(find.text('Ne kadar yağ getiriyorsun?'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'neighbourhood ranking and impact tabs render on a narrow screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: UserHome(
            store: DemoStore(),
            geo: geo,
            user: const {'id': 2, 'name': 'Test Kullanıcı', 'role': 'user'},
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Mahalleler'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Çapanoğlu'), findsWidgets);
      await tester.tap(find.text('Etkim'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Mevsimsel kampanyalar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
