# Namaz wagtlary (Kitaphana kartı)

Durum: 2026-11-29. Kitaphana'nın en üstünde, Kurany Kerim kartının üstünde açılıp kapanan
lacivert kart. Tasarım sahibin verdiği örnek ekranlara göre (kapalı: sıradaki vakit +
kalan süre; açık: welaýat, tarih, yedi vakit). "Okamaga hoş geldiňiz" yazısı kaldırıldı.

## Davranış

- **Kapalı:** "INDIKI WAGT", sıradaki vaktin adı ve saati, kalan süre (`9 sag 22 min`,
  bir saatin altında `22 min`; dakika yukarı yuvarlanır).
- **Açık:** "<Welaýat> welaýaty", ayar düğmesi (welaýat seçimi alt sayfası), tarih
  (`29 noýabr 2026, Ýekşenbe`) ve yedi vakit: Imsak, Ertir, Gün dogýar, Öýle, Ikindi,
  Agşam, Ýassy. İçinde bulunulan vakit çerçeveyle vurgulanır.
- Ýassy'den sonra sıradaki vakit ertesi günün Imsak'ıdır; Imsak'tan önce içinde
  bulunulan vakit Ýassy'dir.
- **Saat:** her zaman Türkmenistan saati (UTC+5, yaz saati yok), telefonun saat
  diliminden bağımsız. Kart 20 saniyede bir yenilenir.
- Seçilen welaýat ve açık/kapalı durum `ReaderStore` içinde `_namaz_wagtlary`
  anahtarıyla saklanır (`{"version":1,"province":"ag","expanded":false}`). Varsayılan
  Ahal, kapalı.
- Tablo okunamazsa: "Namaz wagtlary açylmady." + "Täzeden synanyş" (fail-closed).
- Ağ isteği, konum izni veya yeni SDK yok.

Henüz yok (sonra konuşulacak): Kıble, aylık tablo (imsakiye), dini günler, Hicri tarih,
bildirimler, Aşgabat şehri.

## Veri

- Kaynak: sahibin verdiği `namaz_wagtlary/times.db` (tablo `pray_times`; dosyanın kendi
  notu: "Namazly Android app, assets/files/times.db"). 5 welaýat (ag, bn, dz, lb, mr) ×
  366 gün (29 Şubat dahil), yıldan bağımsız ay/gün tablosu. Ham klasör git dışında
  tutulmalı (önerilen yer `~/kuran-kitaphanasy-kaynak/namaz_wagtlary/`).
- Üretici: `python3 tools/namaz_wagtlary/build_wagtlar.py [times.db] [çıktı]` →
  `assets/namaz_wagtlary/wagtlar.json` (~105 KB). Değerler aynen kopyalanır; eksik gün,
  HH:MM dışı saat veya sırası bozuk gün varsa üretim durur. Kaynağın SHA-256'sı JSON'da.
- Dart tarafı (`lib/prayer_times/domain/prayer_timetable.dart`) aynı kuralları yeniden
  doğrular.

## Açık konular

- **Hak/izin:** veri başka bir uygulamanın içinden alınmış görünüyor. Asıl yayıncı
  (Müftülük takvimi?) ve kullanım izni mağaza yayınından önce netleşmeli.
- **Kaynakta şüpheli iki satır (düzeltilmedi, kaynağa sadık):**
  Balkan 31 Mart ýassy `20:09` (agşam 19:49; komşu günlerde fark 80 dk),
  Balkan 31 Aralık gün dogýar `08:03` (bir önceki gün 08:43).
- Aşgabat şehri verisi yok.
