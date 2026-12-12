# aytos HTML prototipi ve iş paketleri

Bu klasör, Flutter uygulamasına geçmeden önce yeni özellikleri ve arayüzü
tarayıcıda denemek içindir. Gerçek uygulamanın kodu değişmedi.

| Dosya | İçerik |
| --- | --- |
| [mevcut.html](mevcut.html) | Uygulamanın bugünkü (v0.1.0-beta.1) ekranlarının HTML çizimi |
| [index.html](index.html) | Yeni arayüz ve harita verisiyle gelen özelliklerin çalışan prototipi |
| [morning-bliss.html](morning-bliss.html) | Aynı prototipin Morning Bliss tema denemesi (ipek şeritler, cam yüzeyler; Buz ve Şafak paletleri) |
| [logo/](logo/index.html) | 5 logo adayı ve karşılaştırma sayfası; seçilen 5 · “a” harfi ([tools/logos.py](tools/logos.py), [tools/app_icon.py](tools/app_icon.py)) |
| [../docs/tanitim/](../docs/tanitim/index.html) | Tanıtım sunumu; [tools/build_deck.py](tools/build_deck.py) ile slaytlardan üretilir |
| [tools/bliss.css](tools/bliss.css), [tools/build_bliss.py](tools/build_bliss.py) | Tema stili ve `index.html`'den `morning-bliss.html` üreten betik |
| [data/yozgat-veri.js](data/yozgat-veri.js) | NCZ haritasından üretilmiş WGS84 veri paketi |
| [tools/ncz_to_app.py](tools/ncz_to_app.py) | Veri paketini üreten betik |
| [../docs/mevsimsel-kampanyalar.md](../docs/mevsimsel-kampanyalar.md) | Düşük aylar için kampanya gerekçesi (inceleyenler için) |

Açmak için `index.html` dosyasını tarayıcıda açmanız yeterli. Harita
döşemeleri (Esri World Street Map) ve rota (OSRM) için internet gerekir; internet
yoksa mahalle sınırları yine çizilir, rota kuş uçuşu yedek çizgiyle gösterilir.
Prototipteki veriler tarayıcıda (`localStorage`) tutulur; sağ paneldeki
**Verileri sıfırla** ile başa dönülür.

## Morning Bliss teması

`morning-bliss.html` elle düzenlenmez. `index.html`'deki uygulama mantığı
aynen kopyalanır, üzerine `tools/bliss.css` ve ipek şerit animasyonları eklenir:

```sh
python3 -I prototype/tools/build_bliss.py
```

Böylece `index.html`'de yapılan bir düzeltme tek komutla temaya da geçer.
Tema beğenilmezse `morning-bliss.html` ve `tools/bliss*` silinir; asıl
prototip etkilenmez.

- **Şekiller:** Yavaşça dalgalanan (SVG `animate` ile biçim değiştiren),
  süzülen ve parlak kenarlı ipek şeritler; giriş, sekme başlıkları, vurgu
  kartları, QR ve başarı ekranında.
- **Yüzeyler:** Buzlu cam kartlar, yüzen cam alt menü, degrade düğmeler
  üzerinde kayan parıltı.
- **Hareket:** Sekme içerikleri sırayla süzülerek gelir, çubuk ve grafikler
  dolarak açılır, işaretçiler yaylanarak düşer, kazanılan puan sayarak artar.
  İşletim sisteminde "hareketi azalt" açıksa animasyonlar kapanır.
- **Harita:** Döşemeler palete uygun soluk tona boyanır; yoğunluk renkleri
  paletten gelir.

## Veri paketi

Yozgat Bozok Üniversitesi Şehir ve Bölge Planlama Bölümü öğrencisi Sudenur Ceyhan'ın hazırladığı `NÜFUS YOĞUNLUK HARİTA.NCZ` dosyasından çıkarılan tematik katmanlar
(mahalle sınırları, yoğunluk sınıfları, 2025 aylık kg tablosu) TM36
(EPSG:5256) kabul edilerek WGS84'e çevrildi. Bu kabul, aytos'un demo
noktalarıyla tutarlılık kontrolüne dayanıyor; haritayı hazırlayan kişiyle
teyit edilmeli.

