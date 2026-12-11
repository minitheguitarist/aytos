"""Seçilen logodan (5 · "a" harfi) Android ve uygulama içi ikonları üretir.

Kullanım:  python3 -I prototype/tools/app_icon.py
Gerekli: ImageMagick (librsvg ile). Önce prototype/tools/logos.py çalıştırılmalı.
"""
import pathlib
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[2]
LOGO = ROOT / "prototype" / "logo"
RES = ROOT / "android" / "app" / "src" / "main" / "res"
DENSITY = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def render(svg, out, size):
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["magick", "-background", "none", "-density", "300", str(svg),
         "-resize", f"{size}x{size}", "-strip", str(out)],
        check=True,
    )


for name, k in DENSITY.items():
    folder = RES / f"mipmap-{name}"
    # Eski launcher'lar için tam ikon (48 dp), yuvarlak köşeli kare.
    render(LOGO / "5-a-harfi.svg", folder / "ic_launcher.png", round(48 * k))
    # Android 8+ uyarlanabilir ikon katmanları (108 dp).
    render(LOGO / "5-a-harfi-arka.svg", folder / "ic_launcher_background.png", round(108 * k))
    render(LOGO / "5-a-harfi-on.svg", folder / "ic_launcher_foreground.png", round(108 * k))

anydpi = RES / "mipmap-anydpi-v26"
anydpi.mkdir(exist_ok=True)
(anydpi / "ic_launcher.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
    '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
    '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    '    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>\n'
    '</adaptive-icon>\n',
    encoding="utf-8",
)

# Uygulama içi logo (giriş ekranı)
render(LOGO / "5-a-harfi.svg", ROOT / "assets" / "logo.png", 384)
print("İkonlar yazıldı.")
