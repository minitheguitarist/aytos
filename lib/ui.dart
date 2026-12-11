import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';

/// Morning Bliss · Buz paleti (prototype/morning-bliss.html ile aynı değerler).
abstract final class C {
  static const ink = Color(0xFF1D2742);
  static const ink2 = Color(0xFF5A6684);
  static const ink3 = Color(0xFF97A3BD);
  static const bg = Color(0xFFEDF2FB);
  static const bg2 = Color(0xFFF8FBFF);
  static const surface = Color(0xF2FFFFFF); // %95 beyaz: bulanıklıksız "cam"
  static const line = Color(0x29708CC8);
  static const a1 = Color(0xFF4A76DC);
  static const a2 = Color(0xFF7AA3EF);
  static const a3 = Color(0xFFB9D1F6);
  static const a4 = Color(0xFFE4EDFC);
  static const oilInk = Color(0xFF6B3B1A);
  static const danger = Color(0xFFD2486A);
  static const dangerSoft = Color(0xFFFDE6EE);
  static const warn = Color(0xFFC0731C);
  static const warnSoft = Color(0xFFFFF0E0);
  static const dAz = Color(0xFFC4DBF8);
  static const dOrta = Color(0xFF7EA4EE);
  static const dCok = Color(0xFF4D55CF);
  static Color density(String sinif) => switch (sinif) {
    'cok' => dCok,
    'orta' => dOrta,
    _ => dAz,
  };
}

const kGrad = LinearGradient(
  colors: [Color(0xFF3F6CD8), Color(0xFF6F99EC), Color(0xFF9FC2F5)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const kOilGrad = LinearGradient(
  colors: [Color(0xFFFFD7A8), Color(0xFFF9B5A7), Color(0xFFC9B6F6)],
);
const kWarnGrad = LinearGradient(
  colors: [Color(0xFFFFCF8F), Color(0xFFF08A5A)],
);
const kDangerGrad = LinearGradient(
  colors: [Color(0xFFF6A0B8), Color(0xFFD2486A)],
);
const kShadow = [
  BoxShadow(color: Color(0x1F3C468C), blurRadius: 24, offset: Offset(0, 10)),
];

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.a1,
      surface: C.bg,
    ).copyWith(primary: C.a1, onSurface: C.ink),
    scaffoldBackgroundColor: C.bg,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: C.line, width: 1.5),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xD9FFFFFF),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: C.a2, width: 2),
      ),
      labelStyle: const TextStyle(color: C.ink2, fontWeight: FontWeight.w600),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xE61E203C),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? C.a1 : C.a3,
      ),
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
  );
}

/// Kullanıcı "hareketi azalt" seçtiyse animasyonlar kısalır/kapanır.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

// ---------------------------------------------------------------- İpek şerit

/// Şeritler iki biçim arasında yavaşça dalgalanır. Yollar 400×300 tasarım
/// alanında tanımlıdır ve ekranı "slice" mantığıyla kaplar.
class _Shape {
  final List<(String, List<double>)> a, b;
  const _Shape(this.a, this.b);
}

const _ribbonA = _Shape(
  [
    ('M', [-60, 214]),
    ('C', [50, 120, 150, 300, 260, 176]),
    ('S', [380, 60, 460, 118]),
    ('L', [460, 196]),
    ('C', [380, 142, 330, 262, 250, 258]),
    ('S', [60, 226, -60, 290]),
  ],
  [
    ('M', [-60, 190]),
    ('C', [70, 150, 150, 262, 262, 196]),
    ('S', [372, 88, 460, 96]),
    ('L', [460, 172]),
    ('C', [372, 162, 330, 276, 252, 268]),
    ('S', [70, 252, -60, 262]),
  ],
);
const _ribbonB = _Shape(
  [
    ('M', [-60, 118]),
    ('C', [80, 50, 190, 210, 290, 108]),
    ('S', [400, 30, 460, 58]),
    ('L', [460, 92]),
    ('C', [400, 76, 330, 166, 276, 156]),
    ('S', [96, 106, -60, 164]),
  ],
  [
    ('M', [-60, 146]),
    ('C', [90, 84, 176, 186, 286, 132]),
    ('S', [396, 54, 460, 44]),
    ('L', [460, 84]),
    ('C', [392, 98, 326, 178, 272, 170]),
    ('S', [104, 134, -60, 182]),
  ],
);
const _drop = _Shape(
  [
    ('M', [318, 26]),
    ('C', [372, 30, 392, 116, 346, 170]),
    ('C', [312, 210, 270, 160, 284, 116]),
    ('C', [294, 82, 270, 24, 318, 26]),
  ],
  [
    ('M', [312, 34]),
    ('C', [368, 24, 398, 104, 356, 160]),
    ('C', [322, 204, 276, 168, 286, 124]),
    ('C', [294, 88, 262, 42, 312, 34]),
  ],
);

