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
- TARİHSEL (2026-11-29 – 2026-12-23): ağ isteği, konum izni veya yeni SDK yoktu. Konum ve
  dünya şehirleri için aşağıdaki "Konum ve dünya vakitleri" bölümüne bakın.

Sahibin kararı (2026-11-29): Kıble, Özel wagtlar, Imsakiýe, Dini günler düğmeleri şimdilik
YOK; kartta yalnız vakitler. Bildirimler de yok.

## Konum ve dünya vakitleri (2026-12-23)

Sahip istekleri: kartın zil + ayar düğmeleri tek düğmede (`prayer-pick-province`, "tune"
ikonu) birleşti; açılan panelde iki sekme: **Ýerleşýän ýeri** (`tab-place`) ve
**Bildirişler** (`tab-alerts`, eski bildirim sayfasının aynısı). Sazlamalar'daki
"Wagt bildirişleri" satırı değişmedi.

- **Yer seçimi düzeni (sahip, 2026-12-23 ikinci tur):** önce **ülke**, sonra **şehir**;
  Türkmenistan da listedeki bir ülke (en üstte). Panel sırası: "Häzirki ýerim" →
  (hesaplanan yerde) Hasaplama → **Ýurt** satırı (`prayer-country`, dokununca aranabilir
  ülke listesi `prayer-country-list`/`prayer-country-search`/`prayer-country-<CC>`) →
  Türkmenistan'da **Welaýatlar** (`prayer-province-<id>`) → **Şäherler** (o ülkenin
  şehirleri, nüfus sırasıyla; `prayer-city-search` o ülkede arar; Türkmen şehrinin altında
  welaýatı yazar). Panel seçili yerin ülkesiyle açılır; ülke seçmek tek başına yeri
  değiştirmez. Alttaki açıklama metni sahibin isteğiyle kaldırıldı. Türkmen şehirlerinin
  GeoNames'teki İngilizce/eski adları üreticide düzeltildi (Aşgabat, Baýramaly, Ýolöten,
  Serdar; eski ad aramada kalır).

- **İlk açılış:** bir kez yaklaşık konum izni (`ACCESS_COARSE_LOCATION`), bildirim izninden
  önce. İzin + konum varsa "Häzirki ýerim" seçilir; yoksa kayıtlı il kalır (varsayılan Ahal).
  "Häzirki ýerim" seçiliyken her açılışta konum sessizce yenilenir. Ayrıntı: `docs/PRIVACY.md`.
- **Türkmenistan her zaman tablodan:** il, Türkmen şehri veya Türkmenistan içindeki GPS →
  `wagtlar.json` (hesap yok; sahip kararı). Tablo astronomik değil, sabit farklı bir takvim:
  Agyz beklemek = gün doğumu − 110 dk, Ertir = − 70 dk, Öýle yıl boyu 13:30, Agşam ≈ gün
  batımı + 12–13 dk, Ýassy = Agşam + 80 dk; Ikindi Hanefi asr-ı sani'den de geç. Hiçbir
  standart yöntem bunu üretmez. Şehir → il: GeoNames admin1 (S→as, 01 ag, 02 bn, 03 dz,
  04 lb, 05 mr; kodsuz şehir en yakın kodlu Türkmen şehrinin ili). Sınır: GPS sınıra çok
  yakınsa en yakın liste şehri komşu ülkede çıkabilir; kullanıcı ili elle seçer.
- **Diğer yerler hesaplanır:** `adhan_dart` (MIT, Adhan kütüphanesinin Dart sürümü).
  `lib/prayer_times/domain/prayer_place.dart`. Yöntem varsayılanı ülkeye göre (sahip):
  TR/CY Diyanet; SA/YE Ümmü'l-Kura; RU Rusya (16°/15°); EG/SD/LY/SY/LB/IQ Mısır;
  PK/IN/BD/AF Karaçi; US/CA ISNA; AE Dubai; QA Katar; KW Kuveyt; BH/OM Körfez;
  JO/PS Ürdün; SG/MY/BN Singapur; ID Endonezya; MA Fas; DZ Cezayir; TN Tunus;
  PT Portekiz; diğerleri Muslim World League. Elle 19 yöntemden biri seçilebilir
  (Şii ön ayarları ve UOIF 12° listede yok).
