# Namaz wagty bildirişleri

Durum: 2026-11-30 (ilk sürüm, sahip test edip tartışacak). Örnek: sahibin gönderdiği
"Sesli Vakit Uyarısı" ve ses seçimi ekranları.

## Kullanıcı için

- İlk açılışta (Kitaphana ekrana geldikten sonra) **bir kez** bildirim izni sorulur.
- Ayarlar: namaz kartındaki zil düğmesi veya Sazlamalar → Namaz wagtlary → Wagt bildirişleri.
- Her vakit (7'si): aç/kapa düğmesi; açılınca "Bu gün 13:30 · öňünden 13:00",
  **Wagt girende** sesi, **Wagtyndan öň** sesi, **Näçe minut öň** (5–120, 5'er).
- Ses seçenekleri: Öçük (bu uyarı gelmez) · Sessiz (bildirim gelir, ses yok) · Ulgam sesi ·
  Ses 1–3 (dinlenebilir; seçim anında kaydedilir, sayfa açık kalır).
  Sahip seçimi (2026-12-06): Ses 1 = sahibin verdiği `ses_1.mp3`, Ses 2 = arp motifi,
  Ses 3 = celesta tınısı. Eski kayıtlarda kalan Ses 4–5 "Ulgam sesi"ne düşer.
  TARİHSEL: 2026-11-30–12-06 arası Ses 1–5 sentezlenmiş yer tutucu tonlardı.
- Varsayılan (sahip, 2026-11-30): Ertir, Öýle, Ikindi, Agşam, Ýassy açık; **vaktinde ve
  30 dakika önce**, ikisi de Ulgam sesi. Agyz beklemek ve Gün dogýar kapalı.
  Ayar şeması sürüm 2: sürüm 1 kayıtlarında hiç dokunulmamış (eski varsayılana eşit) satırlar
  "önce" uyarısını alır; kullanıcının değiştirdiği satırlar korunur.
- **Juma namazy** (sahip, 2026-11-30): ayrı bölümde, cami ikonlu **tek satır**; diğer
  vakitlerle aynı kontroller (aç/kapa, Wagt girende, Wagtyndan öň, Näçe minut öň; varsayılan
  açık, vaktinde + 30 min önce, Ulgam sesi). Cuma günü Öýle'nin yerini alır: Öýle ayarları o
  gün uygulanmaz; Juma kapalıysa o saatte hiçbir bildirim gelmez. Satırda "Indiki Anna 13:30 ·
  öňünden 13:00". Eski iki anahtar (v1–v2) dönüştürülür: "ses bolmasyn" açıksa Juma kapalı,
  hatırlatma dakikası Juma'nın "öň" dakikası olur. Şema sürüm 3.
- **Bildiriş paneli** (sahip, 2026-11-30): "Bildiriş panelinde hemişe görkez" anahtarı
  (varsayılan kapalı). Açıkken panelde sessiz bir satır: "Ikindi 16:20" (sahip: "Indiki wagt" yazısı yok) ·
  il adı + Android'in çizdiği geri sayım (uygulama açık olmadan, pilsiz). Her vakitte
  zamanlanmış alarm satırı bir sonrakine çevirir; her satır kendi süresi dolunca kaybolur
  (`timeoutAfter`), panelde hep tek satır kalır. Cuma öğlesi "Juma namazy". İkon: uygulama
  ikonunun açık kitabı, tek renk (`res/drawable/ic_stat_app.xml`). Ayrı sessiz kanal
  `namaz_wagty_panel`. Ön plan servisi yok (Play gerekçesi gerekmez), yeni izin yok.
  Sınırlar: Android 14+ kullanıcı kaydırarak kapatabilir (bir sonraki vakitte döner);
  alarm izni yoksa geçiş birkaç dakika gecikebilir; 14 gün ufku.
- Bildirim: başlık "Öýle 13:30", metin "Wagt girdi · Aşgabat şäheri" / "30 minut galdy · …";
  cuma: "Juma namazy 13:30" / "30 minut galdy · …" (id yuvası 7).
- İzin yoksa sayfanın üstünde Türkmençe uyarı + "Rugsat ber". Tam zamanlı alarm izni yoksa
  ("Alarmlar we ýatlatmalar", Android 12+) uyarı: bildirimler birkaç dakika gecikebilir.

## Teknik

- `lib/prayer_times/alerts/`: `prayer_alerts.dart` (saf: ayarlar, JSON, 14 günlük plan, sabit
  id = gün·32 + vakit·3 + tür), `prayer_alerts_controller.dart` (yükle/kaydet `_namaz_bildiris`,
  ilk açılışta izin, ön plana dönüşte izinleri yeniden oku + yeniden planla, 400 ms debounce),
  `prayer_notifier.dart` (`flutter_local_notifications` 22.x; ses başına bir Android kanalı —
  kanalın sesi sonradan değişmez), `prayer_alerts_sheet.dart` (arayüz).
- Saat: Türkmenistan duvar saati − 5 sa = UTC anı; `tz.UTC` ile kurulur (saat dilimi veritabanı
  yüklenmez). İl, namaz kartındaki seçimdir; değişince yeniden planlanır.
- **Fark planlama (2026-12-25, performans):** eklenti her `zonedSchedule`'da kayıtlı tüm
  bildirimleri Gson ile okuyup yazıyor (O(n²), Android ana iş parçacığı). Sürecin ilk planı eskisi
  gibi tam (hepsini iptal + yeniden kur; zorla durdurma alarmları siler ve süreci de bitirir).
  Aynı süreçte sonraki planlar (ön plana dönüş, ayar) yalnız farkı uygular: her bildirimin
  `payload`'ı imzasıdır (zaman, metin, kanal, kesin/kesin değil; `alerts/notification_diff.dart`),
  bekleyenlerle karşılaştırılır; değişmeyene dokunulmaz, yalnız bekleyen ve artık istenmeyen
  iptal edilir (görüntülenmiş bildirim silinmez). Test: `test/notification_diff_test.dart`.
- 14 gün × en fazla 14 uyarı + cuma ≈ 200 alarm (Android sınırı 500). Uygulama 14 günden uzun
  açılmazsa uyarılar biter — bilinen sınır (arka plan görevi eklenmedi).
- Sesler: `tools/sounds/build_notification_sounds.py` (ffmpeg) kaynakları git dışı
  `~/kuran-kitaphanasy-kaynak/sesler/`'den SHA-256 doğrulayarak okur; baştaki sessizliği
  keser, en çok 5 sn + yumuşak bitiş, −16 LUFS → 22.05 kHz mono WAV:
  `android/app/src/main/res/raw/wagt_ses_N.wav` (kanal) + `assets/sounds/vK/` (önizleme).
  `res/raw/keep.xml` küçültmede korur.
  Kaynaklar: Ses 1 sahibin dosyası (sahip 2026-12-06: kullanımı serbest); Ses 2
  [freesound 563312](https://freesound.org/s/563312/) "harp-motif1" (DaVince21), Ses 3
  [freesound 563355](https://freesound.org/s/563355/) "Celesta Chime" (nicholasdaryl);
  ikisi de CC0 1.0 (atıf gerekmez). Freesound'un herkese açık HQ önizleme MP3'ü kullanıldı.
- Ses sürümü `alertSoundVersion` (şu an 2). Sesler değişince bu, üreticideki `VERSION` ve
  `pubspec.yaml`'daki `assets/sounds/vK/` birlikte artırılır; çünkü iki yer eski sesi saklar:
  - Android bir kanalın sesini ilk oluşturulduğu hâliyle tutar → kanal kimliği
    `namaz_wagty_sesN_vK`; eski kimlikler `retiredChannels` ile açılışta silinir.
  - just_audio önizlemede çaldığı her asset'in kopyasını yoluna göre önbellekte tutar ve
    yenilemez → önizleme yolu `assets/sounds/vK/…`. (2026-12-06 sahip telefonda önizlemede
    eski yer tutucu sesleri duydu; sebep buydu.)
- Android: izinler ve alıcılar için bkz. `docs/PRIVACY.md`; Gradle'da core library desugaring.
  Bildirim ikonu `res/drawable/ic_stat_wagt.xml` (hilal + yıldız, tek renk).
- Testler: `prayer_alerts_domain_test.dart`, `prayer_alerts_test.dart` (sahte bildirimci),
  `test_release_readiness.py` (izin listesi, `USE_EXACT_ALARM` yasak, alıcılar dışa kapalı).

## Açık konular

- Gerçek cihazda doğrulanacak: izin penceresi, tam zamanlı alarm izni ekranı, seslerin
  bildirimde çalması, telefon yeniden başlayınca uyarıların kalması.
- iOS: yapılandırılmadı (uygulama Android odaklı).
