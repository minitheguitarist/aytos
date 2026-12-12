"""docs/tanitim/slaytlar/*.html + deck.css'ten tek başına açılan sunum sayfası üretir.

Kullanım:  python3 -I prototype/tools/build_deck.py
Çıktı: docs/tanitim/index.html (tarayıcıda açılır; ← → ile gezilir, N notlar,
yazdırınca her slayt bir sayfa olur → PDF olarak kaydedilebilir).
Slaytların düzenlenebilir aslı Claude'daki "aytos tanıtım sunumu" belgesidir.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
D = ROOT / "docs" / "tanitim"
deck = json.loads((D / "deck.json").read_text(encoding="utf-8"))
css = (D / "deck.css").read_text(encoding="utf-8")
slides = "\n".join(
    (D / "slaytlar" / f"{sid}.html").read_text(encoding="utf-8") for sid in deck["order"]
)
fonts = "".join(
    f'<link rel="stylesheet" href="{f["href"]}">' for f in deck["faces"].values() if "href" in f
)

PAGE = f"""<!doctype html>
<!-- Otomatik üretildi: prototype/tools/build_deck.py. Slaytları docs/tanitim/slaytlar altında düzenleyin. -->
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{deck["title"]}</title>
<link rel="preconnect" href="https://fonts.googleapis.com">{fonts}
<style>
/* ---- Sunum kabuğu ---- */
html, body {{ margin: 0; height: 100%; background: #0F1530; overflow: hidden; }}
#stage {{ position: absolute; left: 50%; top: 50%; width: 1920px; height: 1080px; transform-origin: 0 0; }}
#stage > section {{ position: absolute; inset: 0; width: 1920px; height: 1080px; box-sizing: border-box; overflow: hidden; display: none; }}
#stage > section.on {{ display: block; }}
section > aside {{ display: none; }}
#hud {{ position: fixed; right: 18px; bottom: 14px; display: flex; gap: 8px; align-items: center; font: 600 13px/1 system-ui, sans-serif; color: #C9D6F2; z-index: 10; opacity: .75; }}
#hud button {{ border: 0; border-radius: 10px; padding: 8px 12px; background: rgba(255,255,255,.12); color: #fff; font: inherit; cursor: pointer; }}
#notes {{ position: fixed; left: 18px; right: 18px; bottom: 56px; max-height: 30vh; overflow: auto; background: rgba(15,21,48,.92); color: #E6ECFA; border-radius: 16px; padding: 16px 20px; font: 15px/1.5 system-ui, sans-serif; display: none; z-index: 10; }}
#notes.on {{ display: block; }}
@media print {{
  @page {{ size: 1920px 1080px; margin: 0; }}
  html, body {{ overflow: visible; height: auto; background: none; }}
  #hud, #notes {{ display: none !important; }}
  #stage {{ position: static; transform: none !important; width: 1920px; height: auto; }}
  #stage > section {{ position: relative; display: block !important; page-break-after: always; break-after: page; }}
  #stage * {{ animation: none !important; }}
}}
/* ---- Slayt stilleri (deck.css) ---- */
{css}
</style>
</head>
<body>
<div id="stage">
{slides}
</div>
<div id="notes"></div>
<div id="hud"><button id="prev" aria-label="Önceki slayt">←</button><span id="count"></span><button id="next" aria-label="Sonraki slayt">→</button><button id="nbtn">Notlar</button><button id="pbtn">PDF</button></div>
<script>
const stage = document.getElementById('stage');
const slides = [...stage.children];
let i = Math.max(0, Math.min(slides.length - 1, (parseInt(location.hash.slice(1)) || 1) - 1));
function fit() {{
  const k = Math.min(innerWidth / 1920, innerHeight / 1080);
  stage.style.transform = `scale(${{k}}) translate(-50%, -50%)`;
}}
function show(n) {{
  i = (n + slides.length) % slides.length;
  slides.forEach((s, j) => s.classList.toggle('on', j === i));
  // Giriş animasyonlarını yeniden oynat
  const s = slides[i]; const c = s.cloneNode(true); s.replaceWith(c); slides[i] = c;
  document.getElementById('count').textContent = `${{i + 1}} / ${{slides.length}}`;
  document.getElementById('notes').textContent = c.querySelector('aside')?.textContent || '';
  history.replaceState(null, '', '#' + (i + 1));
}}
addEventListener('resize', fit);
addEventListener('keydown', e => {{
  if (['ArrowRight', 'PageDown', ' ', 'Enter'].includes(e.key)) show(i + 1);
  else if (['ArrowLeft', 'PageUp', 'Backspace'].includes(e.key)) show(i - 1);
  else if (e.key === 'Home') show(0);
  else if (e.key === 'End') show(slides.length - 1);
  else if (e.key.toLowerCase() === 'n') document.getElementById('notes').classList.toggle('on');
  else if (e.key.toLowerCase() === 'f') document.documentElement.requestFullscreen?.();
}});
stage.addEventListener('click', e => {{ if (!e.target.closest('a')) show(e.clientX > innerWidth / 2 ? i + 1 : i - 1); }});
document.getElementById('prev').onclick = () => show(i - 1);
document.getElementById('next').onclick = () => show(i + 1);
document.getElementById('nbtn').onclick = () => document.getElementById('notes').classList.toggle('on');
document.getElementById('pbtn').onclick = () => print();
fit(); show(i);
</script>
</body>
</html>
"""
(D / "index.html").write_text(PAGE, encoding="utf-8")
print(f"docs/tanitim/index.html yazıldı · {len(deck['order'])} slayt")
