import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'geo.dart';
import 'main.dart';
import 'map_view.dart';
import 'routing.dart';
import 'store.dart';
import 'ui.dart';
import 'user_home.dart';

class AdminHome extends StatefulWidget {
  final Store store;
  final Geo geo;
  final DbRow user;
  const AdminHome({
    super.key,
    required this.store,
    required this.geo,
    required this.user,
  });
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  final map = MapController();
  final router = Routing();
  List<DbRow> containers = [], deliveries = [], ledger = [];
  DbRow settings = const {
    'bonus': 5,
    'penalty': 200,
    'camp_mult': 1.5,
    'low_bonus': 1,
    'low_on': 1,
    'camp_months': '7,8,10,11',
  };
  Set<String> low = {};
  double last30 = 0;
  int tab = 0;
  int? planMonth;
  bool busy = false, density = false, suggestions = true, coverageOn = false;
  CollectionRoute? collect;

  Geo get geo => widget.geo;
  int get month0 => DateTime.now().month - 1;

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  @override
  void dispose() {
    map.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final s = widget.store;
      final r = await (
        s.containers(),
        s.deliveries(),
        s.settings(),
        s.lowParticipation(geo.names),
        s.litersSince(const Duration(days: 30)),
        s.db.query('ledger'),
      ).wait;
      if (!mounted) return;
      setState(() {
        containers = r.$1;
        deliveries = r.$2;
        settings = r.$3;
        low = r.$4;
        last30 = r.$5;
        ledger = r.$6;
      });
    } catch (e) {
      if (mounted) notify(context, e);
    }
  }

  Future<void> edit({DbRow? container, LatLng? point}) async {
    if (point != null && !geo.inArea(point)) {
      final n = geo.nearest(point);
      notify(
        context,
        'Bu nokta çalışma alanı dışında (en yakın ${n.ad}, ${distanceText(n.distance)}).',
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ContainerEditor(
          store: widget.store,
          geo: geo,
          container: container,
          point: point,
          nextIndex: containers.length,
        ),
      ),
    );
    await load();
  }

  Future<void> review(DbRow d, bool oil) async {
    if (busy) return;
    final earned = ledger
        .where(
          (l) =>
              l['delivery_id'] == d['id'] &&
              const ['base', 'kampanya', 'mahalle'].contains(l['kind']),
        )
        .fold<int>(0, (a, l) => a + (l['points'] as int));
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: C.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: Text(oil ? 'Yağ olarak onayla' : 'Yağ dışı sıvı olarak reddet'),
        content: Text(
          oil
              ? '${d['user_name']} için +${settings['bonus']} bonus eklenecek. Konteynır kabul kararı simüle edilecek.'
              : '${d['user_name']} için bu teslimden gelen $earned puan geri alınacak ve −${settings['penalty']} ceza uygulanacak. Konteynır ret kararı simüle edilecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Uygula'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() => busy = true);
    try {
      await widget.store.review(
        widget.user['id'] as int,
        d['id'] as String,
        oil,
      );
      await load();
      if (mounted) {
        notify(
          context,
          'Karar ve puan işlemi kaydedildi. Cihaz komutu yalnızca simüle edildi.',
        );
      }
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> buildRoute() async {
    if (busy) return;
    final due = geo
        .capacityPlan(containers, planMonth ?? month0)
        .where((r) => r.needsEmptying)
        .map((r) => r.container)
        .toList();
    if (due.isEmpty) {
      notify(context, 'Bu hafta boşaltılması gereken konteynır yok.');
      return;
    }
    setState(() => busy = true);
    try {
      final r = await router.collection(due);
      if (!mounted) return;
      setState(() {
        collect = r;
        tab = 1;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        map.fitCamera(
          CameraFit.coordinates(
            coordinates: r.line,
            padding: const EdgeInsets.fromLTRB(40, 140, 40, 380),
          ),
        );
      });
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> emptied(DbRow c) async {
    await widget.store.emptyContainer(c['id'] as int);
    final rest = collect!.stops.where((s) => s['id'] != c['id']).toList();
    setState(
      () => collect = rest.isEmpty
          ? null
          : CollectionRoute(
              rest,
              collect!.line,
              collect!.meters,
              collect!.seconds,
            ),
    );
    await load();
    if (mounted) notify(context, '${c['name']} boşaltıldı.');
  }

  @override
  Widget build(BuildContext context) {
    final pending = deliveries.where((d) => d['status'] == 'pending').length;
    return Scaffold(
      extendBody: true,
      bottomNavigationBar: FloatingNav(
        index: tab,
        onTap: (i) {
          setState(() => tab = i);
          unawaited(load());
        },
        items: [
          (Icons.dashboard_outlined, 'Özet', 0),
          (Icons.map_outlined, 'Harita', 0),
          (Icons.event_note_outlined, 'Plan', 0),
          (Icons.inbox_outlined, 'Teslimler', pending),
          (Icons.tune_rounded, 'Ayarlar', 0),
        ],
      ),
      body: TabStack(
        index: tab,
        children: [
          summaryTab(),
          mapTab(),
          planTab(),
          deliveriesTab(),
          settingsTab(),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Özet

  Widget summaryTab() {
    final plan = geo.capacityPlan(containers, month0);
    final cov = geo.coverage(containers);
    final pending = deliveries.where((d) => d['status'] == 'pending').length;
    final due = plan.where((p) => p.needsEmptying).length;
    final camp = Store.campaignMonths(settings);
    return SilkPage(
      title: 'Yönetim',
      subtitle:
          'Yozgat merkez · ${geo.months[month0]}${camp.contains(month0) ? ' · kampanya ayı' : ''}',
      onRefresh: load,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _Kpi(
              '$pending',
              'değerlendirme bekleyen teslim',
              onTap: () => setState(() => tab = 3),
            ),
            _Kpi(
              '$due',
              'konteynır bu hafta boşaltılmalı',
              alert: due > 0,
              onTap: () => setState(() => tab = 2),
            ),
            _Kpi(
              '%${(cov.ratio * 100).round()}',
              'talebin 400 m içinde konteynırı var',
              onTap: () => setState(() => tab = 1),
            ),
            _Kpi(
              '${litersText(double.parse(last30.toStringAsFixed(1)))} L',
              'son 30 günde toplanan',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('2025 aylık toplama (kg)', style: sectionTitle),
              const Text(
                'Şeftali: kampanya ayları · çerçeve: bu ay',
                style: tiny,
              ),
              const SizedBox(height: 6),
              MonthChart(
                values: geo.monthlyKg,
                labels: geo.months,
                highlight: camp,
                current: month0,
              ),
              const SizedBox(height: 4),
              Text(
                'Ortalama ${geo.monthlyAverage.round()} kg/ay. Kaynak: Sudenur Ceyhan, Yozgat Bozok Üniversitesi Şehir ve Bölge Planlama.',
                style: tiny,
              ),
            ],
          ),
        ),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Yerleşim önerisi', style: sectionTitle),
              const Text(
                'Konteynıra 400 m’den uzak, talebi en yüksek mahalleler:',
                style: muted,
              ),
              const SizedBox(height: 6),
              for (final (i, s) in cov.suggestions.take(3).indexed)
                KV(
                  '${i + 1}. ${s.m.ad}',
                  '${distanceText(s.distance)} · talep %${(s.m.demand / geo.totalDemand * 100).round()}',
                ),
              const SizedBox(height: 8),
              GhostButton(
                'Haritada gör',
                icon: Icons.map_outlined,
                color: C.a1,
                background: C.a4,
                onPressed: () => setState(() => tab = 1),
              ),
            ],
          ),
        ),
        const Text(
          'Talep payı = yoğunluk ağırlığı (çok 3, orta 2, az 1) × mahalle alanı.',
          style: tiny,
        ),
      ],
    );
  }

  // ------------------------------------------------------------ Harita

  Widget mapTab() {
    final top = MediaQuery.paddingOf(context).top;
    final cov = geo.coverage(containers);
    return Stack(
      children: [
        Positioned.fill(
          child: CollectionMap(
            geo: geo,
            containers: containers,
            controller: map,
            initialZoom: 13.6,
            showDensity: density,
            showCoverage: coverageOn,
            suggestions: suggestions && collect == null
                ? cov.suggestions
                : const [],
            onSuggestion: (m) => edit(point: m.merkez),
            route: collect?.line ?? const [],
            dashedRoute: true,
            stops: collect?.stops ?? const [],
            onTap: (p) => edit(point: p),
            onContainer: (c) => edit(container: c),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: top + 10,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _MapChip(
                  'Yoğunluk',
                  density,
                  () => setState(() => density = !density),
                ),
                _MapChip(
                  'Öneriler',
                  suggestions,
                  () => setState(() => suggestions = !suggestions),
                ),
                _MapChip(
                  '400 m kapsama',
                  coverageOn,
                  () => setState(() => coverageOn = !coverageOn),
                ),
                if (collect != null)
                  _MapChip(
                    'Toplama rotası ✕',
                    true,
                    () => setState(() => collect = null),
                  ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (density)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: DensityLegend(),
                  ),
                ),
              Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .46,
                ),
                padding: EdgeInsets.fromLTRB(
                  18,
                  10,
                  18,
                  92 + MediaQuery.paddingOf(context).bottom,
                ),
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
                child: SingleChildScrollView(
                  child: collect != null ? collectSheet() : placementSheet(cov),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget placementSheet(Coverage cov) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Konteynır yerleşimi',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
          ),
          Tag('kapsama %${(cov.ratio * 100).round()}', kind: TagKind.blue),
        ],
      ),
      const SizedBox(height: 4),
      const Text(
        'Haritaya dokun: yeni konteynır (mahalle otomatik bulunur). Numaralı halkalar önerilen noktalar.',
        style: tiny,
      ),
      const SizedBox(height: 6),
      if (cov.suggestions.isEmpty)
        const Text('Tüm mahalleler 400 m içinde.', style: muted),
      for (final (i, s) in cov.suggestions.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${i + 1}. ${s.m.ad}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 6),
                        Dot(C.density(s.m.sinif)),
                      ],
                    ),
                    Text(
                      'en yakın konteynır ${distanceText(s.distance)} · talep %${(s.m.demand / geo.totalDemand * 100).round()}',
                      style: tiny,
                    ),
                  ],
                ),
              ),
              GhostButton(
                'Ekle',
                color: C.a1,
                background: C.a4,
                onPressed: () => edit(point: s.m.merkez),
              ),
            ],
          ),
        ),
    ],
  );

  Widget collectSheet() {
    final r = collect!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Toplama rotası',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
            ),
            Tag('${distanceText(r.meters)} · ${(r.seconds / 60).ceil()} dk'),
          ],
        ),
        Text(
          'Çıkış noktası (varsayım) → ${r.stops.length} durak → dönüş',
          style: tiny,
        ),
        const SizedBox(height: 6),
        for (final (i, c) in r.stops.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${i + 1}. ${c['name']} · ${c['neighborhood']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${litersText(c['fill'] as num)} / ${litersText(c['capacity'] as num)} L',
                        style: tiny,
                      ),
                    ],
                  ),
                ),
                GhostButton(
                  'Boşaltıldı',
                  color: C.a1,
                  background: C.a4,
                  onPressed: () => emptied(c),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ Plan

  Widget planTab() {
    final m = planMonth ?? month0;
    final plan = geo.capacityPlan(containers, m);
    final camp = Store.campaignMonths(settings);
    return SilkPage(
      title: 'Boşaltma planı',
      subtitle: 'Yoğunluk ve 2025 aylık verisine göre tahmini dolma hızı',
      onRefresh: load,
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 12,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(geo.months[i].substring(0, 3)),
              selected: i == m,
              onSelected: (_) => setState(() => planMonth = i),
              selectedColor: C.a1,
              labelStyle: TextStyle(
                color: i == m ? Colors.white : C.ink,
                fontWeight: FontWeight.w700,
              ),
              backgroundColor: const Color(0xB3FFFFFF),
              side: const BorderSide(color: C.line),
              showCheckmark: false,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: geo.months[m],
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(
                        text:
                            ' · şehir geneli ≈ ${(geo.monthlyKg[m] / oilKgPerLiter).round()} L/ay',
                        style: muted,
                      ),
                    ],
                  ),
                ),
              ),
              if (camp.contains(m)) const Tag('kampanya', kind: TagKind.oil),
            ],
          ),
        ),
        for (final p in plan) _PlanCard(p),
        GradientButton(
          'Toplama rotası oluştur',
          icon: Icons.local_shipping_outlined,
          busy: busy,
          onPressed: buildRoute,
        ),
        const SizedBox(height: 10),
        const Text(
          'Her mahalle en yakın aktif konteynıra atanır; şehir toplamı talep payına göre bölünür (yağ ≈ 0,92 kg/L). Doluluk %70 veya 7 günden az kalırsa “bu hafta”, %90 veya 3 günden az kalırsa “acil”. Sensör verisi geldiğinde tahmin yerine ölçüm kullanılır.',
          style: tiny,
        ),
      ],
    );
  }

  // ------------------------------------------------------------ Teslimler

  Widget deliveriesTab() {
    final list = [...deliveries]
      ..sort((a, b) {
        final p =
            (a['status'] == 'pending' ? 0 : 1) -
            (b['status'] == 'pending' ? 0 : 1);
        return p != 0
            ? p
            : (b['created'] as String).compareTo(a['created'] as String);
      });
    return SilkPage(
      title: 'Teslimler',
      subtitle:
          'Yağ onayı +${settings['bonus']} · yağ değil: puan iadesi ve −${settings['penalty']}',
      onRefresh: load,
      children: [
        if (list.isEmpty)
          const Text(
            'Henüz teslim kaydı yok. Kullanıcı hesabıyla bir teslim oluşturun.',
            style: muted,
          ),
        for (final d in list)
          DeliveryCard(
            delivery: d,
            showUser: true,
            ledger: ledger.where((l) => l['delivery_id'] == d['id']).toList(),
            actions: d['status'] == 'pending'
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: GradientButton(
                            'Yağ',
                            icon: Icons.check,
                            compact: true,
                            onPressed: busy ? null : () => review(d, true),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GhostButton(
                            'Yağ değil',
                            icon: Icons.close,
                            color: C.danger,
                            background: C.dangerSoft,
                            onPressed: busy ? null : () => review(d, false),
                          ),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Cihaz kararı: ${d['status'] == 'accepted' ? 'ACCEPT' : 'REJECT'} · simüle edildi${d['reviewed'] != null ? ' · ${dateText(d['reviewed'])}' : ''}',
                      style: tiny,
                    ),
                  ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ Ayarlar

  Widget settingsTab() => SettingsForm(
    key: ValueKey(settings),
    store: widget.store,
    geo: geo,
    settings: settings,
    low: low,
    onSaved: load,
    onLogout: () => Navigator.pop(context),
  );
}

class _Kpi extends StatelessWidget {
  final String value, label;
  final bool alert;
  final VoidCallback? onTap;
  const _Kpi(this.value, this.label, {this.alert = false, this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white),
        boxShadow: kShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ShaderMask(
            shaderCallback: (alert ? kDangerGrad : kGrad).createShader,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -1,
              ),
            ),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: C.ink2),
          ),
        ],
      ),
    ),
  );
}

