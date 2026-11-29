# Namaz wagtlary (Kitaphana kartı)

Durum: 2026-11-29. Kitaphana'nın en üstünde, Kurany Kerim kartının üstünde açılıp kapanan
lacivert kart. Tasarım sahibin verdiği örnek ekranlara göre (kapalı: sıradaki vakit +
kalan süre; açık: welaýat, tarih, yedi vakit). "Okamaga hoş geldiňiz" yazısı kaldırıldı.

## Davranış

- **Kapalı:** "INDIKI WAGT", sıradaki vaktin adı ve saati, kalan süre (`9 sag 22 min`,
  bir saatin altında `22 min`; dakika yukarı yuvarlanır).
- **Açık:** "<Welaýat> welaýaty", ayar düğmesi (welaýat seçimi alt sayfası), miladi ve
  Hicri tarih (`29 noýabr 2026` · `19 Jemaziýelahyr 1448`) ve yedi vakit: Agyz beklemek (kaynakta "imsak (oraza başlanýar)"; sahibin isteğiyle 2026-11-29, önce Imsak → Selälik), Ertir, Gün dogýar, Öýle, Ikindi,
  Agşam, Ýassy. İçinde bulunulan vakit çerçeveyle vurgulanır.
- Ýassy'den sonra sıradaki vakit ertesi günün Agyz beklemek vaktidir; ondan önce içinde
  bulunulan vakit Ýassy'dir.
- **Saat:** her zaman Türkmenistan saati (UTC+5, yaz saati yok), telefonun saat
  diliminden bağımsız. Kart 20 saniyede bir yenilenir.
- Seçenekler: Aşgabat şäheri (sahibin kararıyla Ahal'ın vakitleri, JSON'da `"sameAs":"ag"`),
  Ahal, Balkan, Daşoguz, Lebap, Mary welaýaty.
- Seçilen welaýat ve açık/kapalı durum `ReaderStore` içinde `_namaz_wagtlary`
  anahtarıyla saklanır (`{"version":1,"province":"ag","expanded":false}`). Varsayılan
  Ahal, kapalı.
- Tablo okunamazsa: "Namaz wagtlary açylmady." + "Täzeden synanyş" (fail-closed).
- Ağ isteği, konum izni veya yeni SDK yok.

Sahibin kararı (2026-11-29): Kıble, Özel wagtlar, Imsakiýe, Dini günler düğmeleri şimdilik
YOK; kartta yalnız vakitler. Bildirimler de yok.

## Hicri tarih

- Namaz vakti verisinde Hicri tarih yok. Takvim: **Ümmü'l-Kura** (Suudi resmî, tabloya
  dayalı). Sahibin örnek ekranı (29.11.2026 = 19 Cemaziyelahir 1448) ve 2022–2026'daki
  16 bilinen Diyanet ay başı/bayram tarihinin hepsiyle tutuyor (test: `prayer_times_test.dart`).
  Denenip bırakılanlar: aritmetik (tablo) takvim ~yarı yarıya 1 gün kayıyordu;
  kavuşum saati ve İstanbul 2016 kriteri yaklaşımları örnek ekranı tutmadı.
- Tablo: `assets/namaz_wagtlary/hijri_umalqura.json` = 1440–1500 (2018-09-11'den 732 ay),
  ilk ay başı + ay uzunlukları (`0`=29, `1`=30). Üretici (Node, ICU):
  `node tools/namaz_wagtlary/build_hijri.mjs [ilkYıl] [sonYıl]`.
- Tablo dışındaki tarihte Hicri gösterilmez (tahmin yok). Tablo bozuksa kart
  "Namaz wagtlary açylmady." + "Täzeden synanyş" gösterir.
- Gün sınırı Türkmenistan'ın sivil günü (gece yarısı), gün batımı değil.
- Ay adları sahibin verdiği Türkmen adlarıdır (2026-11-29): Aşyr, Sapar, Tirkeşik 1–4,
  Rejep, Meret, Oraza, Baýram, Boş aý, Gurban (`lib/prayer_times/domain/hijri_calendar.dart`).
  Sahip "4 Tirkeşik 1…4" yazdı; gün sayısıyla karışmasın diye baştaki "4" gösterilmiyor.
- Sahip (2026-11-29): Ümmü'l-Kura hesabıyla devam.
- Resmî Türkmenistan (Müftülük) Hicri takvimi Ümmü'l-Kura'dan bir gün farklı olabilir;
  böyle bir resmî tablo gelirse onunla değiştirilmeli.

## Veri

- Kaynak: sahibin verdiği `namaz_wagtlary/times.db` (tablo `pray_times`; dosyanın kendi
  notu: "Namazly Android app, assets/files/times.db"). 5 welaýat (ag, bn, dz, lb, mr) ×
  366 gün (29 Şubat dahil), yıldan bağımsız ay/gün tablosu. Ham klasör sahibin isteğiyle
  proje kökünde `namaz_wagtlary/` olarak yerelde kalır; `.gitignore` ile git dışıdır.
  Uygulama tablosunda bunlara ek olarak `as` (Aşgabat şäheri) = Ahal'ın kopyası.
- Üretici: `python3 tools/namaz_wagtlary/build_wagtlar.py [times.db] [çıktı]` →
  `assets/namaz_wagtlary/wagtlar.json` (~105 KB). Değerler aynen kopyalanır; eksik gün,
  HH:MM dışı saat veya sırası bozuk gün varsa üretim durur. Kaynağın SHA-256'sı JSON'da.
- Dart tarafı (`lib/prayer_times/domain/prayer_timetable.dart`) aynı kuralları yeniden
  doğrular.

## Açık konular

- **Hak/izin:** veri başka bir uygulamanın içinden alınmış görünüyor. Asıl yayıncı
  (Müftülük takvimi?) ve kullanım izni mağaza yayınından önce netleşmeli.
- **Kaynak yazım hataları sahibin onayıyla düzeltildi (2026-11-29),** üreticideki
  `CORRECTIONS` ile; kaynakta beklenen yanlış değer yoksa üretim durur, uygulanan
  düzeltmeler JSON'da `corrections` alanında:
  Balkan 31 Mart ýassy `20:09` → `21:09` (agşam 19:49 + 80 dk, komşu günlerle uyumlu),
  Balkan 31 Aralık gün dogýar `08:03` → `08:43` (ertir 07:33 + 70 dk).
- Aşgabat'ın kendi vakitleri yok; Ahal'ınki gösteriliyor.
