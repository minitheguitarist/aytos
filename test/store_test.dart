import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aytos/store.dart';

// Kampanya dışı bir ay: temel puan kuralları ayrı test edilir.
final june = DateTime(2026, 6, 15, 12);
final december = DateTime(2026, 12, 10, 12);

void main() {
  sqfliteFfiInit();
  late Store store;
  late Directory directory;
  late DbRow user, admin;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('aytos-test-');
    store = await Store.open(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/test.db',
    );
    user = await store.register(
      'Test Kullanıcı',
      'user@example.com',
      'Password123',
    );
    admin = await store.login('admin@aytos.local', 'Aytos123!');
  });
  tearDown(() async {
    await store.db.close();
    await directory.delete(recursive: true);
  });
  Future<int> points() async => (await store.ranking()).single['points'] as int;
  test(
    'QR confirmation only grants base points once; oil review only grants one bonus',
    () async {
      final c = (await store.containers()).first;
      await Future.wait(
        List.generate(
          3,
          (_) => store.confirm(
            'delivery-1',
            user['id'] as int,
            c['id'] as int,
            2,
            at: june,
          ),
        ),
      );
      expect(await points(), 20);
      expect((await store.deliveries()).length, 1);
      expect((await store.containers()).first['fill'], 22);
      await Future.wait(
        List.generate(
          3,
          (_) => store.review(admin['id'] as int, 'delivery-1', true),
        ),
      );
      expect(await points(), 25);
      await store.review(admin['id'] as int, 'delivery-1', false);
      expect(await points(), 25);
      expect((await store.db.query('decisions')).single['command'], 'ACCEPT');
    },
  );
  test('non-oil reverses base points and applies minus 200 once', () async {
    await store.confirm('delivery-2', user['id'] as int, 1, 0.5, at: june);
    expect(await points(), 5);
    await store.review(admin['id'] as int, 'delivery-2', false);
    await store.review(admin['id'] as int, 'delivery-2', false);
    expect(await points(), -200);
    expect(
      (await store.ledger(user['id'] as int)).map((l) => l['points']).toList(),
      [-200, -5, 5],
    );
    expect((await store.db.query('decisions')).single['state'], 'simulated');
  });
  test(
    'capacity failure has no partial delivery or points; user cannot review',
    () async {
      await expectLater(
        store.confirm('too-large', user['id'] as int, 3, 6, at: june),
        throwsException,
      );
      expect(await store.deliveries(), isEmpty);
      expect(await points(), 0);
      await store.confirm('normal', user['id'] as int, 1, 1, at: june);
      await expectLater(
        store.review(user['id'] as int, 'normal', false),
        throwsException,
      );
      expect(await points(), 10);
    },
  );
  test('accounts, points and decisions survive database reopen', () async {
    await store.confirm('persistent', user['id'] as int, 1, 1, at: june);
    await store.review(admin['id'] as int, 'persistent', true);
    await store.db.close();
    store = await Store.open(
      factory: databaseFactoryFfi,
      databasePath: '${directory.path}/test.db',
    );
    expect(
      (await store.login('USER@example.com', 'Password123'))['id'],
      user['id'],
    );
    expect(await points(), 15);
    expect((await store.deliveries()).single['status'], 'accepted');
    expect(
      (await store.db.query('users')).first['password'],
      isNot('Aytos123!'),
    );
  });
  test('wrong password and duplicate normalized email are rejected', () async {
    await expectLater(
      store.login('user@example.com', 'wrongpassword'),
      throwsException,
    );
    await expectLater(
      store.register('Başka Kullanıcı', 'USER@example.com', 'Password123'),
      throwsException,
    );
    expect((await store.db.query('users')).length, 2);
  });

  // ---- Harita verisiyle gelen kurallar (İP-9, İP-10)

  const names = ['Fatih', 'Medrese', 'Tekke', 'Develik', 'Tuzkaya', 'Karatepe'];

  test(
    'campaign month multiplies delivery points and rejection reverses all of it',
    () async {
      final p = await store.confirm(
        'camp',
        user['id'] as int,
        1,
        2,
        at: december,
      );
      expect(p!.base, 20);
      expect(p.campaign, 10);
      expect(await points(), 30);
      await store.review(admin['id'] as int, 'camp', false);
      expect(await points(), -200);
    },
  );

  test('low participation neighbourhood gets a small +1 bonus', () async {
    // Fatih'te üç teslim var; diğer mahallelerde hiç yok.
    for (var i = 0; i < 3; i++) {
      await store.confirm(
        'f$i',
        user['id'] as int,
        1,
        0.5,
        mahalle: 'Fatih',
        names: names,
        at: june.subtract(Duration(days: i + 1)),
      );
    }
    final low = await store.lowParticipation(names, at: june);
    expect(low.contains('Fatih'), isFalse);
    expect(low.contains('Tekke'), isTrue);
    final busy = await store.previewPoints(
      1,
      mahalle: 'Fatih',
      names: names,
      at: june,
    );
    final quiet = await store.previewPoints(
      1,
      mahalle: 'Tekke',
      names: names,
      at: june,
    );
    expect(busy.lowBonus, 0);
    expect(quiet.lowBonus, 1);
    final p = await store.confirm(
      't',
      user['id'] as int,
      1,
      1,
      mahalle: 'Tekke',
      names: names,
      at: june,
    );
    expect(p!.total, 11);
  });

  test('settings save campaign months, multiplier and bonus toggle', () async {
    await store.saveSettings(
      5,
      200,
      lowOn: false,
      lowBonus: 2,
      campaignMonths: {0, 5},
      campaignMultiplier: 2,
    );
    final s = await store.settings();
    expect(Store.campaignMonths(s), {0, 5});
    final p = await store.previewPoints(
      1,
      mahalle: 'Tekke',
      names: names,
      at: june,
    );
    expect(p.campaign, 10);
    expect(p.lowBonus, 0);
    await expectLater(
      store.saveSettings(5, 200, campaignMultiplier: 5),
      throwsException,
    );
  });

  test('version 1 databases are upgraded without losing data', () async {
    final path = '${directory.path}/v1.db';
    final v1 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            "CREATE TABLE deliveries(id TEXT PRIMARY KEY, user_id INTEGER, container_id INTEGER, liters REAL, base_points INTEGER, created TEXT, status TEXT DEFAULT 'pending', reviewed TEXT, container_name TEXT, address TEXT)",
          );
          await db.execute(
            'CREATE TABLE settings(id INTEGER PRIMARY KEY CHECK(id = 1), bonus INTEGER NOT NULL, penalty INTEGER NOT NULL)',
          );
          await db.insert('settings', {'id': 1, 'bonus': 7, 'penalty': 100});
        },
      ),
    );
    await v1.close();
    final upgraded = await Store.open(
      factory: databaseFactoryFfi,
      databasePath: path,
    );
    final s = await upgraded.settings();
    expect(s['bonus'], 7);
    expect(Store.campaignMonths(s), {7, 8, 10, 11});
    expect(s['camp_mult'], 1.5);
    await upgraded.db.close();
  });
}