- 24 mahalle poligonu (Taşköprü iki parça), her biri tek yoğunluk sınıfında.
- Çok yoğun: Çapanoğlu. Orta: Bahçeşehir, Şeyhosman, Köseoğlu, Aşağınohutlu,
  Erdoğan Akdağ, Bilal Şahin. Diğerleri az yoğun.
- 2025 aylık toplam: 4.913 kg. En yüksek Ocak (750), en düşük Eylül (145).

Yeniden üretmek için:

```sh
python3 -I prototype/tools/ncz_to_app.py veri/ncz/tematik_katmanlar.geojson veri/ncz/mahalle_yogunluk.csv prototype/data/yozgat-veri.js
```

Kaynak harita ve türetilmiş dosyalar: [veri/ncz/](../veri/ncz/README.md).

## İş paketleri

Sıra, kararlaştırılan önceliğe göredir. Her paketin önce HTML prototipte,
sonra Flutter uygulamasında yapılması planlanır. Prototip durumu sütunu bu
dal için geçerlidir.

| # | İş paketi | Ne yapar | Prototip |
| --- | --- | --- | --- |
| İP-0 | Veri paketi | NCZ verisini WGS84'e çevirir, mahalle adlarını poligonlara bağlar | ✅ |
| İP-1 | Mevcut arayüzün çizimi | Bugünkü ekranları HTML'de belgeler | ✅ |
| İP-2 | Konteyner yerleşim önerisi | Yoğunluğu yüksek ama konteynere uzak mahallelere önerilen nokta çıkarır | ✅ |
| İP-3 | Kapasite ve boşaltma planı | Yoğunluk ve aylık veriyle her konteynerin dolma hızını ve boşaltma gününü tahmin eder | ✅ |
| İP-4 | Toplama rotası | Boşaltılması gereken konteynerleri sıralayıp araç rotası çıkarır | ✅ |
| İP-5 | Otomatik mahalle bulma | Konum ve konteyner koordinatından mahalleyi bulur; elle yazma kalkar | ✅ |
| İP-6 | Gerçek çalışma alanı kontrolü | Dikdörtgen yerine mahalle sınırlarının birleşimini kullanır | ✅ |
| İP-7 | Açılır/kapanır yoğunluk katmanı | Haritada yoğunluk renkleri yalnızca istenince görünür; varsayılan kapalı | ✅ |
| İP-8 | Mahalle sıralaması | Mahalleleri toplanan yağa göre listeler | ✅ |
| İP-9 | Az katılımlı mahalle bonusu | Katılımı en düşük mahallelerden yapılan teslime küçük (+1) bonus | ✅ |
| İP-10 | Mevsimsel kampanyalar | 2025 verisine göre düşük aylarda kampanya; belgesi docs'ta | ✅ |
| İP-11 | Etki kartı | Kullanıcıya kendi ve mahallesinin katkısını gösterir | ✅ |
| İP-12 | Yeni arayüz | Harita öncelikli, alt sayfalı mobil tasarım | ✅ taslak |
| İP-13 | Flutter'a taşıma | Paketleri gerçek uygulamaya geçirir | ✅ `lib/` |
| İP-14 | Grafik dil ve animasyon | Morning Bliss · Buz teması (uygulamada), Şafak paleti yalnızca prototipte | ✅ |

**Bağımlılık notu:** İP-2, İP-3, İP-8, İP-9 ve İP-11 mahalle bilgisine
ihtiyaç duyar. Bu yüzden İP-5'in nokta-poligon fonksiyonu veri paketinin
(İP-0) yanında en başta yazıldı; sıra değişmedi, yalnızca altyapı önce kuruldu.

### İP-2 · Konteyner yerleşim önerisi

- Her mahalle için talep ağırlığı: çok yoğun 3, orta 2, az 1 × alan (km²).
- Mahalle merkezinin en yakın aktif konteynere uzaklığı 400 m'yi (yaklaşık
  5 dk yürüyüş) aşıyorsa mahalle "kapsam dışı" sayılır.
- Kapsam dışı mahalleler talep ağırlığına göre sıralanır; ilk sıradakiler
  için mahalle merkezinde önerilen nokta gösterilir. Admin öneriye dokunup
  doğrudan konteyner ekleyebilir.
- Ölçüt: talebin yüzde kaçı 400 m içinde (kapsama oranı).

### İP-3 · Kapasite ve boşaltma planı

