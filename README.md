# Kuran Kitaphanasy

Türkmençe Kur'an okuma kütüphanesi. Flutter uygulaması; Arapça kaynak metin,
Türkmençe meal, sure girişleri, açıklama notları ve fontlar paket içinde bulunur.
Ürün kimliği `tm.kuran.kitaphanasy`; güncel sürüm `pubspec.yaml` içindeki `version`
alanıdır (ilk kapalı test `1.0.0+3`; üretim `1.1.0+4`, bkz. `docs/play-store/URETIME_BASVURUSU.md`;
güncelleme adayı `1.2.0+5`, bkz. `docs/play-store/SURUM_1.2.0.md`).

## Kullanım

Kitaphana'dan kitabı açın; Arapça, Türkmençe veya birlikte görünümü seçin. (Mushaf görünümü
2026-12-24'te kaldırıldı, ileride yeniden ele alınacak; bkz. `docs/MUSHAF.md`.)
Sure listesi, okuma sayfaları, açıklama notları ve okuyucu tercihleri cihazda çalışır.
Sağ alttaki liste düğmesi **Kurany Kerim** panelini açar: **Süreler · Paralar · Sahypa**
sekmeleri — sureye, bir cüzün ilk sayfasına veya yazılan sayfa numarasına geçiş.
Cüz sınırları kaynak sayfalardan okunur (Diyanet düzeni: her cüz 20 sayfa). Bkz. `docs/KURAN_GEZINME.md`.
Okuyucudaki **Gözle** düğmesi Türkmençe meal ve düşündirişlerde arar (Türkmen harfleri
olmadan da; çok sözcük, "tırnaklı ifade", sözün başı/doly söz, süre süzgeci, `2:255` ile
ayete geçiş); sonuç açılınca sözler sayfada vurgulanır. Bkz. `docs/KURAN_ARAMA.md`.
Tam veri paketinin kapsamı: 114 sure, 6.236 Arapça ayet, 605 kaynak okuma sayfası;
meal kaynak blokları gerektiğinde birden çok ayeti kapsar, bloklar yeniden çevrilmez
veya keyfî bölünmez. Kapsam ve metin korunumu için `tools/check_full_content.py`
ve `assets/sources/full-content-manifest.json` esas alınır.

Kitaphana'da Kurany Kerim'in altında **Namaz we oraza** rafı var: Türkmenistanyň
Müftüsiniň müdiriýeti'nin "Namaz kitaby" (2013) ve "Oraza kitaby" (2019). Basılı
sayfa numaralarıyla okuma, içindekiler, kitap içi arama, dipnotlar, yazı boyutu (iki parmakla da) ve
kaldığı sayfayı hatırlama; Arapça dualar PDF'ten kesilmiş görüntülerdir.
Bkz. `docs/KITAPLAR.md`. (Hadis yer tutucusu ve Risale-i Nur bölümü şimdilik
kaldırıldı; bkz. `docs/RISALE.md`.)

Kitaphana'nın en üstünde açılıp kapanan **Namaz wagtlary** kartı var: sıradaki vakit, kalan süre ve
günün vakitleri, çevrimdışı. Türkmenistan (Aşgabat şäheri — Ahal vakitleriyle —, Ahal, Balkan, Daşoguz,
Lebap, Mary) yedi vakitli il tablosundan; dünyanın diğer yerleri (telefonun yaklaşık konumu veya
çevrimdışı şehir listesi) ülkeye göre seçilen yöntemle cihazda hesaplanır, altı vakit, yerel saatle.
Tek ayar düğmesi: Ýerleşýän ýeri · Bildirişler. Bkz. `docs/NAMAZ_WAGTLARY.md`.