Path _build(_Shape s, double t, Offset o, double k) {
  final path = Path();
  Offset p(double x, double y) => Offset(o.dx + x * k, o.dy + y * k);
  var cur = Offset.zero, ctrl = Offset.zero;
  for (var i = 0; i < s.a.length; i++) {
    final (op, va) = s.a[i];
    final vb = s.b[i].$2;
    final v = [
      for (var j = 0; j < va.length; j++) lerpDouble(va[j], vb[j], t)!,
    ];
    switch (op) {
      case 'M':
        cur = Offset(v[0], v[1]);
        path.moveTo(p(v[0], v[1]).dx, p(v[0], v[1]).dy);
      case 'L':
        cur = Offset(v[0], v[1]);
        path.lineTo(p(v[0], v[1]).dx, p(v[0], v[1]).dy);
      case 'C':
        final c1 = p(v[0], v[1]), c2 = p(v[2], v[3]), e = p(v[4], v[5]);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, e.dx, e.dy);
        ctrl = Offset(v[2], v[3]);
        cur = Offset(v[4], v[5]);
      case 'S':
        final r = Offset(2 * cur.dx - ctrl.dx, 2 * cur.dy - ctrl.dy);
        final c1 = p(r.dx, r.dy), c2 = p(v[0], v[1]), e = p(v[2], v[3]);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, e.dx, e.dy);
        ctrl = Offset(v[0], v[1]);
        cur = Offset(v[2], v[3]);
    }
  }
  return path..close();
}

class SilkPainter extends CustomPainter {
  final Animation<double> t;
  final bool drop;
  SilkPainter(this.t, {this.drop = true}) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 400 > size.height / 300
        ? size.width / 400
        : size.height / 300;
    final o = Offset((size.width - 400 * k) / 2, (size.height - 300 * k) / 2);
    final v = Curves.easeInOut.transform(t.value);
    final rect = Offset.zero & size;
    final a = _build(_ribbonA, v, o, k);
    final b = _build(_ribbonB, 1 - v, o, k);
    canvas.drawPath(
      a,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF6F9FF), Color(0xFFA8C5F5), Color(0xFF4F7FE0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
    canvas.drawPath(
      a,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x002C5CCF), Color(0x592C5CCF), Color(0x992C5CCF)],
          stops: [0, .7, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(rect),
    );
    final gloss = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xCCFFFFFF);
    canvas.drawPath(a, gloss);
    canvas.drawPath(
      b,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xD92C5CCF), Color(0xB37BA4F0), Color(0xF2DCE9FD)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(rect),
    );
    canvas.drawPath(b, gloss..strokeWidth = 2);
    if (drop) {
      final d = _build(_drop, v, o, k);
      final bounds = d.getBounds();
      canvas.drawPath(
        d,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.3, -.4),
            radius: .9,
            colors: [Color(0xF2FFFFFF), Color(0x8C7BA4F0), Color(0xBF2C5CCF)],
            stops: [0, .6, 1],
          ).createShader(bounds),
      );
      canvas.drawPath(d, gloss..strokeWidth = 1.4);
    }
  }

  @override
  bool shouldRepaint(SilkPainter old) => old.drop != drop;
}