class _MapChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _MapChip(this.label, this.on, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          gradient: on ? kGrad : null,
          color: on ? null : C.surface,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: on ? Colors.transparent : Colors.white),
          boxShadow: kShadow,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
            color: on ? Colors.white : C.ink,
          ),
        ),
      ),
    ),
  );
}

class _PlanCard extends StatelessWidget {
  final CapacityRow p;
  const _PlanCard(this.p);
  @override
  Widget build(BuildContext context) {
    final c = p.container;
    final (tag, kind, grad) = switch (p.status) {
      'danger' => ('Acil', TagKind.danger, kDangerGrad),
      'warn' => ('Bu hafta', TagKind.warn, kWarnGrad),
      'off' => ('Pasif', TagKind.plain, kGrad),
      _ => ('Normal', TagKind.blue, kGrad),
    };
    final dtf = p.daysToFull.isInfinite
        ? '—'
        : p.daysToFull < 1
        ? '1 günden az'
        : '≈ ${p.daysToFull.round()} gün';
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c['name'] as String, style: sectionTitle),
                    Text(
                      '${c['neighborhood']} Mah. · talep payı %${(p.share * 100).round()}',
                      style: tiny,
                    ),
                  ],
                ),
              ),
              Tag(tag, kind: kind),
            ],
          ),
          const SizedBox(height: 10),
          GradientBar(p.ratio, gradient: grad),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '${litersText(c['fill'] as num)} / ${litersText(c['capacity'] as num)} L',
                style: tiny,
              ),
              const Spacer(),
              Text(
                'günde ≈ ${litersText(double.parse(p.litersPerDay.toStringAsFixed(1)))} L · dolmasına $dtf',
                style: tiny,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SettingsForm extends StatefulWidget {
  final Store store;
  final Geo geo;
  final DbRow settings;
  final Set<String> low;
  final Future<void> Function() onSaved;
  final VoidCallback onLogout;
  const SettingsForm({
    super.key,
    required this.store,
    required this.geo,
    required this.settings,
    required this.low,
    required this.onSaved,
    required this.onLogout,
  });
  @override
  State<SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends State<SettingsForm> {
  late final bonus = TextEditingController(text: '${widget.settings['bonus']}');
  late final penalty = TextEditingController(
    text: '${widget.settings['penalty']}',
  );
  late bool lowOn = (widget.settings['low_on'] ?? 1) == 1;
  late int lowBonus = ((widget.settings['low_bonus'] as num?) ?? 1).toInt();
  late Set<int> months = Store.campaignMonths(widget.settings);
  late double mult = ((widget.settings['camp_mult'] as num?) ?? 1.5).toDouble();
  bool busy = false;

  @override
  void dispose() {
    bonus.dispose();
    penalty.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      final b = int.tryParse(bonus.text), p = int.tryParse(penalty.text);
      if (b == null || p == null) throw Exception('Tam sayı girin.');
      await widget.store.saveSettings(
        b,
        p,
        lowOn: lowOn,
        lowBonus: lowBonus,
        campaignMonths: months,
        campaignMultiplier: mult,
      );
      await widget.onSaved();
      if (mounted) notify(context, 'Ayarlar kaydedildi.');
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SilkPage(
    title: 'Ayarlar',
    subtitle: 'Yeni değerler yalnızca sonraki işlemlerde kullanılır.',
    children: [
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Admin kararı', style: sectionTitle),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: bonus,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Yağ onay bonusu',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: penalty,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Yağ değil cezası',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Az katılımlı mahalle bonusu', style: sectionTitle),
            const Text(
              'Son 30 günde teslim sayısı en düşük üçte birlik mahallelerden yapılan teslime eklenir. Küçük tutulması önerilir.',
              style: tiny,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Açık'),
              value: lowOn,
              onChanged: (v) => setState(() => lowOn = v),
            ),
            Row(
              children: [
                const Text('Bonus'),
                const Spacer(),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 1, label: Text('+1')),
                    ButtonSegment(value: 2, label: Text('+2')),
                    ButtonSegment(value: 3, label: Text('+3')),
                  ],
                  selected: {lowBonus},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => lowBonus = s.first),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Şu an: ${widget.low.isEmpty ? '—' : (widget.low.toList()..sort()).join(', ')}',
              style: tiny,
            ),
          ],
        ),
      ),
      SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mevsimsel kampanya', style: sectionTitle),
            const Text(
              'Öneri: 2025 ortalamasının %60’ının altındaki aylar (Ağustos, Eylül, Kasım, Aralık).',
              style: tiny,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < 12; i++)
                  FilterChip(
                    label: Text(widget.geo.months[i].substring(0, 3)),
                    selected: months.contains(i),
                    showCheckmark: false,
                    selectedColor: const Color(0xFFFFD7A8),
                    backgroundColor: const Color(0xB3FFFFFF),
                    side: const BorderSide(color: C.line),
                    onSelected: (v) =>
                        setState(() => v ? months.add(i) : months.remove(i)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Text('Teslim puanı çarpanı'),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 1.25, label: Text('×1,25')),
                  ButtonSegment(value: 1.5, label: Text('×1,5')),
                  ButtonSegment(value: 2, label: Text('×2')),
                ],
                selected: {mult},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => mult = s.first),
              ),
            ),
          ],
        ),
      ),
      GradientButton('Kaydet', busy: busy, onPressed: save),
      const SizedBox(height: 10),
      GhostButton('Çıkış yap', icon: Icons.logout, onPressed: widget.onLogout),
      const SizedBox(height: 14),
      Text('Mahalle ve yoğunluk verisi: ${widget.geo.source}', style: tiny),
    ],
  );
}