Kitapların altında **Gurallar**: **Kaza hasaby** (altı vakit ve kullanıcının eklediği kaza
türleri; yukarı ok = kaçırılan, aşağı ok = kaza edilen, satıra dokununca sayı yazılır; yazılı geçmiş),
**Namaz senenamasy** (2026-12-25'e kadar "Imsakiýe"; seçili yerin aylık vakit tablosu, bu yıl ve gelecek yıl) ve **Dini günler**
(mübarek geceler ve bayramlar, Ümmü'l-Kura). Hepsi yalnız cihazda. Dördüncü kutu **Tesbih**
sekmesine kısayoldur.

Alt menü (yalnız simgeler): **Kitaphana · Tesbih · Sazlamalar** (Hasaplar sekmesi 2026-12-24'te
kaldırıldı). Tesbih: büyük boncuğa dokunarak sayma, 33/99/100 turlar, titreşim (bkz. `docs/TESBIH.md`).
Sazlamalar'da tema, indirilen seslerin yönetimi ve kaynak/gizlilik bilgisi bulunur.
Ayrıntılar: [HASAPLAR](docs/HASAPLAR.md).

Ses: beş kârinin MP3Quran tam-sure kayıtları (5 × 114 sure). Ses APK içinde değildir;
kullanıcı bir sureyi kendisi indirmeyi seçtiğinde Google Drive'dan ZIP olarak gelir,
SHA-256 ile doğrulanır, cihazda saklanır ve resmî ayet zamanlamalarıyla çevrimdışı çalınır.
Ayrıntılar: [OFFLINE_AUDIO](docs/OFFLINE_AUDIO.md), [MP3QURAN_PIPELINE](docs/MP3QURAN_PIPELINE.md).

## Geliştirme ve denetim

Flutter 3.47.7 stable / Dart 3.13.5, Android JDK 17. SDK sürümünü değiştirirken
CI ve native eklenti uyumluluğunu birlikte denetleyin.

```sh
flutter pub get
python3 tools/release/release_readiness.py
python3 tools/check_full_content.py
python3 -m unittest discover -s test -p 'test_*.py'
flutter analyze
flutter test
flutter build apk --debug
flutter run
# Web fontları/CDN bağımlılığı olmadan yerel derleme:
flutter build web --no-web-resources-cdn
```

`check_full_content.py` çevrimdışı dondurulmuş kaynakları kullanır: Python standart
kütüphanesi ve sistem `openssl` yeterlidir. `--pdf-extraction` ayrı ve isteğe bağlı
bir denetimdir; sahibin orijinal PDF'sini ve Poppler `pdftotext` ister, CI bunu
çalıştırmaz. Font/şekillendirme ve veri yeniden üretim araçlarının ayrı bağımlılıkları
vardır (`fonttools`, `uharfbuzz`, gerektiğinde `pymupdf`); salt denetim için eski/kısmi
üreticileri tam veri paketinin üzerine çalıştırmayın.

Debug Android paketi `tm.kuran.kitaphanasy.debug`'dır; eski demo ve gerçek release
kurulumunun üstüne yazmaz. Release imza bilgisi yoksa AAB imzasızdır, debug anahtarı
ile gizlice imzalanmaz. Telefon kurulumu ve görsel onay ayrı bir entegrasyon adımıdır.

## Mimari

- [Giriş noktası](lib/main.dart) ve [uygulama kabuğu](lib/app/app.dart).
- [Kitap alan modeli](lib/library/domain/book.dart),
  [repository](lib/library/data/book_repository.dart),
  [kütüphane sunumu](lib/library/presentation/library_page.dart).
- [Okuyucu veri katmanı](lib/reader/data/reader_data.dart),
  [okuyucu sunumu](lib/reader/presentation/reader.dart),
  [sure açılışı](lib/reader/presentation/surah_opening.dart),
  [yerel tercihler](lib/reader/settings/reader_preferences.dart).
- Uygulama kabuğu ve alt menü: [app](lib/app/app.dart), [Hakkında](lib/app/about_dialog.dart);
  [Sazlamalar](lib/settings/settings_page.dart);
  Kaza hasaby: [model](lib/trackers/domain/tracker.dart), [depolama](lib/trackers/data/tracker_book.dart),
  [ekran](lib/trackers/presentation/kaza_page.dart).
- Namaz wagtlary: [tablo ve hesap](lib/prayer_times/domain/prayer_timetable.dart),
  [kart](lib/prayer_times/presentation/prayer_times_card.dart),
  üretici `tools/namaz_wagtlary/build_wagtlar.py`.
- Ses: [denetleyici](lib/audio/quran_audio_controller.dart) (seçim/kuyruk durumu),
  [katalog](lib/audio/audio_catalog.dart), [doğrulamalı indirme](lib/audio/audio_download.dart),
  [yerel oynatıcı](lib/audio/audio_playback.dart), [Türkmençe hata türleri](lib/audio/audio_failure.dart).
- `assets/data/`: uygulama verileri; `assets/fonts/`: çevrimdışı fontlar;
  `assets/sources/`: dondurulmuş yanıtlar, kaynak hash'leri ve kontrol raporları.
- `tools/`: içerik edinme/doğrulama araçları; `tools/mp3quran/`: ses kataloğu hattı;
  `tools/release/`: ürün kimliği/ikon/yayın denetimi; `tools/legacy/`: çalıştırılmayan eski betikler.
- `docs/`: mimari, yayın, gizlilik ve içerik kuralları
  ([OKUYUCU_KURALLARI](docs/OKUYUCU_KURALLARI.md), [mühendislik değerlendirmesi](docs/ENGINEERING_REVIEW.md)).
- `android/`, `ios/`, `web/`: aynı ürünün native/web kabukları.

## Gizlilik ve çevrimdışı çalışma

Okuma için hesap, backend, analitik, reklam, uzaktan font veya içerik indirmesi
gerekmez. Yerel okuma tercihleri/son konum, yer imleri ve kaza hasaby cihazda tutulur; uygulamayı
silmek bu yerel veriyi kaldırır. Android release manifesti yalnız **INTERNET** izni
ister: tek ağ isteği, kullanıcının seçtiği ses indirmesidir (Google Drive; IP adresi ve
teknik istek bilgileri Google'a ulaşır). Birleşik pakette ses oynatıcının (media3) eklediği
olağan `ACCESS_NETWORK_STATE` izni de vardır. `tools/release/release_readiness.py` kaynak
manifestlerde beklenmeyen izinleri reddeder.
Android uygulama yedekleme kapalıdır; Android 12+ bulut/cihaz aktarım kuralları yerel
veri alanlarını dışlar. OEM davranışı ayrıca cihazda doğrulanmalıdır.
iOS yedekleme davranışı Android ile aynı varsayılmaz; cihazdaki yerel tercihler OS
yedeğine dahil olabilir, yayın öncesi gizlilik açıklaması buna göre incelenir.

Web ilk yüklemesi bir sunucu gerektirir; sunucunun erişim günlükleri kendi gizlilik
kapsamıdır. Offline PWA önbelleği/tüm tarayıcılarda kurulum garantisi verilmez.
Yayımlanan politika: [site/privacy.html](site/privacy.html) →
https://gurbanowgadam.github.io/kuran-kitaphanasy/privacy.html (GitHub Pages, `pages.yml`).
Ayrıntılı gerekçe: [docs/PRIVACY.md](docs/PRIVACY.md).

## Kaynaklar ve izinler

- Arapça okuma: Diyanet'in halka açık Kur'an istemcisi/API'si,
  `https://kuran.diyanet.gov.tr/`; metin grubu 4. Ham/çözümlenmiş yanıtlar ve SHA-256
  kayıtları `assets/sources/diyanet-reading/` içinde korunur.
- Türkmençe meal, sure girişleri ve notlar: sahibin sağladığı
  `kurany_kerim_turkmen_dilinde.pdf`; çıkarım ve kaynak izleri
  `assets/sources/full-content-manifest.json` ve ilgili PDF denetim raporlarındadır.
- Arapça font: Diyanet `KuranIsaretler.ttf`/Amasya tabanlı paket fontları; içerik/font
  kapsam raporları `assets/sources/` içinde. Metin/font kapsam denetimi insanî/dinî
  doğruluk onayı yerine geçmez.
- Noto Serif: Google Fonts, SIL OFL 1.1; paket lisansı `assets/fonts/NotoSerif-OFL.txt`.
- Ürün ikonu: Flutter MaterialIcons `Icons.auto_stories_outlined` gerçek glifi;
  Apache 2.0 bildirimi `assets/branding/MaterialIcons-LICENSE.txt`.

Sahibi, kaynakları doğruladığını ve gerekli yayın/yeniden dağıtım izinlerini
sağladığını beyan etmiştir. Bu beyan bağımsız hukukî onay veya burada uydurulmuş bir
lisans değildir. İzin belgeleri ve kapsamı (metin, meal, font, mobil/web dağıtım,
mağazalar, bölgeler) sahibi tarafından saklanır ve yayın öncesinde kontrol edilir.
Kaynağa erişilebilirlik tek başına yeniden dağıtım izni sayılmaz.

## İkon ve yayın

[İkonun tekrar üretilmesi](assets/branding/README.md),
[imzalama ve native hazırlık](docs/NATIVE_RELEASE.md),
[yayın kontrol listesi](docs/RELEASE_CHECKLIST.md),
[Play Console adım adım rehberi](docs/play-store/PLAY_CONSOLE_GUIDE.md).

GitHub CI analiz, Flutter testleri, dondurulmuş içerik denetimi ve debug APK üretir.
İmzalı AAB yalnız manuel istek ve sahibin `production` ortam sırlarıyla üretilir;
akış hiçbir mağazaya yükleme yapmaz. iOS kabuğu Flutter ile üretildi, fakat Linux'ta
iOS derlemesi/cihaz testi yapılamaz: macOS/Xcode ve gerçek cihaz kontrolü gerekir.