/// Yavaş dalgalanan ipek şerit arka planı. Kendi RepaintBoundary'si içinde
/// çizildiği için animasyon ekranın geri kalanını yeniden çizdirmez; sekme
/// görünmezken (TickerMode) ve "hareketi azalt" açıkken durur.
class SilkBackground extends StatefulWidget {
  final bool drop, fadeBottom;
  const SilkBackground({super.key, this.drop = true, this.fadeBottom = true});
  @override
  State<SilkBackground> createState() => _SilkBackgroundState();
}

class _SilkBackgroundState extends State<SilkBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      c.stop();
      c.value = .5;
    } else if (!c.isAnimating) {
      c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: SilkPainter(c, drop: widget.drop)),
          if (widget.fadeBottom)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [.55, 1],
                  colors: [Color(0x00EDF2FB), C.bg],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Üstte ipek şeritli, kaydırılabilir sayfa iskeleti.
class SilkPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  const SilkPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.onRefresh,
  });
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final list = ListView(
      padding: EdgeInsets.fromLTRB(18, top + 34, 18, 110),
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -.8,
          ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 16),
            child: Text(
              subtitle!,
              style: const TextStyle(color: C.ink2, fontSize: 13.5),
            ),
          )
        else
          const SizedBox(height: 16),
        ...children,
      ],
    );
    return Stack(
      children: [
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 300,
          child: SilkBackground(),
        ),
        onRefresh == null
            ? list
            : RefreshIndicator(onRefresh: onRefresh!, child: list),
      ],
    );
  }
}

// ---------------------------------------------------------------- Bileşenler

class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy, oil, compact;
  const GradientButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.busy = false,
    this.oil = false,
    this.compact = false,
  });
  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final fg = oil ? C.oilInk : Colors.white;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1 : .6,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: oil ? kOilGrad : kGrad,
          borderRadius: BorderRadius.circular(compact ? 13 : 18),
          boxShadow: enabled
              ? const [
                  BoxShadow(
                    color: Color(0x404A76DC),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(compact ? 13 : 18),
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: compact ? 10 : 15,
                horizontal: 16,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: fg,
                      ),
                    )
                  else if (icon != null)
                    Icon(icon, size: 19, color: fg),
                  if (busy || icon != null) const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: fg,
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 13 : 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color color;
  final Color background;
  const GhostButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.color = C.ink,
    this.background = const Color(0xCCFFFFFF),
  });
  @override
  Widget build(BuildContext context) => Material(
    color: background,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: C.line),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final bool hero;
  final Color? color;
  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.hero = false,
    this.color,
  });
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: hero ? null : (color ?? C.surface),
      gradient: hero ? kGrad : null,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: hero ? const Color(0x66FFFFFF) : Colors.white),
      boxShadow: kShadow,
    ),
    clipBehavior: Clip.antiAlias,
    child: hero
        ? Stack(
            children: [
              const Positioned.fill(
                child: Opacity(
                  opacity: .35,
                  child: SilkBackground(drop: false, fadeBottom: false),
                ),
              ),
              Padding(
                padding: padding,
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: Colors.white),
                  child: child,
                ),
              ),
            ],
          )
        : Padding(padding: padding, child: child),
  );
}

enum TagKind { plain, blue, oil, warn, danger }