class ContainerEditor extends StatefulWidget {
  final Store store;
  final Geo geo;
  final DbRow? container;
  final LatLng? point;
  final int nextIndex;
  const ContainerEditor({
    super.key,
    required this.store,
    required this.geo,
    this.container,
    this.point,
    this.nextIndex = 0,
  });
  @override
  State<ContainerEditor> createState() => _ContainerEditorState();
}

class _ContainerEditorState extends State<ContainerEditor> {
  final form = GlobalKey<FormState>();
  late TextEditingController name, street, capacity, fill;
  bool active = true, busy = false;
  late LatLng selectedPoint;
  String? get mahalle => widget.geo.mahalleAt(selectedPoint);

  @override
  void initState() {
    super.initState();
    final c = widget.container;
    selectedPoint =
        widget.point ??
        LatLng((c!['lat'] as num).toDouble(), (c['lon'] as num).toDouble());
    name = TextEditingController(
      text:
          c?['name'] as String? ??
          'Konteynır ${String.fromCharCode(65 + widget.nextIndex % 26)}',
    );
    street = TextEditingController(text: c?['street'] as String?);
    capacity = TextEditingController(text: '${c?['capacity'] ?? 100}');
    fill = TextEditingController(text: '${c?['fill'] ?? 0}');
    active = c?['active'] != 0;
  }

