@AGENTS.md

# Kuran Kitaphanasy — Claude çalışma kuralları

Sahip: Gurbanov Gadam (Türkçe yazışır). Uygulama arayüzü **Türkmençe**. Sahiple
Türkçe konuş; kullanıcıya görünen her metin Türkmençe olmalı (hata mesajları dahil).

## Ürün özeti

Flutter (3.47.7 / Dart 3.13.5) çevrimdışı Kur'an okuyucu: 114 sure, 6236 ayet,
604 okuyucu sayfası (605 kaynak grubu; ilk iki grup birleşik), Arapça (Diyanet
textGroup 4) + Türkmençe meal (sahibin PDF'i), notlar, secde işaretleri, yer imleri.
Ses: MP3Quran kaynaklı tam-sure kayıtları, Google Drive'dan kullanıcı isteğiyle
indirilir, SHA-256 ile doğrulanır, yerelde ayet zamanlamalarıyla çalınır.
Kitaphana'da Kurany Kerim'in altında "Namaz we oraza" rafı: Müftülüğün Namaz kitaby (2013)
ve Oraza kitaby (2019), PDF'ten üretilmiş, çevrimdışı. (Hadis yer tutucusu ve Risale-i Nur
2026-11-27'de kaldırıldı.)

## Mimari harita

- **Tasarım sistemi:** `lib/app/app_theme.dart` (palet, 6 boyutlu yazı ölçeği, `Gap`/`Radii`/`IconSizes`)
  + `lib/app/app_ui.dart` (`AppPageHeader`, `AppCard`, `SectionLabel`, `SheetTitle`). Arayüzde sabit
  renk/`fontSize`/köşe yazma; okuma içeriği hariç. Ayrıntı: docs/TASARIM.md
- `lib/main.dart` → `lib/app/app.dart` (tema, alt menü Kitaphana·Tesbih·Sazlamalar, Library↔Reader
  `IndexedStack`, ilk kare erteleme, paylaşılan `QuranAudioController`); `lib/app/about_dialog.dart`
- `lib/trackers/{domain,data,presentation}` — "Kaza hasaby" (Kitaphana → Gurallar; Hasaplar sekmesi ve
  pano yedeği 2026-12-24'te kaldırıldı, kaza dışı takipler yüklemede silinir); katı JSON şeması (v3),
  bozuk kayıt üzerine yazılmaz. Anahtar `kuran_kitaphanasy.trackers` değişmemeli. Ayrıntı: docs/HASAPLAR.md
- Gurallar (`lib/library/presentation/library_page.dart` `LibraryTool`): Kaza hasaby, Namaz senenamasy (eski adı Imsakiýe)
  (`prayer_times/presentation/monthly_times_page.dart`), Dini günler (`domain/religious_days.dart`)
- `lib/prayer_times/{domain,presentation}` — Kitaphana üstündeki açılır "Namaz wagtlary" kartı;
  `assets/namaz_wagtlary/wagtlar.json` (Aşgabat=Ahal + 5 welaýat × 366 gün, UTC+5; ham `namaz_wagtlary/` git dışı), üretici
  `tools/namaz_wagtlary/build_wagtlar.py`; Hicri tarih Ümmü'l-Kura tablosu
  `hijri_umalqura.json` (1440–1500, üretici `build_hijri.mjs`). Türkmenistan dışı: konum (yaklaşık,
  kendi `LocationManager` kanalı) + GeoNames şehir listesi `cities.json` (`build_cities.py`) +
  `adhan_dart` hesabı (`domain/prayer_place.dart`, `location/`). Ayrıntı ve açık konular: docs/NAMAZ_WAGTLARY.md
- `lib/prayer_times/alerts/` — namaz vakti bildirimleri (`flutter_local_notifications`, 14 günlük
  plan, ses kanalları, Anna seçenekleri); izinler POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM,
  RECEIVE_BOOT_COMPLETED. Ayrıntı: docs/BILDIRISLER.md
- `lib/tesbih/{domain,data,presentation}` — Tesbih sekmesi (zikir sayacı, turlar, titreşim);
  anahtar `kuran_kitaphanasy.tesbih`. Ayrıntı: docs/TESBIH.md
- `lib/settings/settings_page.dart` — tema, indirilen sesler, hasap yedeği (pano), Hakkında
- `lib/library/{domain,data,presentation}` — kitap kataloğu, `BookRepository`
- `lib/books/{domain,data,presentation}` — raf kitapları (`assets/kitaplar/<id>/book.json` + Arapça/foto
  görüntüleri, fail-closed, sayfa/mazmun/arama/dipnot okuyucusu, route ile açılır). Ham PDF git dışı:
  `~/kuran-kitaphanasy-kaynak/namaz/`. Üretici `tools/kitaplar/build_book.py` (PyMuPDF). Ayrıntı: docs/KITAPLAR.md
- Risale-i Nur askıda: `tools/risale/` + `assets/risale/` depoda, pakette değil. docs/RISALE.md
- `lib/reader/data/reader_data.dart` — 10 JSON dataset'i yükler, **fail-closed** doğrular, indeksler
- `lib/reader/presentation/reader.dart` + `part` dosyaları (`reader_content`, `reader_bookmarks`,
  `reader_audio`, `reader_search`, `../settings/reader_settings_sheet`) — tek büyük `_ReaderState`
- `lib/reader/domain/quran_search.dart` + `presentation/quran_search_sheet.dart` — Türkmençe
  meal/düşündiriş araması (Arapça yok). Ayrıntı: docs/KURAN_ARAMA.md
- `lib/reader/presentation/quran_navigation_sheet.dart` + `domain/quran_juz.dart` — Süreler·Paralar·Sahypa
  paneli; cüz = basılı sayfa 20n−19 (Diyanet düzeni). Ayrıntı: docs/KURAN_GEZINME.md
- "Mushaf" görünümü (PDF sayfa resimleri) 2026-12-24'te sahibin isteğiyle **kaldırıldı** (kod + `assets/mushaf/`
  silindi, pakette yok; kayıtlı `mushaf` modu 'both' açılır). Geri getirmek için: üretici
  `tools/mushaf/build_mushaf.py` duruyor, kod/resimler git geçmişinde (63f0b5d, 636b681). Ayrıntı: docs/MUSHAF.md
- `lib/reader/settings/reader_preferences.dart` — sürümlü tercih şeması, `PreferenceWriter` (debounce)
- `lib/audio/` — `quran_audio_controller` (seçim/kuyruk durumu), `audio_catalog` (tam-sure
  modeli + doğrulama), `audio_download` (akışlı indirme, artımlı SHA-256, atomik kurulum),
  `audio_playback` (just_audio klip kuyruğu), `audio_failure` (tek Türkmençe hata kaynağı).
  Kullanıcıya yalnız `AudioFailure.message` gösterilir; teknik ayrıntı `errorDetail`'de.
  Depolama anahtarı `quran_audio/mp3quran-0.0.1/...` değişmemeli (indirilmiş sesler kaybolur).
- Testlerde ses sahteleri ve fikstürleri: `test/audio_fakes.dart`
- Kök `lib/library.dart`, `lib/reader_data.dart`, `lib/surah_opening.dart` yalnız uyumluluk export'ları
- Performans kararları ve ölçüm yöntemi (profile APK'sı Play kimliğini kullanır, telefona kurma!):
  docs/PERFORMANS.md
- `tools/` içerik edinme/doğrulama (Python), `tools/mp3quran/` ses kataloğu hattı,
  `tools/release/` ürün kimliği/ikon/yayın denetimi, `tools/legacy/` ÇALIŞTIRILMAZ
- `assets/data/` çalışma verisi, `assets/sources/` dondurulmuş kaynak kanıtları + hash'ler

## Değişmez kurallar (kırma)

1. **Kutsal metin dokunulmazdır.** `assets/data/{verses,translations,footnotes,surah_*}.json`
   ve `assets/sources/` elle düzenlenmez, normalize edilmez, yeniden çevrilmez, meal
   grupları bölünmez. Değişiklik yalnızca `tools/` üreticileriyle ve sahibin açık
   onayıyla yapılır; ardından `python3 tools/check_full_content.py` geçmelidir.
2. **Fail-closed.** Eksik/bozuk veri tahmini içerikle doldurulmaz; Türkmençe hata +
   "Täzeden synanyş" gösterilir. Ses dosyası hash'i tutmuyorsa çalınmaz.
3. Gizlilik: hesap, analitik, reklam, uzaktan font yok. (İzinli: INTERNET, bildirim izinleri — 2026-11-30;
   ACCESS_COARSE_LOCATION, yalnız cihazda — 2026-12-23.) Yeni ağ isteği/SDK/izin
   eklemek `docs/PRIVACY.md`, uygulama içi gizlilik metni ve `tools/release/release_readiness.py`
   güncellemesi gerektirir — sahibe sor.
4. `~/kurany-kerim-demo` salt okunur referanstır.
5. Push yok, mağaza yüklemesi yok, imza anahtarı üretme/okuma yok.

## İş akışı

- Önce test (davranışı kilitleyen başarısız test → düzeltme). Widget testleri `Key(...)`
  ile bulur; mevcut key'leri yeniden adlandırma.
- Her değişiklikten sonra (ilgili olanlar):
  ```sh
  flutter analyze
  flutter test                      # ~1 dk; tek dosya: flutter test test/x_test.dart
  python3 tools/release/release_readiness.py # android/ios/web/pubspec kimliği değişince
  python3 tools/check_full_content.py # assets/ veya tools/ değişince
  python3 -m unittest discover -s test -p 'test_*.py'
  ```
- Sonra yalnızca kendi değiştirdiğim dosyalarla yerel commit (`git add <dosyalar>`,
  asla `git add -A`). Başkasının commit edilmemiş işini sessizce commit'leme.
- `reports/`, `artifacts/`, `releases/`, `build/`, `.hermes/` git dışıdır; oraya
  kanıt koyabilirim ama commit'lemem.
- Belgeler: yeni olgu → ilgili `docs/*.md`. Eski sürüme ait belgeyi silmek yerine
  "TARİHSEL" diye işaretle. README'yi gerçek davranışla uyumlu tut.

## Bilinen teknik borç (öncelik sırası; ayrıntı: docs/ENGINEERING_REVIEW.md)

1. Google Drive'ın HTML onay sayfasını kazıyarak indirme kırılgan (kota/format değişimi).
2. CI Python birim testlerinin çoğunu çalıştırmıyor.
3. `mode`/`alignment` string; enum değil. `_ReaderState` çok büyük.

## Yayın durumu (Google Play)

- Yayıncı adı "Kuran Kitaphanasy", destek `kurankitaphanasy@gmail.com`, kişisel geliştirici
  hesabı (üretimden önce 12 test kullanıcısı × 14 gün kapalı test zorunlu).
- Gizlilik politikası: `site/privacy.html` → GitHub Pages (`.github/workflows/pages.yml`).
  Ağ/izin/SDK değişirse bunu, `docs/PRIVACY.md`'yi ve uygulama içi Hakkında metnini birlikte güncelle.
- Adım adım yol ve form cevapları: `docs/play-store/PLAY_CONSOLE_GUIDE.md`. Her yüklemede
  `pubspec.yaml` versionCode (`+N`) artar.
