import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'geo.dart';
import 'main.dart';
import 'map_view.dart';
import 'routing.dart';
import 'store.dart';
import 'ui.dart';

/// Demo konumu: Fatih Mahallesi, Konteynır A'ya yaklaşık 535 m.
const demoPosition = LatLng(39.8215, 34.8190);
const _ledgerText = {
  'base': 'Teslim',
  'kampanya': 'Kampanya',
  'mahalle': 'Az katılımlı mahalle bonusu',
  'bonus': 'Onay bonusu',
  'reversal': 'Teslim puanı iadesi',
  'penalty': 'Ceza',
};

class UserHome extends StatefulWidget {
  final Store store;
  final Geo geo;
  final DbRow user;
  const UserHome({
    super.key,
    required this.store,
    required this.geo,
    required this.user,
  });
  @override
  State<UserHome> createState() => _UserHomeState();
}

class _UserHomeState extends State<UserHome> {
  final map = MapController();
  final router = Routing();
  List<DbRow> containers = [], history = [], ledger = [];
  DbRow settings = const {
    'bonus': 5,
    'penalty': 200,
    'camp_mult': 1.5,
    'low_bonus': 1,
  };
  Map<String, ({double liters, int count})> stats = {};
  Set<String> low = {};
  ({double total, double mine})? mahalleMonth;
  PointBreakdown? preview;
  LatLng? position;
  RouteResult? selected;
  StreamSubscription<Position>? gps;
  double liters = 1;
  bool walking = true, busy = false, started = false, demo = false;
  bool refreshing = false, density = false, rankByArea = false;
  int tab = 0;
  String? sessionId;
  DateTime lastRoute = DateTime.fromMillisecondsSinceEpoch(0);
  LatLng? lastRoutedPosition;

  Geo get geo => widget.geo;
  int get userId => widget.user['id'] as int;
  int get month0 => DateTime.now().month - 1;
  Set<int> get campaign => Store.campaignMonths(settings);
  String? get here => position == null ? null : geo.mahalleAt(position!);

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  @override
  void dispose() {
    gps?.cancel();
    map.dispose();
    super.dispose();
  }

  String? myMahalle() {
    if (here != null) return here;
    for (final d in history) {
      if (d['mahalle'] != null) return d['mahalle'] as String;
    }
    return null;
  }

  Future<void> load() async {
    try {
      final s = widget.store;
      final r = await (
        s.containers(),
        s.deliveries(userId: userId),
        s.ledger(userId),
        s.settings(),
        s.mahalleStats(),
        s.lowParticipation(geo.names),
      ).wait;
      if (!mounted) return;
      setState(() {
        containers = r.$1;
        history = r.$2;
        ledger = r.$3;
        settings = r.$4;
        stats = r.$5;
        low = r.$6;
      });
      await refreshPreview();
      final m = myMahalle();
      if (m != null) {
        final mm = await s.mahalleMonth(m, userId);
        if (mounted) setState(() => mahalleMonth = mm);
      }
    } catch (e) {
      if (mounted) notify(context, e);
    }
  }

  Future<void> refreshPreview() async {
    final p = await widget.store.previewPoints(
      liters,
      mahalle: here,
      names: geo.names,
    );
    if (mounted) setState(() => preview = p);
  }

