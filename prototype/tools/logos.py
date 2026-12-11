"""aytos için 5 logo adayı üretir (prototype/logo/).

Kullanım:  python3 -I prototype/tools/logos.py
Her aday 1024×1024 uygulama ikonu olarak çizilir; Morning Bliss · Buz paleti.
"""
import json
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "prototype" / "logo"
OUT.mkdir(parents=True, exist_ok=True)

DEFS = """
<linearGradient id="blue" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2C5CCF"/><stop offset=".55" stop-color="#5F8AE2"/><stop offset="1" stop-color="#A8C5F5"/></linearGradient>
<linearGradient id="blueV" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7BA4F0"/><stop offset="1" stop-color="#2C5CCF"/></linearGradient>
<linearGradient id="peach" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFD7A8"/><stop offset=".55" stop-color="#F9B5A7"/><stop offset="1" stop-color="#C9B6F6"/></linearGradient>
<linearGradient id="ice" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FBFDFF"/><stop offset="1" stop-color="#D6E4FB"/></linearGradient>
<linearGradient id="night" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#1D2742"/><stop offset=".6" stop-color="#2B3F8F"/><stop offset="1" stop-color="#4A76DC"/></linearGradient>
<linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity=".95"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>
<linearGradient id="edge" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0"/><stop offset=".5" stop-color="#FFFFFF" stop-opacity=".95"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>
<radialGradient id="shine" cx=".35" cy=".3" r=".75"><stop offset="0" stop-color="#FFFFFF" stop-opacity=".9"/><stop offset=".5" stop-color="#FFFFFF" stop-opacity=".15"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient>
<filter id="soft" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="18"/></filter>
<filter id="drop" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="22" stdDeviation="26" flood-color="#1D2742" flood-opacity=".35"/></filter>
"""

def sparkle(x, y, r, color="#FFFFFF", op=1):
    q = r * .28
    return (f'<path d="M{x} {y-r} Q{x+q} {y-q} {x+r} {y} Q{x+q} {y+q} {x} {y+r} '
            f'Q{x-q} {y+q} {x-r} {y} Q{x-q} {y-q} {x} {y-r} Z" fill="{color}" opacity="{op}"/>')


DROP = "M512 150 C 512 150, 770 440, 770 612 A 258 258 0 0 1 254 612 C 254 440, 512 150, 512 150 Z"
BG = '<rect width="1024" height="1024" rx="230" fill="url(#{})"/>'


def svg(name, body, bg="ice"):
    s = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
         f"<defs>{DEFS}<clipPath id=\"sq\"><rect width=\"1024\" height=\"1024\" rx=\"230\"/></clipPath>"
         f"<clipPath id=\"dropclip\"><path d=\"{DROP}\"/></clipPath></defs>"
         f"{BG.format(bg)}<g clip-path=\"url(#sq)\">{body}</g></svg>")
    (OUT / f"{name}.svg").write_text(s, encoding="utf-8")


# 1 · İpek damla: mavi cam damlanın içinden şeftali ipek geçer
svg("1-ipek-damla", f"""
<path d="M-60 860 C 200 700, 420 980, 700 820 S 1000 640, 1100 700 L 1100 1100 L -60 1100 Z" fill="url(#blue)" opacity=".18"/>
<g filter="url(#drop)"><path d="{DROP}" fill="url(#blue)"/></g>
<g clip-path="url(#dropclip)">
  <path d="M180 700 C 330 560, 480 760, 620 600 S 820 470, 900 520 L 900 640 C 820 590, 700 760, 600 740 S 330 690, 180 820 Z" fill="url(#peach)"/>
  <path d="M180 700 C 330 560, 480 760, 620 600 S 820 470, 900 520" fill="none" stroke="#FFFFFF" stroke-opacity=".9" stroke-width="7"/>
  <path d="M200 560 C 340 440, 470 600, 600 480 S 800 380, 880 410 L 880 450 C 800 430, 690 560, 590 540 S 350 500, 200 610 Z" fill="#FFFFFF" opacity=".22"/>
  <ellipse cx="410" cy="470" rx="80" ry="150" transform="rotate(25 410 470)" fill="url(#shine)"/>
</g>
<path d="{DROP}" fill="none" stroke="#FFFFFF" stroke-opacity=".75" stroke-width="6"/>
{sparkle(800, 230, 56)}{sparkle(870, 330, 26, op=.8)}{sparkle(215, 330, 34, "#F9B5A7")}
""")