- 2025 aylık kg değeri litreye çevrilir (yağ yoğunluğu ≈ 0,92 kg/L).
- Her mahalle en yakın aktif konteynere atanır; şehir toplamı mahallelerin
  talep ağırlığı oranında konteynerlere paylaştırılır.
- Günlük dolma hızı = o ayın konteyner payı / ayın gün sayısı.
- Dolmaya kalan gün = boş kapasite / günlük hız. 7 günden azsa
  "bu hafta boşalt", 3 günden azsa "acil" işaretlenir.
- Ay seçilerek mevsim etkisi görülür (Ocak'ta hızlı, Eylül'de yavaş).
- Bu bir tahmindir; gerçek sensör verisi gelince yerini ölçüm alır.

### İP-4 · Toplama rotası

- Doluluğu %70'i geçen veya 7 gün içinde dolacak konteynerler seçilir.
- Belediye çıkış noktasından başlayıp en yakın komşu sırasıyla dizilir,
  OSRM araç profiliyle tek rota hâlinde çizilir.
- Rota bitince "boşaltıldı" işaretlenen konteynerin doluluğu sıfırlanır.

### İP-5 · Otomatik mahalle bulma

- Nokta-poligon testi (ışın yöntemi) ile konum hangi mahalle sınırındaysa o
  mahalle seçilir. Konteyner eklerken mahalle alanı otomatik dolar ve
  kilitlenir. Teslim kaydına mahalle adı yazılır.

### İP-6 · Gerçek çalışma alanı kontrolü

- `inYozgat()` dikdörtgeni yerine 24 mahallenin birleşimi kullanılır.
  Alan dışındaki konumda kullanıcıya en yakın mahalle ve uzaklık söylenir;
  demo konum önerilir.

### İP-7 · Yoğunluk katmanı

- Harita köşesindeki katman düğmesiyle açılır. Varsayılan kapalıdır ve
  tercih hatırlanır. Açıkken küçük bir lejant görünür.

### İP-8 · Mahalle sıralaması

- Mahalleler, kabul edilen (admin onaylı) teslimlerin litre toplamına göre
  sıralanır. İkinci görünüm: km² başına litre (küçük mahalleleri adil
  karşılaştırmak için). Kullanıcının mahallesi vurgulanır.

### İP-9 · Az katılımlı mahalle bonusu

- Son 30 günde teslim sayısı en düşük olan mahalleler (alt üçte bir)
  "katılım düşük" sayılır. Buradaki teslimlere **+1 puan** eklenir.
- Değer adminde ayarlanır, varsayılan 1. Abartılı ödül hedeflenmez;
  amaç küçük bir teşvik.
- Sayılar eşitse eşik değerdeki bütün mahalleler dahil edilir; bu yüzden
  liste üçte birden uzun olabilir. Teslimin mahallesi, kullanıcının teslim
  anındaki konumundan bulunur.

### İP-10 · Mevsimsel kampanyalar

- 2025 aylık ortalaması 409 kg. Ortalamanın %60'ının altında kalan aylar
  (Ağustos, Eylül, Kasım, Aralık) kampanya ayı önerilir.
- Kampanya ayında teslim puanı ×1,5. Admin ayları ve çarpanı değiştirebilir.
- Gerekçe ve sunum metni: [docs/mevsimsel-kampanyalar.md](../docs/mevsimsel-kampanyalar.md).

### İP-11 · Etki kartı

- Kullanıcının toplam litresi, yaklaşık biyodizel karşılığı, mahallesinin
  bu ayki toplamı ve kullanıcının bu toplamdaki payı.

## Prototipin sınırları

- Teslimler, kullanıcılar ve mahalle sıralaması tarayıcıda tutulan **örnek
  verilerdir**; gerçek kullanım verisi değildir.
- Talep dağılımı, yoğunluk sınıfı ve alan üzerinden kabaca yapılır. 2025
  tablosunun neyi ölçtüğü (atık yağ mı, başka bir şey mi) teyit edilmeli.
- QR, kamera ve GPS taklit edilir.
- Demo konum Fatih Mahallesi'nde (Konteynır A'ya ≈ 535 m); haritaya dokunarak
  konum taşınabilir. Uygulamadan farklı olarak aday konteynerlerin rotaları
  sırayla değil paralel sorgulanır.