  Future<void> locate() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Telefonun konum hizmetini açın.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Konum izni kapalı. Telefonun uygulama ayarlarından izin verin.',
        );
      }
      if (permission == LocationPermission.denied) {
        throw Exception(
          'Rota için konum izni gerekli. Demo konumunu da kullanabilirsiniz.',
        );
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      await gps?.cancel();
      setPosition(LatLng(p.latitude, p.longitude), isDemo: false);
      // 10 m'den küçük hareketler yok sayılır: gereksiz yeniden çizim ve pil tüketimi azalır.
      gps =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            ),
          ).listen(
            (p) {
              if (!mounted) return;
              final next = LatLng(p.latitude, p.longitude);
              setState(() => position = next);
              if (started) {
                map.move(next, map.camera.zoom);
                unawaited(updateRoute(next));
              }
            },
            onError: (Object e) {
              if (mounted) notify(context, 'Konum takibi durdu: ${message(e)}');
            },
          );
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void setPosition(LatLng p, {required bool isDemo}) {
    setState(() {
      position = p;
      demo = isDemo;
      invalidate();
    });
    map.move(p, 15);
    unawaited(refreshPreview());
  }

  Future<void> useDemo() async {
    await gps?.cancel();
    gps = null;
    if (mounted) setPosition(demoPosition, isDemo: true);
  }

  Future<void> updateRoute(LatLng next) async {
    if (refreshing ||
        selected == null ||
        DateTime.now().difference(lastRoute).inSeconds < 30) {
      return;
    }
    if (lastRoutedPosition != null && meters(lastRoutedPosition!, next) < 30) {
      return;
    }
    refreshing = true;
    lastRoute = DateTime.now();
    final old = selected;
    try {
      final r = await router.route(next, old!.container, walking);
      if (mounted && started && identical(selected, old)) {
        setState(() {
          selected = r;
          lastRoutedPosition = next;
        });
      }
    } catch (e) {
      if (mounted && started) {
        notify(context, 'Rota güncellenemedi. Son rota gösteriliyor.');
      }
    } finally {
      refreshing = false;
    }
  }

  Future<void> findRoute() async {
    if (position == null) {
      notify(context, 'Önce konumunuzu alın veya demo konumunu seçin.');
      return;
    }
    if (here == null) {
      final n = geo.nearest(position!);
      notify(
        context,
        'Konumunuz hizmet alanı dışında (en yakın ${n.ad}, ${distanceText(n.distance)}). Demo konumuyla deneyebilirsiniz.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      final fresh = await widget.store.containers();
      final r = await router.best(position!, fresh, liters, walking);
      if (!mounted) return;
      setState(() {
        containers = fresh;
        selected = r;
        started = false;
        sessionId = newSession();
        lastRoutedPosition = position;
      });
      map.fitCamera(
        CameraFit.coordinates(
          coordinates: [position!, ...r.line],
          padding: const EdgeInsets.fromLTRB(40, 150, 40, 380),
        ),
      );
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> arrived() async {
    if (selected == null || sessionId == null || busy) return;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DeliveryPage(
          store: widget.store,
          geo: geo,
          user: widget.user,
          route: selected!,
          liters: liters,
          session: sessionId!,
          mahalle: here,
        ),
      ),
    );
    if (!mounted) return;
    if (result == true) {
      setState(() {
        invalidate();
        tab = 2;
      });
      await load();
    }
  }

  void invalidate() {
    selected = null;
    started = false;
    sessionId = null;
  }

  @override
  Widget build(BuildContext context) {
    final pending = history.where((d) => d['status'] == 'pending').length;
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: FloatingNav(
        index: tab,
        onTap: (i) {
          setState(() => tab = i);
          if (i != 0) unawaited(load());
        },
        items: [
          (Icons.map_outlined, 'Teslim', 0),
          (Icons.leaderboard_outlined, 'Mahalleler', 0),
          (Icons.water_drop_outlined, 'Etkim', 0),
          (Icons.history_rounded, 'Geçmiş', pending),
        ],
      ),
      body: TabStack(
        index: tab,
        children: [deliverTab(), rankingTab(), impactTab(), historyTab()],
      ),
    );
  }

  // ------------------------------------------------------------ Teslim

  Widget deliverTab() {
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      children: [
        Positioned.fill(
          child: CollectionMap(
            geo: geo,
            containers: containers.where((c) => c['active'] == 1).toList(),
            controller: map,
            position: position,
            route: selected?.line ?? const [],
            showDensity: density,
            selectedId: selected?.container['id'] as int?,
            onTap: started || busy ? null : (p) => setPosition(p, isDemo: true),
            onContainer: showContainer,
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: top + 10,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              locationPill(),
              if (campaign.contains(month0))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => tab = 2),
                    child: Tag(
                      '${geo.months[month0]} kampanyası · teslim puanı ×${multText(settings)}',
                      kind: TagKind.oil,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: density
                          ? const DensityLegend()
                          : const SizedBox.shrink(),
                    ),
                    const Spacer(),
                    Column(
                      children: [
                        MapFab(
                          icon: Icons.layers_outlined,
                          tooltip: 'Yoğunluk katmanı',
                          on: density,
                          onTap: () => setState(() => density = !density),
                        ),
                        const SizedBox(height: 8),
                        MapFab(
                          icon: Icons.my_location,
                          tooltip: 'Konuma odaklan',
                          onTap: () => map.move(position ?? yozgatCenter, 15),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              deliverSheet(),
            ],
          ),
        ),
      ],
    );
  }

  Widget locationPill() {
    final (icon, title, sub, out) = position == null
        ? (
            Icons.place_outlined,
            'Konum seçilmedi',
            'Konumunu kullan veya haritaya dokun',
            false,
          )
        : here != null
        ? (
            Icons.place_outlined,
            '$here Mahallesi',
            demo
                ? 'Demo konum · haritaya dokunup taşı'
                : 'GPS konumu · hizmet alanında',
            false,
          )
        : (() {
            final n = geo.nearest(position!);
            return (
              Icons.wrong_location_outlined,
              'Hizmet alanı dışında',
              'En yakın: ${n.ad}, ${distanceText(n.distance)} uzakta',
              true,
            );
          })();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white),
        boxShadow: kShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: position == null
                  ? null
                  : out
                  ? kDangerGrad
                  : kGrad,
              color: position == null ? C.a4 : null,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              size: 19,
              color: position == null ? C.ink3 : Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(sub, style: const TextStyle(fontSize: 12, color: C.ink2)),
              ],
            ),
          ),
          if (here != null &&
              (settings['low_on'] ?? 1) == 1 &&
              low.contains(here))
            Tag('+${settings['low_bonus'] ?? 1} bonus', kind: TagKind.oil),
        ],
      ),
    );
  }

  Widget deliverSheet() {
    final bottom = MediaQuery.paddingOf(context).bottom;
    // Küçük ekranlarda panel ekranın %58'ini geçmez, içerik kaydırılır.
    final maxContent = MediaQuery.sizeOf(context).height * .66 - 86 - bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(18, 8, 18, 86 + bottom),
      decoration: const BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x293C468C),
            blurRadius: 30,
            offset: Offset(0, -10),
          ),
        ],
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: maxContent < 160 ? 160 : maxContent,
        ),
        child: SingleChildScrollView(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      gradient: kGrad,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                if (selected == null)
                  ...quantityControls()
                else
                  ...routeControls(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> quantityControls() {
    final p = preview;
    final parts = [
      if (p != null) '${p.base} temel',
      if (p != null && p.campaign > 0) '+${p.campaign} kampanya',
      if (p != null && p.lowBonus > 0) '+${p.lowBonus} mahalle bonusu',
    ];
    return [
      const Text(
        'Ne kadar yağ getiriyorsun?',
        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          for (final l in const [0.5, 1.0, 2.0, 3.0, 5.0])
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: LiterChip(
                  liters: l,
                  selected: l == liters,
                  onTap: busy
                      ? null
                      : () {
                          setState(() {
                            liters = l;
                            invalidate();
                          });
                          unawaited(refreshPreview());
                        },
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Segmented(
        options: const [
          (Icons.directions_walk, 'Yürüyerek'),
          (Icons.directions_car, 'Araçla'),
        ],
        index: walking ? 0 : 1,
        onChanged: busy
            ? null
            : (i) => setState(() {
                walking = i == 0;
                invalidate();
              }),
      ),
      const SizedBox(height: 10),
      // Konum yokken önce konum seçtirilir; buton panelin altında kaybolmaz.
      if (position == null) ...[locationButtons(), const SizedBox(height: 10)],
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [C.a4, Color(0x99FFFFFF)]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tahmini kazanç',
                  style: TextStyle(fontSize: 11.5, color: C.ink2),
                ),
                Text(
                  '${p?.total ?? (liters * 10).round()} puan',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: C.a1,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                parts.join(' · '),
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 11.5, color: C.ink2),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      GradientButton(
        busy ? 'Yol mesafeleri hesaplanıyor…' : 'Uygun konteynırı bul',
        busy: busy,
        onPressed: findRoute,
      ),
      if (position != null) ...[const SizedBox(height: 8), locationButtons()],
    ];
  }

  Widget locationButtons() => Row(
    children: [
      Expanded(
        child: GhostButton(
          'Konumumu kullan',
          icon: Icons.my_location,
          onPressed: busy ? null : locate,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: GhostButton('Demo konum', onPressed: busy ? null : useDemo),
      ),
    ],
  );

  List<Widget> routeControls() {
    final r = selected!, c = r.container;
    final ratio = (c['fill'] as num) / (c['capacity'] as num);
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  started ? 'Yoldasın' : 'En yakın uygun konteynır',
                  style: tiny,
                ),
                Text(
                  c['name'] as String,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${c['neighborhood']} Mah. · ${c['street']}',
                  style: muted,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ShaderMask(
                shaderCallback: kGrad.createShader,
                child: Text(
                  '${(r.seconds / 60).ceil()} dk',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Text(distanceText(r.meters), style: muted),
            ],
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          const Text('Doluluk', style: tiny),
          const Spacer(),
          Text(
            '${litersText(c['fill'] as num)} / ${litersText(c['capacity'] as num)} L',
            style: tiny,
          ),
        ],
      ),
      const SizedBox(height: 4),
      GradientBar(
        ratio.toDouble(),
        gradient: ratio >= .9
            ? kDangerGrad
            : ratio >= .7
            ? kWarnGrad
            : kGrad,
      ),
      const SizedBox(height: 8),
      Text(
        started
            ? (walking
                  ? 'Yürüyüş rotası · haritadaki mavi hattı takip edin.'
                  : 'Araç rotası · haritadaki mavi hattı takip edin.')
            : '${r.candidates} konteynır arasında ${walking ? 'yürüyüş' : 'araç'} yolu mesafesine göre seçildi.',
        style: tiny,
      ),
      const SizedBox(height: 10),
      if (!started) ...[
        GradientButton(
          'Başlat',
          onPressed: () => setState(() {
            started = true;
            lastRoute = DateTime.now();
          }),
        ),
        const SizedBox(height: 8),
        GhostButton('Vazgeç', onPressed: () => setState(invalidate)),
      ] else ...[
        GradientButton(
          'Konuma geldim · QR okut',
          oil: true,
          icon: Icons.qr_code_scanner,
          onPressed: busy ? null : arrived,
        ),
        const SizedBox(height: 8),
        GhostButton(
          'Yönlendirmeyi durdur',
          onPressed: () => setState(() => started = false),
        ),
      ],
    ];
  }

  void showContainer(DbRow c) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: C.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            c['name'] as String,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          Text('${c['neighborhood']} Mahallesi · ${c['street']}', style: muted),
          const SizedBox(height: 12),
          GradientBar(((c['fill'] as num) / (c['capacity'] as num)).toDouble()),
          const SizedBox(height: 6),
          Text(
            'Simülasyon doluluğu: ${litersText(c['fill'] as num)} / ${litersText(c['capacity'] as num)} L',
            style: tiny,
          ),
        ],
      ),
    ),
  );

  // ------------------------------------------------------------ Mahalleler

  Widget rankingTab() {
    final mine = myMahalle();
    final lowOn = (settings['low_on'] ?? 1) == 1;
    double value(Mahalle m) {
      final l = stats[m.ad]?.liters ?? 0;
      return rankByArea ? l / m.alan : l;
    }

    final list = [...geo.mahalleler]
      ..sort((a, b) {
        final c = value(b).compareTo(value(a));
        return c != 0 ? c : a.ad.compareTo(b.ad);
      });
    final max = list.isEmpty
        ? 1.0
        : (value(list.first) == 0 ? 1.0 : value(list.first));
    final rank = mine == null ? 0 : list.indexWhere((m) => m.ad == mine) + 1;
    return SilkPage(
      title: 'Mahalleler',
      subtitle: 'Atık yağını en çok toplayan mahalleler · son 90 gün',
      onRefresh: load,
      children: [
        if (mine != null)
          SoftCard(
            hero: true,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Senin mahallen',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xD9FFFFFF),
                        ),
                      ),
                      Text(
                        mine,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${list.length} mahalle içinde · ${classText[geo.byName[mine]?.sinif]?.toLowerCase() ?? ''} bölge${lowOn && low.contains(mine) ? ' · teslimlerine +${settings['low_bonus'] ?? 1}' : ''}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xD9FFFFFF),
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$rank.',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        Segmented(
          options: const [(null, 'Toplam litre'), (null, 'km² başına')],
          index: rankByArea ? 1 : 0,
          onChanged: (i) => setState(() => rankByArea = i == 1),
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++)
                RankRow(
                  rank: i + 1,
                  mahalle: list[i],
                  value: value(list[i]),
                  max: max,
                  unit: rankByArea ? 'L/km²' : 'litre',
                  mine: list[i].ad == mine,
                  bonus: lowOn && low.contains(list[i].ad)
                      ? settings['low_bonus'] as int? ?? 1
                      : 0,
                ),
            ],
          ),
        ),
        const Text(
          'Renkli nokta mahallenin yoğunluk sınıfını gösterir (Sudenur Ceyhan, Yozgat Bozok Üniversitesi). +1 etiketi: son 30 günde katılımı en düşük mahalleler; buradan yapılan teslime küçük bir bonus eklenir. Reddedilen teslimler sayılmaz.',
          style: tiny,
        ),
      ],
    );
  }

  // ------------------------------------------------------------ Etkim

  Widget impactTab() {
    final valid = history.where((d) => d['status'] != 'rejected');
    final total = valid.fold<double>(
      0,
      (a, d) => a + (d['liters'] as num).toDouble(),
    );
    final points = ledger.fold<int>(0, (a, l) => a + (l['points'] as int));
    final mine = myMahalle();
    final camp = campaign;
    final now = month0;
    final next = [
      for (var k = 1; k < 12; k++) (now + k) % 12,
    ].where(camp.contains).firstOrNull;
    final expected = mine == null ? 0.0 : geo.expectedLiters(mine, now);
    return SilkPage(
      title: 'Etkim',
      subtitle: '${widget.user['name']} · $points puan',
      onRefresh: load,
      children: [
        SoftCard(
          hero: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bugüne kadar doğru konteynıra götürdüğün',
                style: TextStyle(fontSize: 12, color: Color(0xD9FFFFFF)),
              ),
              Text(
                '${litersText(total)} L',
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                runSpacing: 6,
                children: [
                  _Stat('${valid.length}', 'teslim'),
                  _Stat(
                    '≈ ${litersText(double.parse((total * .85).toStringAsFixed(1)))} L',
                    'biyodizele dönüşebilir*',
                  ),
                  _Stat('$points', 'puan'),
                ],
              ),
            ],
          ),
        ),
        if (mine != null)
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$mine Mahallesi · son 30 gün', style: sectionTitle),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${litersText(mahalleMonth?.total ?? 0)} L',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Senin payın %${((mahalleMonth?.mine ?? 0) / ((mahalleMonth?.total ?? 0) == 0 ? 1 : mahalleMonth!.total) * 100).round()}',
                            style: muted,
                          ),
                        ],
                      ),
                    ),
                    if (geo.byName[mine] != null)
                      Tag(
                        classText[geo.byName[mine]!.sinif]!,
                        leading: Dot(C.density(geo.byName[mine]!.sinif)),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                GradientBar(
                  expected == 0 ? 0 : (mahalleMonth?.total ?? 0) / expected,
                  gradient: kOilGrad,
                ),
                const SizedBox(height: 4),
                Text(
                  '2025 verisine göre ${geo.months[now]} ayında bu mahalleden beklenen ≈ ${litersText(double.parse(expected.toStringAsFixed(1)))} L',
                  style: tiny,
                ),
              ],
            ),
          ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Mevsimsel kampanyalar', style: sectionTitle),
                  ),
                  if (camp.contains(now))
                    const Tag('Şu an aktif', kind: TagKind.oil),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '2025’te toplanan yağ ${(camp.toList()..sort()).map((m) => geo.months[m]).join(', ')} aylarında ortalamanın çok altında kaldı. Bu aylarda teslim puanı ×${multText(settings)}.',
                style: muted,
              ),
              const SizedBox(height: 8),
              MonthChart(
                values: geo.monthlyKg,
                labels: geo.months,
                highlight: camp,
                current: now,
              ),
              const SizedBox(height: 6),
              Text(
                '${camp.contains(now)
                    ? '${geo.months[now]} kampanyası devam ediyor. '
                    : next != null
                    ? 'Sıradaki kampanya: ${geo.months[next]}. '
                    : ''}Şeftali sütunlar kampanya ayları, çerçeveli sütun bu ay.',
                style: tiny,
              ),
            ],
          ),
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Puanlar nasıl hesaplanır?', style: sectionTitle),
              const KV('Her litre', '10 puan'),
              KV('Kampanya ayında', '×${multText(settings)}'),
              KV(
                'Az katılımlı mahalleden teslim',
                '+${settings['low_bonus'] ?? 1}',
              ),
              KV('Admin “yağ” onayı', '+${settings['bonus']}', color: C.a1),
              KV(
                'Yağ dışı sıvı',
                'iade ve −${settings['penalty']}',
                color: C.danger,
              ),
            ],
          ),
        ),
        const Text(
          '* Yaklaşık dönüşüm oranı (%85) gösterim amaçlıdır; gerçek değer tesis ve yağ kalitesine göre değişir.',
          style: tiny,
        ),
      ],
    );
  }

  // ------------------------------------------------------------ Geçmiş

  Widget historyTab() => SilkPage(
    title: 'Geçmiş',
    subtitle: '${history.length} teslim',
    onRefresh: load,
    children: [
      if (history.isEmpty) const Text('Henüz teslim yapmadınız.', style: muted),
      for (final d in history)
        DeliveryCard(
          delivery: d,
          ledger: ledger.where((l) => l['delivery_id'] == d['id']).toList(),
        ),
    ],
  );
}

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: Color(0xD9FFFFFF)),
        ),
      ],
    ),
  );
}