# 2 · Konum damlası: gece zemininde cam konum işaretçisi, içinde yağ damlası
PIN = "M512 140 C 690 140, 820 270, 820 440 C 820 640, 590 820, 512 900 C 434 820, 204 640, 204 440 C 204 270, 334 140, 512 140 Z"
svg("2-konum-damlasi", f"""
<path d="M-80 760 C 220 600, 460 900, 760 720 S 1040 560, 1120 600 L 1120 1120 L -80 1120 Z" fill="url(#blue)" opacity=".55"/>
<path d="M-80 860 C 240 720, 520 980, 820 830 S 1040 760, 1120 780 L 1120 1120 L -80 1120 Z" fill="url(#peach)" opacity=".9"/>
<path d="M-80 760 C 220 600, 460 900, 760 720 S 1040 560, 1120 600" fill="none" stroke="url(#edge)" stroke-width="6"/>
<g filter="url(#drop)"><path d="{PIN}" fill="#F6F9FF" opacity=".96"/></g>
<path d="M512 270 C 512 270, 650 420, 650 510 A 138 138 0 0 1 374 510 C 374 420, 512 270, 512 270 Z" fill="url(#peach)"/>
<ellipse cx="465" cy="470" rx="34" ry="62" transform="rotate(25 465 470)" fill="#FFFFFF" opacity=".75"/>
<path d="{PIN}" fill="url(#shine)" opacity=".5"/>
{sparkle(830, 200, 50)}{sparkle(190, 250, 30, "#FFD7A8")}{sparkle(890, 330, 20, op=.7)}
""", bg="night")

# 3 · Döngü: iki ipek kol (mavi ve şeftali) damlanın etrafında dönüyor
def arc(cx, cy, r, a0, a1):
    x0, y0 = cx + r * math.cos(math.radians(a0)), cy + r * math.sin(math.radians(a0))
    x1, y1 = cx + r * math.cos(math.radians(a1)), cy + r * math.sin(math.radians(a1))
    large = 1 if (a1 - a0) % 360 > 180 else 0
    return f"M{x0:.1f} {y0:.1f} A {r} {r} 0 {large} 1 {x1:.1f} {y1:.1f}", (x1, y1)

def head(x, y, ang, color):
    a = math.radians(ang)
    dx, dy, nx, ny = math.cos(a), math.sin(a), -math.sin(a), math.cos(a)
    pts = [(x + 95 * dx, y + 95 * dy),
           (x + 92 * nx - 15 * dx, y + 92 * ny - 15 * dy),
           (x - 92 * nx - 15 * dx, y - 92 * ny - 15 * dy)]
    return '<polygon points="{}" fill="{}"/>'.format(" ".join(f"{px:.1f},{py:.1f}" for px, py in pts), color)

a1, e1 = arc(512, 540, 300, 200, 330)
a2, e2 = arc(512, 540, 300, 20, 150)
svg("3-dongu", f"""
<circle cx="512" cy="540" r="380" fill="url(#blue)" opacity=".08"/>
<g filter="url(#drop)">
<path d="{a1}" fill="none" stroke="url(#blue)" stroke-width="96" stroke-linecap="round"/>
<path d="{a2}" fill="none" stroke="url(#peach)" stroke-width="96" stroke-linecap="round"/>
</g>
{head(*e1, 330 + 90, "#7BA4F0")}
{head(*e2, 150 + 90, "#E3AACB")}
{sparkle(820, 210, 44)}{sparkle(205, 820, 30, "#F9B5A7")}
<path d="{a1}" fill="none" stroke="#FFFFFF" stroke-opacity=".7" stroke-width="8"/>
<path d="{a2}" fill="none" stroke="#FFFFFF" stroke-opacity=".7" stroke-width="8"/>
<path d="M512 360 C 512 360, 620 480, 620 560 A 108 108 0 0 1 404 560 C 404 480, 512 360, 512 360 Z" fill="url(#blueV)"/>
<ellipse cx="478" cy="530" rx="26" ry="48" transform="rotate(25 478 530)" fill="#FFFFFF" opacity=".8"/>
""")

