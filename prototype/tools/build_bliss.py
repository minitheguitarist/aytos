"""index.html'den Morning Bliss temalı morning-bliss.html üretir.

index.html değiştirilmez. Uygulama mantığı aynen kopyalanır; yalnızca stil,
ipek şerit animasyonları ve birkaç görsel ayrıntı eklenir.

Kullanım:
    python3 -I prototype/tools/build_bliss.py
"""
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
src = (ROOT / "index.html").read_text(encoding="utf-8")
css = (HERE / "bliss.css").read_text(encoding="utf-8")

SILK_JS = r"""
// ---------- Morning Bliss: ipek şeritler ----------
const cssv = n => getComputedStyle($('app')).getPropertyValue(n).trim();
const MOOD_KEY = 'aytos-mood';
let SILK_N = 0;
// Her şerit iki biçim arasında yavaşça dalgalanır (aynı komut dizisi: morph için şart)
const RIB = {
  a: ['M-60 214 C 50 120, 150 300, 260 176 S 380 60, 460 118 L 460 196 C 380 142, 330 262, 250 258 S 60 226, -60 290 Z',
      'M-60 190 C 70 150, 150 262, 262 196 S 372 88, 460 96 L 460 172 C 372 162, 330 276, 252 268 S 70 252, -60 262 Z'],
  b: ['M-60 118 C 80 50, 190 210, 290 108 S 400 30, 460 58 L 460 92 C 400 76, 330 166, 276 156 S 96 106, -60 164 Z',
      'M-60 146 C 90 84, 176 186, 286 132 S 396 54, 460 44 L 460 84 C 392 98, 326 178, 272 170 S 104 134, -60 182 Z'],
  c: ['M318 26 C 372 30, 392 116, 346 170 C 312 210, 270 160, 284 116 C 294 82, 270 24, 318 26 Z',
      'M312 34 C 368 24, 398 104, 356 160 C 322 204, 276 168, 286 124 C 294 88, 262 42, 312 34 Z'],
  d: ['M-60 40 C 40 10, 120 90, 210 60 S 330 -10, 460 20 L 460 -40 L -60 -40 Z',
      'M-60 64 C 50 22, 140 104, 220 52 S 340 2, 460 44 L 460 -40 L -60 -40 Z'],
};
function silk(kind = 'hero') {
  const u = 'silk' + (++SILK_N);
  const anim = (k, dur) => `<animate attributeName="d" dur="${dur}s" repeatCount="indefinite" values="${RIB[k][0]};${RIB[k][1]};${RIB[k][0]}" calcMode="spline" keyTimes="0;.5;1" keySplines=".45 0 .55 1;.45 0 .55 1"/>`;
  const bg = kind === 'mini' || kind === 'page' ? '' : `<rect x="-40" y="-40" width="480" height="380" style="fill:var(--bg)"/>`;
  const drop = kind === 'hero' || kind === 'login' || kind === 'page';
  return `<svg class="silk" viewBox="0 0 400 300" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs>
    <linearGradient id="${u}a" x1="0" y1="0" x2="1" y2="1"><stop offset="0" style="stop-color:var(--s3)"/><stop offset=".5" style="stop-color:var(--s1)"/><stop offset="1" style="stop-color:var(--s2)"/></linearGradient>
    <linearGradient id="${u}b" x1="0" y1="1" x2="1" y2="0"><stop offset="0" style="stop-color:var(--s4);stop-opacity:.85"/><stop offset=".6" style="stop-color:var(--s6);stop-opacity:.7"/><stop offset="1" style="stop-color:var(--s5);stop-opacity:.95"/></linearGradient>
    <linearGradient id="${u}c" x1="0" y1="0" x2="0" y2="1"><stop offset="0" style="stop-color:#fff;stop-opacity:.95"/><stop offset="1" style="stop-color:var(--s2);stop-opacity:.55"/></linearGradient>
    <linearGradient id="${u}h" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff" stop-opacity=".95"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
    <linearGradient id="${u}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" style="stop-color:var(--s4);stop-opacity:0"/><stop offset=".7" style="stop-color:var(--s4);stop-opacity:.35"/><stop offset="1" style="stop-color:var(--s4);stop-opacity:.6"/></linearGradient>
    <radialGradient id="${u}r" cx=".35" cy=".3" r=".7"><stop offset="0" stop-color="#fff" stop-opacity=".95"/><stop offset=".6" style="stop-color:var(--s6);stop-opacity:.55"/><stop offset="1" style="stop-color:var(--s4);stop-opacity:.75"/></radialGradient>
    <filter id="${u}f" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="8"/></filter>
  </defs>${bg}
  <g class="drift2"><path fill="url(#${u}a)" filter="url(#${u}f)" opacity=".9">${anim('d', 16)}</path></g>
  <g class="drift1"><path fill="url(#${u}a)">${anim('a', 14)}</path><path fill="url(#${u}s)">${anim('a', 14)}</path><path fill="none" stroke="url(#${u}h)" stroke-width="1.6">${anim('a', 14)}</path></g>
  <g class="drift3"><path fill="url(#${u}b)" opacity=".85">${anim('b', 11)}</path><path class="gloss" fill="none" stroke="url(#${u}h)" stroke-width="2.2">${anim('b', 11)}</path></g>
  ${drop ? `<g class="drift3"><path fill="url(#${u}r)" opacity=".9">${anim('c', 9)}</path><path fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="1.4">${anim('c', 9)}</path></g>` : ''}
  </svg>`;
}
function countUp(el) {
  if (!el) return;
  const target = parseInt(el.textContent.replace(/[^0-9-]/g, ''), 10) || 0, t0 = performance.now();
  const step = now => { const k = Math.min(1, (now - t0) / 900); el.textContent = '+' + Math.round(target * (1 - Math.pow(1 - k, 3))); if (k < 1) requestAnimationFrame(step); };
  requestAnimationFrame(step);
}
function initBliss() {
  const mood = localStorage.getItem(MOOD_KEY) || 'buz';
  $('app').dataset.mood = mood; document.body.dataset.mood = mood;
  document.querySelectorAll('[data-a=mood]').forEach(b => b.classList.toggle('on', b.dataset.m === mood));
  document.querySelectorAll('[data-silk]').forEach(el => { el.innerHTML = silk(el.dataset.silk); });
}
initBliss();
"""