String multText(DbRow settings) {
  final m = ((settings['camp_mult'] as num?) ?? 1.5).toDouble();
  return (m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toString())
      .replaceAll('.', ',');
}

String distanceText(double m) => m >= 1000
    ? '${(m / 1000).toStringAsFixed(2).replaceAll('.', ',')} km'
    : '${m.round()} m';

// ------------------------------------------------------------ Ortak parçalar

class LiterChip extends StatelessWidget {
  final double liters;
  final bool selected;
  final VoidCallback? onTap;
  const LiterChip({
    super.key,
    required this.liters,
    required this.selected,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: reduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        transform: Matrix4.translationValues(0, selected ? -2 : 0, 0),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          gradient: selected ? kGrad : null,
          color: selected ? null : const Color(0xB3FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? Colors.transparent : C.line,
            width: 1.5,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x404A76DC),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Text(
              litersText(liters),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: selected ? Colors.white : C.ink,
              ),
            ),
            Text(
              'litre',
              style: TextStyle(
                fontSize: 10.5,
                color: selected ? const Color(0xD9FFFFFF) : C.ink3,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class Segmented extends StatelessWidget {
  final List<(IconData?, String)> options;
  final int index;
  final ValueChanged<int>? onChanged;
  const Segmented({
    super.key,
    required this.options,
    required this.index,
    this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0x8CFFFFFF),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: C.line),
    ),
    child: Row(
      children: [
        for (var i = 0; i < options.length; i++)
          Expanded(
            child: GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(i),
              child: AnimatedContainer(
                duration: reduceMotion(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: i == index ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: i == index
                      ? const [
                          BoxShadow(
                            color: Color(0x293C468C),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (options[i].$1 != null) ...[
                      Icon(
                        options[i].$1,
                        size: 18,
                        color: i == index ? C.a1 : C.ink2,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        options[i].$2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: i == index ? C.a1 : C.ink2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class MapFab extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool on;
  final VoidCallback onTap;
  const MapFab({
    super.key,
    required this.icon,
    required this.tooltip,
    this.on = false,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          gradient: on ? kGrad : null,
          color: on ? null : C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white),
          boxShadow: kShadow,
        ),
        child: Icon(icon, color: on ? Colors.white : C.ink),
      ),
    ),
  );
}

class DensityLegend extends StatelessWidget {
  const DensityLegend({super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
    decoration: BoxDecoration(
      color: C.surface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: kShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Yoğunluk (2025)',
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        ),
        for (final k in ['cok', 'orta', 'az'])
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Dot(C.density(k)),
                const SizedBox(width: 6),
                Text(classText[k]!, style: const TextStyle(fontSize: 11.5)),
              ],
            ),
          ),
      ],
    ),
  );
}

class RankRow extends StatelessWidget {
  final int rank;
  final Mahalle mahalle;
  final double value, max;
  final String unit;
  final bool mine;
  final int bonus;
  const RankRow({
    super.key,
    required this.rank,
    required this.mahalle,
    required this.value,
    required this.max,
    required this.unit,
    required this.mine,
    required this.bonus,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
    decoration: BoxDecoration(
      color: mine ? C.a4 : null,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: rank <= 3 ? kOilGrad : null,
            color: rank <= 3 ? null : const Color(0x1F788CBE),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$rank',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12.5,
              color: rank <= 3 ? C.oilInk : C.ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      mahalle.ad,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Dot(C.density(mahalle.sinif)),
                  if (bonus > 0) ...[
                    const SizedBox(width: 6),
                    Tag('+$bonus', kind: TagKind.oil),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              GradientBar(value / max, gradient: kOilGrad),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              litersText(double.parse(value.toStringAsFixed(1))),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(unit, style: tiny),
          ],
        ),
      ],
    ),
  );
}

class DeliveryCard extends StatelessWidget {
  final DbRow delivery;
  final List<DbRow> ledger;
  final Widget? actions;
  final bool showUser;
  const DeliveryCard({
    super.key,
    required this.delivery,
    required this.ledger,
    this.actions,
    this.showUser = false,
  });
  @override
  Widget build(BuildContext context) {
    final d = delivery;
    final kind = switch (d['status']) {
      'accepted' => TagKind.blue,
      'rejected' => TagKind.danger,
      _ => TagKind.warn,
    };
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${showUser ? '${d['user_name']} · ' : ''}${litersText(d['liters'] as num)} L',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${d['container_name']} · ${d['address']}',
                      style: tiny,
                    ),
                    Text(dateText(d['created']), style: tiny),
                    if (d['mahalle'] != null)
                      Text(
                        'Teslim eden mahallesi: ${d['mahalle']}',
                        style: tiny,
                      ),
                  ],
                ),
              ),
              Tag(statusText(d['status']), kind: kind),
            ],
          ),
          if (ledger.isNotEmpty) const Divider(height: 18, color: C.line),
          for (final l in ledger.reversed)
            KV(
              _ledgerText[l['kind']] ?? '${l['kind']}',
              '${(l['points'] as int) > 0 ? '+' : ''}${l['points']}',
              color: (l['points'] as int) > 0 ? C.a1 : C.danger,
            ),
          ?actions,
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ QR, onay, başarı

