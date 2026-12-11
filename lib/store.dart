import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

typedef DbRow = Map<String, Object?>;

/// Bir teslimin puan dökümü. Kampanya ve az katılımlı mahalle bonusu ayrı
/// defter kayıtları olarak yazılır; "yağ değil" kararında hepsi geri alınır.
class PointBreakdown {
  final int base, campaign, lowBonus;
  const PointBreakdown(this.base, this.campaign, this.lowBonus);
  int get total => base + campaign + lowBonus;
}

const _defaultCampaignMonths = '7,8,10,11'; // 0 tabanlı: Ağu, Eyl, Kas, Ara

class Store {
  final Database db;
  Store(this.db);
  static Future<Store> open({
    DatabaseFactory? factory,
    String? databasePath,
  }) async {
    final f = factory ?? databaseFactory;
    final location =
        databasePath ?? path.join(await f.getDatabasesPath(), 'aytos.db');
    final db = await f.openDatabase(
      location,
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await db.execute(
            'CREATE TABLE users(id INTEGER PRIMARY KEY, name TEXT NOT NULL, email TEXT UNIQUE NOT NULL, password TEXT NOT NULL, role TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE containers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, neighborhood TEXT NOT NULL, street TEXT NOT NULL, lat REAL NOT NULL, lon REAL NOT NULL, capacity REAL NOT NULL, fill REAL NOT NULL, active INTEGER NOT NULL DEFAULT 1)',
          );
          await db.execute(
            "CREATE TABLE deliveries(id TEXT PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id), container_id INTEGER NOT NULL REFERENCES containers(id), liters REAL NOT NULL, base_points INTEGER NOT NULL, created TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', reviewed TEXT, container_name TEXT NOT NULL, address TEXT NOT NULL, mahalle TEXT, month INTEGER)",
          );
          await db.execute(
            'CREATE TABLE ledger(id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id), delivery_id TEXT NOT NULL REFERENCES deliveries(id), kind TEXT NOT NULL, points INTEGER NOT NULL, created TEXT NOT NULL, UNIQUE(delivery_id, kind))',
          );
          await db.execute(
            'CREATE TABLE decisions(id INTEGER PRIMARY KEY, delivery_id TEXT UNIQUE NOT NULL REFERENCES deliveries(id), container_id INTEGER NOT NULL REFERENCES containers(id), command TEXT NOT NULL, state TEXT NOT NULL, created TEXT NOT NULL)',
          );
          await db.execute(
            "CREATE TABLE settings(id INTEGER PRIMARY KEY CHECK(id = 1), bonus INTEGER NOT NULL, penalty INTEGER NOT NULL, low_on INTEGER NOT NULL DEFAULT 1, low_bonus INTEGER NOT NULL DEFAULT 1, camp_months TEXT NOT NULL DEFAULT '$_defaultCampaignMonths', camp_mult REAL NOT NULL DEFAULT 1.5)",
          );
          await db.execute(
            'CREATE INDEX deliveries_mahalle ON deliveries(mahalle, created)',
          );
          await db.insert('settings', {'id': 1, 'bonus': 5, 'penalty': 200});
          await db.insert('users', {
            'name': 'Demo Admin',
            'email': 'admin@aytos.local',
            'password': await hashPassword('Aytos123!'),
            'role': 'admin',
          });
          // Demo noktalar; mahalle adları NCZ sınırlarına göre doğrulandı.
          for (final c in [
            {
              'name': 'Konteynır A',
              'neighborhood': 'Fatih',
              'street': 'Demo nokta 1',
              'lat': 39.8180,
              'lon': 34.8147,
              'capacity': 100.0,
              'fill': 20.0,
            },
            {
              'name': 'Konteynır B',
              'neighborhood': 'Medrese',
              'street': 'Demo nokta 2',
              'lat': 39.8222,
              'lon': 34.8087,
              'capacity': 100.0,
              'fill': 65.0,
            },
            {
              'name': 'Konteynır C',
              'neighborhood': 'Erdoğan Akdağ',
              'street': 'Demo nokta 3',
              'lat': 39.8240,
              'lon': 34.8202,
              'capacity': 100.0,
              'fill': 95.0,
            },
          ]) {
            await db.insert('containers', c);
          }
        },
        onUpgrade: (db, from, to) async {
          if (from < 2) {
            await db.execute('ALTER TABLE deliveries ADD COLUMN mahalle TEXT');
            await db.execute('ALTER TABLE deliveries ADD COLUMN month INTEGER');
            await db.execute(
              'ALTER TABLE settings ADD COLUMN low_on INTEGER NOT NULL DEFAULT 1',
            );
            await db.execute(
              'ALTER TABLE settings ADD COLUMN low_bonus INTEGER NOT NULL DEFAULT 1',
            );
            await db.execute(
              "ALTER TABLE settings ADD COLUMN camp_months TEXT NOT NULL DEFAULT '$_defaultCampaignMonths'",
            );
            await db.execute(
              'ALTER TABLE settings ADD COLUMN camp_mult REAL NOT NULL DEFAULT 1.5',
            );
            await db.execute(
              'CREATE INDEX IF NOT EXISTS deliveries_mahalle ON deliveries(mahalle, created)',
            );
          }
        },
      ),
    );
    return Store(db);
  }

  static Future<String> hashPassword(String password, {List<int>? salt}) async {
    final s = salt ?? List.generate(16, (_) => Random.secure().nextInt(256));
    final key = await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 120000,
      bits: 256,
    ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: s);
    return '${base64Encode(s)}:${base64Encode(await key.extractBytes())}';
  }

  Future<DbRow> register(String name, String email, String password) async {
    name = name.trim();
    email = email.trim().toLowerCase();
    if (name.length < 2 ||
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email) ||
        password.length < 8) {
      throw Exception(
        'Ad en az 2, parola en az 8 karakter olmalı; geçerli bir e-posta girin.',
      );
    }
    if ((await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
    )).isNotEmpty) {
      throw Exception('Bu e-posta zaten kayıtlı.');
    }
    final id = await db.insert('users', {
      'name': name,
      'email': email,
      'password': await hashPassword(password),
      'role': 'user',
    });
    return (await db.query('users', where: 'id = ?', whereArgs: [id])).single;
  }

  Future<DbRow> login(String email, String password) async {
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
    );
    if (rows.isNotEmpty) {
      final stored = rows.single['password'] as String;
      final candidate = await hashPassword(
        password,
        salt: base64Decode(stored.split(':').first),
      );
      var difference = 0;
      for (var i = 0; i < stored.length; i++) {
        difference |= stored.codeUnitAt(i) ^ candidate.codeUnitAt(i);
      }
      if (difference == 0) {
        return rows.single;
      }
    }
    throw Exception('E-posta veya parola hatalı.');
  }

  Future<List<DbRow>> containers() => db.query('containers', orderBy: 'name');
  Future<List<DbRow>> deliveries({int? userId}) => db.rawQuery(
    '''SELECT d.*, u.name AS user_name FROM deliveries d JOIN users u ON u.id = d.user_id ${userId == null ? '' : 'WHERE d.user_id = ?'} ORDER BY d.created DESC''',
    userId == null ? [] : [userId],
  );
  Future<List<DbRow>> ranking() => db.rawQuery(
    "SELECT u.id, u.name, COALESCE(SUM(l.points),0) AS points FROM users u LEFT JOIN ledger l ON l.user_id = u.id WHERE u.role = 'user' GROUP BY u.id ORDER BY points DESC, u.name",
  );
  Future<List<DbRow>> ledger(int userId) => db.query(
    'ledger',
    where: 'user_id = ?',
    whereArgs: [userId],
    orderBy: 'id DESC',
  );
  Future<DbRow> settings() async => (await db.query('settings')).single;

  static Set<int> campaignMonths(DbRow settings) => {
    for (final s in ((settings['camp_months'] as String?) ?? '').split(','))
      if (int.tryParse(s.trim()) != null) int.parse(s.trim()),
  };

  Future<void> saveSettings(
    int bonus,
    int penalty, {
    bool? lowOn,
    int? lowBonus,
    Set<int>? campaignMonths,
    double? campaignMultiplier,
  }) async {
    if (bonus < 0 || penalty < 0 || (lowBonus ?? 0) < 0) {
      throw Exception('Puan değerleri negatif olamaz.');
    }
    if (campaignMultiplier != null &&
        (campaignMultiplier < 1 || campaignMultiplier > 3)) {
      throw Exception('Kampanya çarpanı 1 ile 3 arasında olmalı.');
    }
    final row = <String, Object?>{'bonus': bonus, 'penalty': penalty};
    if (lowOn != null) row['low_on'] = lowOn ? 1 : 0;
    if (lowBonus != null) row['low_bonus'] = lowBonus;
    if (campaignMonths != null) {
      row['camp_months'] = (campaignMonths.toList()..sort()).join(',');
    }
    if (campaignMultiplier != null) row['camp_mult'] = campaignMultiplier;
    await db.update('settings', row, where: 'id = 1');
  }

  Future<void> saveContainer(DbRow row) async {
    if ((row['capacity'] as num) <= 0 ||
        (row['fill'] as num) < 0 ||
        (row['fill'] as num) > (row['capacity'] as num)) {
      throw Exception('Doluluk 0 ile kapasite arasında olmalı.');
    }
    if (row['id'] == null) {
      await db.insert('containers', row);
    } else {
      await db.update(
        'containers',
        row,
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }

  /// Toplama rotasında boşaltılan konteynırın doluluğu sıfırlanır.
  Future<void> emptyContainer(int id) =>
      db.update('containers', {'fill': 0.0}, where: 'id = ?', whereArgs: [id]);

  /// Eski kurulumlarda elle yazılmış mahalle adlarını haritadaki sınırla eşler.
  Future<void> syncNeighborhoods(
    String? Function(double lat, double lon) at,
  ) async {
    for (final c in await containers()) {
      final m = at((c['lat'] as num).toDouble(), (c['lon'] as num).toDouble());
      if (m != null && m != c['neighborhood']) {
        await db.update(
          'containers',
          {'neighborhood': m},
          where: 'id = ?',
          whereArgs: [c['id']],
        );
      }
    }
  }

  /// İP-9: son 30 günde teslim sayısı en düşük üçte birlik mahalleler.
  /// Eşitlikte eşik değerdeki bütün mahalleler dahil edilir.
  static Future<Set<String>> _lowParticipation(
    DatabaseExecutor ex,
    Iterable<String> names,
    DateTime at,
  ) async {
    final all = names.toList();
    if (all.length < 3) return {};
    final rows = await ex.rawQuery(
      "SELECT mahalle, COUNT(*) AS n FROM deliveries WHERE status != 'rejected' AND mahalle IS NOT NULL AND created >= ? AND created < ? GROUP BY mahalle",
      [
        at.toUtc().subtract(const Duration(days: 30)).toIso8601String(),
        at.toUtc().toIso8601String(),
      ],
    );
    final counts = {for (final n in all) n: 0};
    for (final r in rows) {
      if (counts.containsKey(r['mahalle'])) {
        counts[r['mahalle'] as String] = (r['n'] as num).toInt();
      }
    }
    final sorted = counts.values.toList()..sort();
    final threshold = sorted[sorted.length ~/ 3 - 1];
    return {
      for (final e in counts.entries)
        if (e.value <= threshold) e.key,
    };
  }

  Future<Set<String>> lowParticipation(
    Iterable<String> names, {
    DateTime? at,
  }) => _lowParticipation(db, names, at ?? DateTime.now());

  static Future<PointBreakdown> _points(
    DatabaseExecutor ex,
    double liters,
    String? mahalle,
    Iterable<String> names,
    DateTime at,
  ) async {
    final s = (await ex.query('settings')).single;
    final base = (liters * 10).round();
    final campaign = campaignMonths(s).contains(at.month - 1)
        ? (base * (((s['camp_mult'] as num?) ?? 1) - 1)).round()
        : 0;
    final low =
        mahalle != null &&
            (s['low_on'] ?? 1) == 1 &&
            (await _lowParticipation(ex, names, at)).contains(mahalle)
        ? ((s['low_bonus'] as num?) ?? 1).toInt()
        : 0;
    return PointBreakdown(base, campaign, low);
  }

  /// Teslim öncesi kullanıcıya gösterilen tahmini kazanç.
  Future<PointBreakdown> previewPoints(
    double liters, {
    String? mahalle,
    Iterable<String> names = const [],
    DateTime? at,
  }) => _points(db, liters, mahalle, names, at ?? DateTime.now());

  // Confirmation and points are committed together. The session ID is idempotent.
  Future<PointBreakdown?> confirm(
    String sessionId,
    int userId,
    int containerId,
    double liters, {
    String? mahalle,
    Iterable<String> names = const [],
    DateTime? at,
  }) async {
    if (liters <= 0 || !liters.isFinite) {
      throw Exception('Geçersiz miktar.');
    }
    final when = at ?? DateTime.now();
    return db.transaction((tx) async {
      if ((await tx.query(
        'deliveries',
        where: 'id = ?',
        whereArgs: [sessionId],
      )).isNotEmpty) {
        return null;
      }
      final c = (await tx.query(
        'containers',
        where: 'id = ?',
        whereArgs: [containerId],
      )).single;
      if (c['active'] != 1 ||
          (c['capacity'] as num) - (c['fill'] as num) < liters) {
        throw Exception(
          'Konteynır artık uygun değil. Lütfen yeniden rota seçin.',
        );
      }
      final user = (await tx.query(
        'users',
        where: 'id = ?',
        whereArgs: [userId],
      )).single;
      if (user['role'] != 'user') {
        throw Exception('Teslim için kullanıcı hesabı gerekir.');
      }
      final p = await _points(tx, liters, mahalle, names, when);
      final now = when.toUtc().toIso8601String();
      await tx.insert('deliveries', {
        'id': sessionId,
        'user_id': userId,
        'container_id': containerId,
        'liters': liters,
        'base_points': p.base,
        'created': now,
        'container_name': c['name'],
        'address': '${c['neighborhood']} Mahallesi · ${c['street']}',
        'mahalle': mahalle,
        'month': when.month - 1,
      });
      Future<void> entry(String kind, int points) async {
        if (points == 0) return;
        await tx.insert('ledger', {
          'user_id': userId,
          'delivery_id': sessionId,
          'kind': kind,
          'points': points,
          'created': now,
        });
      }

      await entry('base', p.base);
      await entry('kampanya', p.campaign);
      await entry('mahalle', p.lowBonus);
      await tx.update(
        'containers',
        {'fill': (c['fill'] as num).toDouble() + liters},
        where: 'id = ?',
        whereArgs: [containerId],
      );
      return p;
    });
  }

  Future<void> review(int adminId, String deliveryId, bool oil) async {
    await db.transaction((tx) async {
      final admin = (await tx.query(
        'users',
        where: 'id = ?',
        whereArgs: [adminId],
      )).single;
      if (admin['role'] != 'admin') {
        throw Exception('Admin yetkisi gerekli.');
      }
      final d = (await tx.query(
        'deliveries',
        where: 'id = ?',
        whereArgs: [deliveryId],
      )).single;
      if (d['status'] != 'pending') {
        return;
      }
      final s = (await tx.query('settings')).single;
      final now = DateTime.now().toUtc().toIso8601String();
      await tx.update(
        'deliveries',
        {'status': oil ? 'accepted' : 'rejected', 'reviewed': now},
        where: 'id = ?',
        whereArgs: [deliveryId],
      );
      if (!oil) {
        final earned = Sqflite.firstIntValue(
          await tx.rawQuery(
            "SELECT COALESCE(SUM(points),0) FROM ledger WHERE delivery_id = ? AND kind IN ('base','kampanya','mahalle')",
            [deliveryId],
          ),
        )!;
        await tx.insert('ledger', {
          'user_id': d['user_id'],
          'delivery_id': deliveryId,
          'kind': 'reversal',
          'points': -earned,
          'created': now,
        });
      }
      await tx.insert('ledger', {
        'user_id': d['user_id'],
        'delivery_id': deliveryId,
        'kind': oil ? 'bonus' : 'penalty',
        'points': oil ? s['bonus'] : -(s['penalty'] as int),
        'created': now,
      });
      await tx.insert('decisions', {
        'delivery_id': deliveryId,
        'container_id': d['container_id'],
        'command': oil ? 'ACCEPT' : 'REJECT',
        'state': 'simulated',
        'created': now,
      });
    });
  }

  /// İP-8: mahallelere göre kabul edilen + bekleyen teslim litresi.
  Future<Map<String, ({double liters, int count})>> mahalleStats({
    int days = 90,
  }) async {
    final rows = await db.rawQuery(
      "SELECT mahalle, SUM(liters) AS l, COUNT(*) AS n FROM deliveries WHERE status != 'rejected' AND mahalle IS NOT NULL AND created >= ? GROUP BY mahalle",
      [DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String()],
    );
    return {
      for (final r in rows)
        r['mahalle'] as String: (
          liters: (r['l'] as num).toDouble(),
          count: (r['n'] as num).toInt(),
        ),
    };
  }

  /// İP-11: mahallenin son 30 gündeki toplamı ve kullanıcının payı.
  Future<({double total, double mine})> mahalleMonth(
    String mahalle,
    int userId,
  ) async {
    final r = (await db.rawQuery(
      "SELECT COALESCE(SUM(liters),0) AS t, COALESCE(SUM(CASE WHEN user_id = ? THEN liters ELSE 0 END),0) AS m FROM deliveries WHERE status != 'rejected' AND mahalle = ? AND created >= ?",
      [
        userId,
        mahalle,
        DateTime.now()
            .toUtc()
            .subtract(const Duration(days: 30))
            .toIso8601String(),
      ],
    )).single;
    return (
      total: (r['t'] as num).toDouble(),
      mine: (r['m'] as num).toDouble(),
    );
  }

  Future<double> litersSince(Duration d) async =>
      ((await db.rawQuery(
                "SELECT COALESCE(SUM(liters),0) AS t FROM deliveries WHERE status != 'rejected' AND created >= ?",
                [DateTime.now().toUtc().subtract(d).toIso8601String()],
              )).single['t']
              as num)
          .toDouble();
}