PANEL_MOOD = """    <div class="pcard">
      <h3>Ruh hâli</h3>
      <div class="prow">
        <button class="pbtn" data-a="mood" data-m="buz">Buz · mavi</button>
        <button class="pbtn" data-a="mood" data-m="safak">Şafak · pembe</button>
      </div>
    </div>
"""

def sub(text, old, new, count=1):
    n = text.count(old)
    if n < count:
        raise SystemExit(f"Bulunamadı ({n}/{count}): {old[:70]!r}")
    return text.replace(old, new)

out = src
out = re.sub(r"<style>.*?</style>", lambda _: "<style>\n" + css + "</style>", out, count=1, flags=re.S)
out = sub(out, "<title>aytos · Yeni arayüz prototipi</title>",
          '<title>aytos · Morning Bliss</title>\n<link rel="preconnect" href="https://fonts.googleapis.com">\n'
          '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Manrope:wght@500;600;700;800&display=swap">')
out = sub(out, "<body>", '<body data-mood="buz">\n<div class="pagesilk" data-silk="page"></div>')
out = sub(out, "<h1>aytos · yeni arayüz prototipi</h1>", "<h1>aytos · Morning Bliss</h1>")
out = sub(out, "<p>Harita verisiyle gelen özelliklerin çalışan taslağı.",
          '<p>Aynı prototipin ipek şeritli, cam yüzeyli tema denemesi. Varsayılan tasarım: <a href="index.html">index.html</a>.')