  @override
  void dispose() {
    for (final c in [name, street, capacity, fill]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final m = mahalle;
    if (m == null) {
      notify(context, 'Konteynır çalışma alanı içinde olmalı.');
      return;
    }
    setState(() => busy = true);
    try {
      final c = widget.container;
      final row = <String, Object?>{
        'name': name.text.trim(),
        'neighborhood': m,
        'street': street.text.trim(),
        'capacity': double.parse(capacity.text.replaceAll(',', '.')),
        'fill': double.parse(fill.text.replaceAll(',', '.')),
        'active': active ? 1 : 0,
        'lat': selectedPoint.latitude,
        'lon': selectedPoint.longitude,
      };
      if (c != null) row['id'] = c['id'];
      await widget.store.saveContainer(row);
      if (mounted) {
        notify(context, '${row['name']} kaydedildi · $m Mah.');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) notify(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(TextEditingController c, String label, {bool numeric = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(labelText: label),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Bu alan gerekli';
            if (numeric) {
              final n = double.tryParse(v.replaceAll(',', '.'));
              if (n == null || !n.isFinite) return 'Geçerli bir sayı girin';
            }
            return null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      title: Text(
        widget.container == null ? 'Yeni konteynır' : 'Konteynırı düzenle',
      ),
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              height: 210,
              child: CollectionMap(
                geo: widget.geo,
                initialZoom: 15,
                containers: [
                  {
                    'id': -1,
                    'name': name.text.isEmpty ? 'Seçilen nokta' : name.text,
                    'lat': selectedPoint.latitude,
                    'lon': selectedPoint.longitude,
                    'capacity': 100,
                    'fill': 0,
                    'active': 1,
                  },
                ],
                onTap: busy
                    ? null
                    : (p) {
                        if (!widget.geo.inArea(p)) {
                          notify(
                            context,
                            'Çalışma alanı içinden bir nokta seçin.',
                          );
                          return;
                        }
                        setState(() => selectedPoint = p);
                      },
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Konumu değiştirmek için haritaya dokunun. Mahalle konumdan otomatik bulunur.',
              style: tiny,
            ),
          ),
          field(name, 'Konteynır adı'),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Mahalle · konumdan otomatik',
              fillColor: C.a4,
            ),
            child: Text(
              mahalle ?? 'Çalışma alanı dışında',
              style: const TextStyle(color: C.a1, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 12),
          field(street, 'Sokak / tarif'),
          Row(
            children: [
              Expanded(child: field(capacity, 'Kapasite (L)', numeric: true)),
              const SizedBox(width: 10),
              Expanded(child: field(fill, 'Doluluk (L)', numeric: true)),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aktif konteynır'),
            value: active,
            onChanged: busy ? null : (v) => setState(() => active = v),
          ),
          const SizedBox(height: 8),
          GradientButton(
            busy ? 'Kaydediliyor…' : 'Kaydet',
            busy: busy,
            onPressed: save,
          ),
        ],
      ),
    ),
  );
}