class Tag extends StatelessWidget {
  final String text;
  final TagKind kind;
  final Widget? leading;
  const Tag(this.text, {super.key, this.kind = TagKind.plain, this.leading});
  @override
  Widget build(BuildContext context) {
    final (bg, fg, grad) = switch (kind) {
      TagKind.blue => (C.a4, C.a1, null),
      TagKind.oil => (null, C.oilInk, kOilGrad),
      TagKind.warn => (C.warnSoft, C.warn, null),
      TagKind.danger => (C.dangerSoft, C.danger, null),
      TagKind.plain => (const Color(0xB3FFFFFF), C.ink2, null),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        gradient: grad,
        borderRadius: BorderRadius.circular(99),
        border: kind == TagKind.plain ? Border.all(color: C.line) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 4)],
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Dot extends StatelessWidget {
  final Color color;
  const Dot(this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    height: 9,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Degrade ilerleme çubuğu; ilk çizimde dolarak açılır.
class GradientBar extends StatelessWidget {
  final double value;
  final Gradient gradient;
  const GradientBar(this.value, {super.key, this.gradient = kGrad});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      height: 8,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0x1F788CBE))),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
            duration: reduceMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => FractionallySizedBox(
              widthFactor: v,
              heightFactor: 1,
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 2025 aylık toplama grafiği; kampanya ayları şeftali, bu ay çerçeveli.
class MonthChart extends StatelessWidget {
  final List<int> values;
  final List<String> labels;
  final Set<int> highlight;
  final int? current;
  const MonthChart({
    super.key,
    required this.values,
    required this.labels,
    required this.highlight,
    this.current,
  });
  @override
  Widget build(BuildContext context) {
    final max = values.reduce((a, b) => a > b ? a : b).toDouble();
    return SizedBox(
      height: 124,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: values[i] / max * 96),
                      duration: reduceMotion(context)
                          ? Duration.zero
                          : Duration(milliseconds: 600 + i * 30),
                      curve: Curves.easeOutCubic,
                      builder: (_, h, _) => Container(
                        height: h,
                        decoration: BoxDecoration(
                          gradient: highlight.contains(i)
                              ? kOilGrad
                              : const LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [C.a3, C.a4],
                                ),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8),
                            bottom: Radius.circular(3),
                          ),
                          border: i == current
                              ? Border.all(color: C.a1, width: 2)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      labels[i].substring(0, 3),
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: C.ink3,
                        fontWeight: FontWeight.w600,
                      ),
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

/// Sayarak artan puan.
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  const CountUp(this.value, {super.key, required this.style});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => ShaderMask(
      shaderCallback: kGrad.createShader,
      child: Text('+${v.round()}', style: style.copyWith(color: Colors.white)),
    ),
  );
}

/// Ekranın üstünde yüzen, sıvı göstergeli alt menü.
class FloatingNav extends StatelessWidget {
  final List<(IconData, String, int)> items; // ikon, etiket, rozet
  final int index;
  final ValueChanged<int> onTap;
  const FloatingNav({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: Container(
      height: 64,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white),
        boxShadow: const [
          BoxShadow(
            color: Color(0x333C468C),
            blurRadius: 30,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                label: items[i].$2,
                child: InkResponse(
                  onTap: () => onTap(i),
                  radius: 32,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedContainer(
                            duration: reduceMotion(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 350),
                            curve: Curves.easeOutBack,
                            width: 46,
                            height: 28,
                            decoration: BoxDecoration(
                              gradient: i == index ? kGrad : null,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              items[i].$1,
                              size: 20,
                              color: i == index ? Colors.white : C.ink3,
                            ),
                          ),
                          if (items[i].$3 > 0)
                            Positioned(
                              right: -6,
                              top: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: C.danger,
                                  borderRadius: BorderRadius.circular(9),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  '${items[i].$3}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: i == index ? C.a1 : C.ink3,
                        ),
                      ),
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

/// Sekmeler arası geçiş: görünmeyen sekmeler bellekte kalır (IndexedStack)
/// ama animasyonları durur (TickerMode); harita yeniden kurulmaz.
class TabStack extends StatelessWidget {
  final int index;
  final List<Widget> children;
  const TabStack({super.key, required this.index, required this.children});
  @override
  Widget build(BuildContext context) => IndexedStack(
    index: index,
    children: [
      for (var i = 0; i < children.length; i++)
        TickerMode(enabled: i == index, child: children[i]),
    ],
  );
}

class KV extends StatelessWidget {
  final String k;
  final String v;
  final Color? color;
  final bool bold;
  const KV(this.k, this.v, {super.key, this.color, this.bold = false});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            k,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontSize: bold ? 16 : 13.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    ),
  );
}

const sectionTitle = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);
const muted = TextStyle(color: C.ink2);
const tiny = TextStyle(fontSize: 11.5, color: C.ink3);