- **Vakit hücreleri (sahip örneği 2026-12-25):** kısa ad üstte, saat altta, simge yok.
  Türkmenistan'da "Agyz · Ertir · Gün · Öýle · Ikindi · Agşam · Ýassy"; şimdiki vakit açık gri
  kutuda "Häzir" (`prayer-now-marker`), sıradaki yeşil kutuda "Indiki" (`prayer-next-marker`;
  Ýassy'den sonra sıradaki yarının vakti olduğundan işaretlenmez). Altında açıklama
  (`prayer-legend`, sola yaslı — sahip 2026-12-25): "Agyz: Agyz beklemek · Gün: Gün dogýar".
  Ekran okuyucu tam adı okur.
- **Ikindi (sahip 2026-12-24):** yalnız iki seçenek, **Asr-y ewwel** ("Kölege 1 esse · Şafygy")
  ve **Asr-y sany** ("Kölege 2 esse · Hanafy"); varsayılan her yöntemde Hanefi. Eski kayıttaki
  `auto` Hanefi okunur. Not: Türkiye'de ikindi bu yüzden Diyanet takviminden ~35–40 dk geç
  (İstanbul 23.12.2026: 16:03 / Diyanet 15:26); Şafii seçilirse Diyanet'le aynı.
  (TARİHSEL, 2026-12-23: "yönteme göre" — Diyanet → asr-ı evvel, diğerleri Hanefi.)
- **İmsak:** hesaplanan yerlerde Agyz beklemek = Ertir (Diyanet'teki gibi, fecr). Kartta
  6 vakit, birleşik hücrenin adı yalnız **"Ertir"** (sahip 2026-12-25; bildirim başlıkları ve
  Namaz senenamasy sütunu da öyle), satırın altında "Gün: Gün dogýar · Agyz beklemek Ertir bilen deň".
  (TARİHSEL: 2026-12-23 – 12-25 "Ertir / Agyz beklemek".) Bildirimlerde ayrı imsak satırı
  yok. Ümmü'l-Kura'da Ramazan'da Ýassy +30 dk (Hicri tablodan).
- **Yüksek enlem:** 48° üstü "gecenin 1/7'si", altı "gece yarısı" kuralı
  (`HighLatitudeRule.recommended`); kutup gün/gecesinde `aqrabYaum` (en yakın normal gün).
  Hesap yapılamazsa kart "Bu ýeriň namaz wagtlaryny hasaplap bolmady." + "Ýeri üýtget".
- **Saat dilimi:** şehrin IANA bölgesi, `timezone` paketinin `latest_all` verisi (yaz saati
  dahil; telefonun saat diliminden bağımsız). Bildirimler o yerin anlarına kurulur.
- **Doğrulama:** İstanbul ve Ankara, 23/27/31 Aralık 2026, Diyanet'in resmî sitesindeki
  36 değerin hepsi ±1 dk (`test/prayer_place_test.dart`).
- **Şehir listesi:** `assets/namaz_wagtlary/cities.json` (31.866 şehir, 1,7 MB; APK içinde
  sıkıştırılmış ≈0,8 MB). Üretici `tools/namaz_wagtlary/build_cities.py`, ham GeoNames
  `cities15000` git dışı `~/kuran-kitaphanasy-kaynak/geonames/`. Ülke adları Türkmençe
  (CLDR `tk`, Node ICU). Semtler (PPLX) çıkarıldı. Arama: aksansız/Türkmen harfli ve büyük
  şehirlerde Kirilce (Москва). GPS → 15 km içindeki en kalabalık şehir, yoksa en yakını.
- **Kayıt:** `_namaz_wagtlary` sürüm 2 (`kind` province|city|gps, `province`, `city`
  özeti, `method` null=ülkeye göre, `asr`, `expanded`, `locationAsked`); sürüm 1 okunur.

## Namaz senenamasy ve Dini günler (2026-12-24)

Ad (sahip 2026-12-25): **Namaz senenamasy** (TARİHSEL: "Imsakiýe"). Türkmence kaynaklar
Ramazan tablosuna "agyz beklenýän we açylýan wagtlar" diyor; sayfa yıl boyu olduğu için "namaz
takvimi" seçildi. Anahtarlar değişmedi (`tool-imsakiye`, `monthly_times_page.dart`).

Kitaphana → Gurallar. **Namaz senenamasy** (`presentation/monthly_times_page.dart`): seçili yerin
aylık tablosu, kartla aynı `PrayerPlace.timesOn` (Türkmenistan tablodan 7 sütun — Agyz
beklemek ayrı, sahip kararı —, hesaplanan yerde 6 sütun, yöntem · ikindi başlıkta). Aylar:
bu yılın Ocak'ı – gelecek yılın Aralık'ı (sahip: 2026'da 2026–2027, 2028 yok). Bugün
vurgulanır, açılışta bugüne kayar; hesaplanamayan gün "—".

**Dini günler** (`domain/religious_days.dart`, sayfa `religious_days_page.dart`): Ümmü'l-Kura
tablosundan, tahminsiz (tablo dışı yıl → hata). Adlar Müftülüğün Namaz kitabındaki "Mübärek
gijelerde namaz okamak" bölümünden (Regaýyb, Magraj, Beragat, Gadyr gijesi) ve Oraza
kitabından (Arafa güni, Oraza/Gurban baýramy); Hijri täze ýyl, Aşyr güni, Mawlid gijesi sahip
onayıyla. Kurallar: Regaýyb = Rejep'in ilk annasından önceki gece; Magraj 26 Rejep, Beragat
14 Meret, Gadyr 26 Oraza, Mawlid 11 "4 Tirkeşik 1" (gece gösterilen günün akşamı, Diyanet
kandil düzeni); Oraza aýynyň başy 1 Oraza; arafa = Oraza aýynyň son günü; Oraza baýramy 3 gün;
Arafa güni 9 Gurban; Gurban baýramy 4 gün (Oraza kitaby). 2026 değerleri sahibin örnek
uygulamasıyla (o da Ümmü'l-Kura) gün gün aynı (`test/religious_days_test.dart`). Yıllar: bu
yıl ve gelecek yıl. Türkmenistan Müftülüğü'nün ilanı bir gün farklı olabilir.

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
