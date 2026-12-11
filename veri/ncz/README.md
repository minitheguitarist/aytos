# Yozgat merkez yoğunluk haritası (Netcad NCZ)

aytos'taki mahalle sınırları, yoğunluk sınıfları ve 2025 aylık toplama
verisi, Yozgat Bozok Üniversitesi Şehir ve Bölge Planlama Bölümü öğrencisi Sudenur Ceyhan'ın hazırladığı bu haritadan alınmıştır. Emeği için kendisine teşekkür ederiz. Uygulamanın kullandığı veri paketi
([prototype/data/yozgat-veri.js](../../prototype/data/yozgat-veri.js)) bu klasördeki dosyalardan üretilir.

## Kaynak

| | |
| --- | --- |
| Dosya | `NÜFUS YOĞUNLUK HARİTA.NCZ` |
| Biçim | Netcad 8.5.5 çizim dosyası (.NCZ) |
| Hazırlayan | Sudenur Ceyhan, Yozgat Bozok Üniversitesi Şehir ve Bölge Planlama Bölümü |
| Kapsam | Yozgat merkez, yaklaşık 7,4 × 4,9 km |
| Yıl | 2025 (lejanttaki tablo) |
| SHA-256 | `b1df2a12d2b21a61b89c22267d1f435727ea6945f6b916e8409cf4d3ec91ce8a` |

Orijinal dosya değiştirilmeden saklanır. Aşağıdaki diğer dosyalar bu
dosyadan türetilmiştir.

## Dosyalar

| Dosya | İçerik |
| --- | --- |
| `NÜFUS YOĞUNLUK HARİTA.NCZ` | Orijinal harita (57 MB) |
| [tematik_katmanlar.geojson](tematik_katmanlar.geojson) | Mahalle sınırları (SINIR), yoğunluk poligonları (ÇOKYOĞUN / ORTA / AZYOĞUN) ve yazılar (YAZI) |
| [mahalle_yogunluk.csv](mahalle_yogunluk.csv) | 24 mahalle etiketi, yoğunluk sınıfı ve etiket koordinatı |
| `tum_nesneler.geojson.gz` | Altlık dahil 373.823 nesnenin tamamı. Açılmış hâli 152 MB olduğundan ve GitHub 100 MB üstü dosyayı kabul etmediğinden gzip ile sıkıştırıldı (`gunzip -k tum_nesneler.geojson.gz`) |
| [harita.png](harita.png) | Ayrıştırılan verinin çizimi; Netcad görünümüyle karşılaştırma için |
| [ncz.py](ncz.py) | NCZ ikili biçimi için yazılmış ayrıştırıcı |

## İçerik özeti

- **Katmanlar:** ALT (altlık: yol, bina, eş yükselti eğrileri, yazılar), SINIR
  (24 mahalle), ÇOKYOĞUN (2), ORTA (7), AZYOĞUN (18), YAZI.
- **Yoğunluk sınıfları:** Çok yoğun: Çapanoğlu. Orta: Bahçeşehir, Şeyhosman,
  Köseoğlu, Aşağınohutlu, Erdoğan Akdağ, Bilal Şahin. Diğerleri az yoğun.
- **2025 aylık tablo (kg, lejanttan):** Ocak 750, Şubat 365, Mart 665,
  Nisan 725, Mayıs 585, Haziran 295, Temmuz 445, Ağustos 200, Eylül 145,
  Ekim 320, Kasım 228, Aralık 190. Toplam 4.913 kg.

## Koordinat sistemi

GeoJSON ve CSV'deki koordinatlar NCZ'deki projeksiyonlu değerlerin
aynısıdır (doğu ≈ 395–402 bin, kuzey ≈ 4,408–4,413 milyon). Dosyada
`EPSG:7934` etiketi geçiyor. aytos'un demo noktalarıyla yapılan kontrolde
değerler **TM36 (3°, merkez meridyen 36°D, EPSG:5256)** ile tutarlı çıktı;
uygulama veri paketi bu kabulle WGS84'e çevrildi. Kesin sistem, haritayı
hazırlayan Sudenur Ceyhan ile teyit edilmelidir.

## Bilinen eksikler

- Yay nesneleri merkez noktası olarak aktarıldı, 808 grup kaydı atlandı.
  Tematik katmanları etkilemiyor.
- Başlık "nüfus yoğunluğu" diyor, lejant birimi kg. Tablonun neyi ölçtüğü
  (atık yağ toplama miktarı olduğu varsayılıyor) teyit edilmelidir.

## Uygulama veri paketini yeniden üretmek

```sh
python3 -I prototype/tools/ncz_to_app.py veri/ncz/tematik_katmanlar.geojson veri/ncz/mahalle_yogunluk.csv prototype/data/yozgat-veri.js
```

Gerekenler: Python 3, `pyproj`, `shapely`.