# 4 · Mahalle damlası: Sudenur Ceyhan'ın 24 mahalle sınırı damlanın içinde
data = json.loads((ROOT / "assets" / "yozgat.json").read_text(encoding="utf-8"))
lats = [p[0] for m in data["mahalleler"] for p in m["sinir"]]
lons = [p[1] for m in data["mahalleler"] for p in m["sinir"]]
k = math.cos(math.radians(39.82))
w, h = (max(lons) - min(lons)) * k, max(lats) - min(lats)
scale = 640 / max(w, h)
ox = 512 - w * scale / 2
oy = 600 - h * scale / 2
fills = {"cok": "#FFC79A", "orta": "#86ABF2", "az": "#C9DBF9"}
polys = []
for m in data["mahalleler"]:
    pts = " ".join(f"{ox + (lon - min(lons)) * k * scale:.1f},{oy + (max(lats) - lat) * scale:.1f}" for lat, lon in m["sinir"])
    polys.append(f'<polygon points="{pts}" fill="{fills[m["sinif"]]}" stroke="#FFFFFF" stroke-width="5" stroke-linejoin="round"/>')
svg("4-mahalle-damlasi", f"""
<g filter="url(#drop)"><path d="{DROP}" fill="#EAF1FD"/></g>
<g clip-path="url(#dropclip)">
  <rect width="1024" height="1024" fill="url(#blue)"/>
  <g transform="translate(512 610) scale(1.85) translate(-512 -600)">{''.join(polys)}</g>
  <ellipse cx="400" cy="430" rx="90" ry="170" transform="rotate(25 400 430)" fill="url(#shine)"/>
</g>
<path d="{DROP}" fill="none" stroke="url(#peach)" stroke-width="18"/>
<path d="{DROP}" fill="none" stroke="#FFFFFF" stroke-opacity=".8" stroke-width="5"/>
{sparkle(800, 240, 52, "#4A76DC")}{sparkle(860, 340, 24, "#F9B5A7")}
""")

# 5 · Harf: "a" harfinin karnı yağ damlası, sapı ipek şerit (seçilen logo)
WAVE5 = '<path d="M-60 180 C 220 40, 520 300, 820 140 S 1060 60, 1120 90 L 1120 -60 L -60 -60 Z" fill="url(#peach)" opacity=".55"/>'
GLYPH5 = f"""
<g filter="url(#drop)">
  <path d="M470 290 C 470 290, 690 520, 690 660 A 220 220 0 0 1 250 660 C 250 520, 470 290, 470 290 Z" fill="url(#blue)"/>
  <path d="M700 330 C 760 330, 790 380, 790 440 L 790 860 C 790 885, 770 900, 745 900 L 735 900 C 710 900, 690 885, 690 860 L 690 470 C 690 400, 650 340, 700 330 Z" fill="url(#peach)"/>
</g>
<circle cx="470" cy="670" r="92" fill="#F6F9FF"/>
<ellipse cx="400" cy="560" rx="40" ry="88" transform="rotate(25 400 560)" fill="#FFFFFF" opacity=".55"/>
<path d="M700 330 C 760 330, 790 380, 790 440 L 790 860" fill="none" stroke="#FFFFFF" stroke-opacity=".85" stroke-width="7"/>
{sparkle(250, 330, 46, "#4A76DC")}{sparkle(850, 230, 30, "#F9B5A7")}
"""
svg("5-a-harfi", WAVE5 + GLYPH5)

# Android uyarlanabilir ikon katmanları (108 dp tuval, 66 dp güvenli alan)
def raw(name, body, bg=True):
    head = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024"><defs>{DEFS}</defs>')
    rect = '<rect width="1024" height="1024" fill="url(#ice)"/>' if bg else ""
    (OUT / f"{name}.svg").write_text(head + rect + body + "</svg>", encoding="utf-8")

raw("5-a-harfi-arka", WAVE5.replace('opacity=".55"', 'opacity=".75"'))
raw("5-a-harfi-on", f'<g transform="translate(512 512) scale(.6) translate(-520 -590)">{GLYPH5}</g>', bg=False)

print("Yazıldı:", ", ".join(sorted(p.name for p in OUT.glob("*.svg"))))
