"""NCZ'den çıkarılmış tematik katmanları aytos prototipi için WGS84 veri paketine çevirir.

Kullanım:
    python3 -I prototype/tools/ncz_to_app.py <tematik_katmanlar.geojson> <mahalle_yogunluk.csv> <çıktı.js>

Girdi koordinatları Netcad dosyasındaki projeksiyonlu değerlerdir. aytos'un demo
noktalarıyla tutarlılık kontrolüne göre TM36 (3°, merkez meridyen 36°D, EPSG:5256)
kabul edilmiştir; haritayı hazırlayan kişiyle teyit edilmelidir.
"""
import csv
import json
import sys

import pyproj
from shapely.geometry import Point, mapping, shape
from shapely.ops import transform, unary_union

SRC_CRS = 5256
MONTHS = ["OCAK", "ŞUBAT", "MART", "NİSAN", "MAYIS", "HAZİRAN", "TEMMUZ",
          "AĞUSTOS", "EYLÜL", "EKİM", "KASIM", "ARALIK"]
CLASSES = {"ÇOKYOĞUN": "cok", "ORTA": "orta", "AZYOĞUN": "az"}


def title(s):
    # Türkçe büyük/küçük harf: İ→i, I→ı
    out = []
    for word in s.split():
        low = word.replace("I", "ı").replace("İ", "i").lower()
        first = {"i": "İ", "ı": "I"}.get(low[0], low[0].upper())
        out.append(first + low[1:])
    return " ".join(out)


def main(geojson_path, csv_path, out_path):
    to_wgs = pyproj.Transformer.from_crs(SRC_CRS, 4326, always_xy=True).transform
    feats = json.load(open(geojson_path, encoding="utf-8"))["features"]

    def polys(layer):
        return [shape(f["geometry"]) for f in feats
                if f["properties"]["katman"] == layer and f["geometry"]["type"] == "Polygon"]

    sinir = polys("SINIR")
    density = {k: polys(k) for k in CLASSES}
    labels = [(f["properties"]["yazi"], shape(f["geometry"])) for f in feats
              if "yazi" in f["properties"]]

    classes = {}
    with open(csv_path, encoding="utf-8-sig") as fh:
        for row in csv.DictReader(fh):
            classes[row["mahalle"]] = CLASSES[row["yogunluk_sinifi"]]

    mahalleler = []
    for i, poly in enumerate(sinir):
        names = sorted({t for t, p in labels if t in classes and poly.contains(p)})
        name = names[0] if names else f"MAHALLE {i + 1}"
        # Mahallenin hangi yoğunluk poligonlarıyla ne kadar örtüştüğü
        share = {}
        for k, ps in density.items():
            inter = sum(poly.intersection(p).area for p in ps)
            share[CLASSES[k]] = round(inter / poly.area, 3) if poly.area else 0
        g = transform(to_wgs, poly.simplify(2.0, preserve_topology=True))
        c = transform(to_wgs, poly.representative_point())
        mahalleler.append({
            "id": i + 1,
            "ad": title(name),
            "sinif": classes.get(name, "az"),
            "alan_km2": round(poly.area / 1e6, 3),
            "ortusme": share,
            "merkez": [round(c.y, 6), round(c.x, 6)],
            "sinir": [[round(y, 6), round(x, 6)] for x, y in g.exterior.coords],
        })

    yogunluk = []
    for k, ps in density.items():
        for p in ps:
            g = transform(to_wgs, p.simplify(2.0, preserve_topology=True))
            yogunluk.append({"sinif": CLASSES[k],
                             "sinir": [[round(y, 6), round(x, 6)] for x, y in g.exterior.coords]})

    aylik = {}
    for t, _ in labels:
        parts = t.split()
        if len(parts) == 2 and parts[0] in MONTHS and parts[1].isdigit():
            aylik[parts[0]] = int(parts[1])
    aylik_kg = [aylik.get(m, 0) for m in MONTHS]

    alan = transform(to_wgs, unary_union(sinir).simplify(2.0))
    alan_geo = [alan] if alan.geom_type == "Polygon" else list(alan.geoms)

    data = {
        "kaynak": "NÜFUS YOĞUNLUK HARİTA.NCZ · Sudenur Ceyhan, Yozgat Bozok Üniversitesi Şehir ve Bölge Planlama · TM36 → WGS84",
        "aylar": [title(m) for m in MONTHS],
        "aylik_kg_2025": aylik_kg,
        "mahalleler": mahalleler,
        "yogunluk": yogunluk,
        "calisma_alani": [[[round(y, 6), round(x, 6)] for x, y in p.exterior.coords] for p in alan_geo],
    }
    with open(out_path, "w", encoding="utf-8") as fh:
        if out_path.endswith(".json"):  # Flutter uygulaması için düz JSON (assets/yozgat.json)
            json.dump(data, fh, ensure_ascii=False, separators=(",", ":"))
        else:  # HTML prototipi için
            fh.write("// Otomatik üretildi: prototype/tools/ncz_to_app.py\n")
            fh.write("window.YOZGAT = ")
            json.dump(data, fh, ensure_ascii=False, separators=(",", ":"))
            fh.write(";\n")
    print(len(mahalleler), "mahalle,", len(yogunluk), "yoğunluk poligonu,",
          sum(aylik_kg), "kg/yıl")
    for m in mahalleler:
        print(m["ad"], m["sinif"], m["alan_km2"], m["ortusme"])


if __name__ == "__main__":
    main(*sys.argv[1:4])