out = sub(out, """    <div class="pcard">
      <h3>Simülasyon</h3>""", PANEL_MOOD + """    <div class="pcard">
      <h3>Simülasyon</h3>""")
out = sub(out, '<section class="view on" id="v-login">\n      <div class="login">',
          '<section class="view on" id="v-login"><div class="silkbg" data-silk="login"></div>\n      <div class="login"><div class="hero"></div>')
out = sub(out, '<section class="view" id="v-user">', '<section class="view" id="v-user"><div class="silkbg" data-silk="hero"></div>')
out = sub(out, '<section class="view" id="v-admin">', '<section class="view" id="v-admin"><div class="silkbg" data-silk="hero"></div>')

# Harita renkleri temadan gelir
out = sub(out, "color: '#4f6b5c'", "color: cssv('--line-strong')")
out = sub(out, "const col = { az: '#f4cf5d', orta: '#ee8a2c', cok: '#c2391b' };",
          "const col = { az: cssv('--d-az'), orta: cssv('--d-orta'), cok: cssv('--d-cok') };")
out = sub(out, "ui.route.real ? '#0f5c3d' : '#8a948e'", "ui.route.real ? cssv('--a1') : cssv('--ink3')")
out = sub(out, "color: '#16201b'", "color: cssv('--ink')")
out = sub(out, "color: '#1f8a5b'", "color: cssv('--a1')")

# Vurgu kartları: degrade + ipek
out = sub(out, '<div class="card" style="background:var(--g700);color:#fff">',
          '<div class="card hero"><div class="silkmini">${silk(\'mini\')}</div>')
out = sub(out, '<div class="card" style="background:linear-gradient(135deg,var(--g700),var(--g500));color:#fff">',
          '<div class="card hero"><div class="silkmini">${silk(\'mini\')}</div>')
# Başarı ekranı: ipek girdap + sayaç
out = sub(out, '<div class="full"><div class="content success" style="padding-top:110px">',
          '<div class="full"><div class="silkbg swirl">${silk(\'hero\')}</div><div class="content success" style="padding-top:110px">')
out = sub(out, "    ui.route = null; ui.started = false; ui.session = null;\n  } catch (e)",
          "    ui.route = null; ui.started = false; ui.session = null;\n    countUp(document.querySelector('.success .pts'));\n  } catch (e)")
# QR ekranı: gece ipeği
out = sub(out, '<div class="full dark"><header>',
          '<div class="full dark"><div class="silkbg" style="opacity:.22">${silk(\'band\')}</div><header>')
# Sekme geçişinde içerik süzülerek gelir
out = sub(out, "function showTab(view, t) { for (const x of $(view).querySelectorAll('.tabview')) x.classList.toggle('on', x.dataset.tab === t); }",
          "function showTab(view, t) {\n  for (const x of $(view).querySelectorAll('.tabview')) {\n    x.classList.toggle('on', x.dataset.tab === t);\n"
          "    if (x.dataset.tab === t && x.classList.contains('scroll')) { x.classList.remove('enter'); void x.offsetWidth; x.classList.add('enter'); x.scrollTop = 0; }\n  }\n}")
# Ruh hâli seçimi
out = sub(out, "  go: d => WP[+d.i].go(),", "  go: d => WP[+d.i].go(),\n  mood: d => { localStorage.setItem(MOOD_KEY, d.m); location.reload(); },")
out = sub(out, "\nload();\ninitPanel();", SILK_JS + "\nload();\ninitPanel();")

header = "<!-- Otomatik üretildi: prototype/tools/build_bliss.py (kaynak: index.html + tools/bliss.css). Elle düzenlemeyin. -->\n"
out = sub(out, "<!doctype html>\n", "<!doctype html>\n" + header)  # doctype en başta kalmalı
(ROOT / "morning-bliss.html").write_text(out, encoding="utf-8")
print("morning-bliss.html yazıldı,", len(out), "karakter")