class DeliveryPage extends StatefulWidget {
  final Store store;
  final Geo geo;
  final DbRow user;
  final RouteResult route;
  final double liters;
  final String session;
  final String? mahalle;
  const DeliveryPage({
    super.key,
    required this.store,
    required this.geo,
    required this.user,
    required this.route,
    required this.liters,
    required this.session,
    this.mahalle,
  });
  @override
  State<DeliveryPage> createState() => _DeliveryPageState();
}

class _DeliveryPageState extends State<DeliveryPage> {
  final scanner = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool scanned = false, busy = false;
  PointBreakdown? preview, result;
  ({double total, double mine})? month;

  @override
  void initState() {
    super.initState();
    widget.store
        .previewPoints(
          widget.liters,
          mahalle: widget.mahalle,
          names: widget.geo.names,
        )
        .then((p) => mounted ? setState(() => preview = p) : null);
  }

  @override
  void dispose() {
    unawaited(scanner.dispose());
    super.dispose();
  }

  void detected(BarcodeCapture capture) {
    if (scanned ||
        !capture.barcodes.any((b) => b.rawValue?.isNotEmpty == true)) {
      return;
    }
    setState(() => scanned = true);
    unawaited(scanner.stop());
  }

  Future<void> confirm() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final p = await widget.store.confirm(
        widget.session,
        widget.user['id'] as int,
        widget.route.container['id'] as int,
        widget.liters,
        mahalle: widget.mahalle,
        names: widget.geo.names,
      );
      final m = widget.mahalle == null
          ? null
          : await widget.store.mahalleMonth(
              widget.mahalle!,
              widget.user['id'] as int,
            );
      if (mounted) {
        setState(() {
          result = p ?? preview;
          month = m;
        });
      }
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = result != null
        ? success()
        : scanned
        ? confirmView()
        : scanView();
    return AnimatedSwitcher(
      duration: reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 400),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, .04),
            end: Offset.zero,
          ).animate(a),
          child: c,
        ),
      ),
      child: child,
    );
  }

  Widget scanView() => Scaffold(
    key: const ValueKey('scan'),
    backgroundColor: const Color(0xFF141834),
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      title: const Text('Konteynır QR kodu'),
    ),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Text(
            'Hazne üzerindeki QR kodu çerçeveye getirin. Puan, sonraki ekranda onay verince eklenir.',
            style: TextStyle(color: Color(0xFFC9D2E8)),
          ),
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: scanner,
                onDetect: detected,
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Kamera açılamadı. Kamera iznini uygulama ayarlarından kontrol edin.\n${error.errorCode.name}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
              const IgnorePointer(child: Center(child: _ScanFrame())),
            ],
          ),
        ),
      ],
    ),
  );

  Widget confirmView() {
    final c = widget.route.container;
    final p = preview;
    return Scaffold(
      key: const ValueKey('confirm'),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Teslimi onayla'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Konteynır', style: tiny),
                Text(
                  c['name'] as String,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Yozgat · ${c['neighborhood']} Mahallesi · ${c['street']}',
                  style: muted,
                ),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Beyanın', style: tiny),
                Text(
                  '${litersText(widget.liters)} litre',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Divider(height: 22, color: C.line),
                KV(
                  'Teslim (1 L = 10 puan)',
                  '+${p?.base ?? (widget.liters * 10).round()}',
                  color: C.a1,
                ),
                if ((p?.campaign ?? 0) > 0)
                  KV('Kampanya ayı', '+${p!.campaign}', color: C.a1),
                if ((p?.lowBonus ?? 0) > 0)
                  KV(
                    'Az katılımlı mahalle (${widget.mahalle})',
                    '+${p!.lowBonus}',
                    color: C.a1,
                  ),
                KV(
                  'Toplam',
                  '+${p?.total ?? (widget.liters * 10).round()} puan',
                  color: C.a1,
                  bold: true,
                ),
              ],
            ),
          ),
          const Notice(
            'Puan, Onaylıyorum butonuna bastığınızda eklenir. Admin değerlendirmesinde yağ dışı sıvı tespit edilirse bu teslimden gelen puan geri alınır ve ceza uygulanır. Bu prototipte her okunabilir QR kabul edilir.',
          ),
          const SizedBox(height: 8),
          GradientButton(
            busy ? 'Kaydediliyor…' : 'Onaylıyorum',
            busy: busy,
            onPressed: confirm,
          ),
        ],
      ),
    );
  }

  Widget success() {
    final h = MediaQuery.sizeOf(context).height;
    final m = month;
    return Scaffold(
      key: const ValueKey('success'),
      body: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: h * .55,
            child: const SilkBackground(fadeBottom: false),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 70, 24, 24),
              child: Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: .5, end: 1),
                    duration: reduceMotion(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (_, s, child) =>
                        Transform.scale(scale: s, child: child),
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: const Color(0xD9FFFFFF),
                        shape: BoxShape.circle,
                        boxShadow: kShadow,
                        border: Border.all(color: Colors.white),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 56,
                        color: C.a1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  CountUp(
                    result!.total,
                    style: const TextStyle(
                      fontSize: 52,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2,
                    ),
                  ),
                  const Text(
                    'puan eklendi · admin onayı bekleniyor',
                    style: muted,
                  ),
                  const SizedBox(height: 22),
                  if (m != null && widget.mahalle != null)
                    SoftCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${widget.mahalle} Mahallesi · son 30 gün',
                                  style: tiny,
                                ),
                                Text(
                                  '${litersText(m.total)} L',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Bu toplamın %${(m.mine / (m.total == 0 ? 1 : m.total) * 100).round()}’i senden.',
                                  style: muted,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  GradientButton(
                    'Tamam',
                    onPressed: () {
                      notify(
                        context,
                        'Teslim kaydedildi. ${result!.total} puan eklendi.',
                      );
                      Navigator.of(context).pop(true);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanFrame extends StatefulWidget {
  const _ScanFrame();
  @override
  State<_ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends State<_ScanFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!reduceMotion(context) && !c.isAnimating) c.repeat(reverse: true);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      width: 230,
      height: 230,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: const Color(0xFFFFD7A8), width: 3),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: c,
            builder: (_, _) => Positioned(
              left: 16,
              right: 16,
              top: 16 + c.value * 195,
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  gradient: kOilGrad,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: const [
                    BoxShadow(color: Color(0xFFFFC9A8), blurRadius: 12),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
