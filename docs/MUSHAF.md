# Mushaf görnüşi — KALDIRILDI (2026-12-24)

Sahibin isteğiyle ("şimdilik kaldır, sonra detaylı araştıracağız") Mushaf görünümü
uygulamadan tamamen çıkarıldı:

- Menüde `mode-mushaf` yok; `lib/reader/presentation/mushaf_page.dart` ve okuyucudaki
  mushaf dalları silindi. Kayıtlı tercih `mode: mushaf` "Arapça + Türkmençe" açılır.
- `assets/mushaf/` (605 WebP, ~34 MB + manifest) depodan ve `pubspec.yaml`'dan silindi:
  gizlemek yetmezdi, resimler APK'da kalır ve dağıtılmış olurdu (hak kararı açık).
  İndirme boyutu yeniden ~6 MB.
- Geri getirme: üretici `tools/mushaf/build_mushaf.py` ve testi duruyor (manifest testi
  resimler yokken atlanır); kod ve resimler git geçmişinde: 63f0b5d (görünüm), 636b681
  (resimler + baskı kırmızısı). Önce yeniden dağıtım izni araştırılmalı.

Aşağısı TARİHSEL.

---

# Mushaf görnüşi (2026-12-23)

Okuyucunun sağ üstündeki görünüm menüsüne (`mode-dropdown`) dördüncü seçenek
**Mushaf** (`mode-mushaf`) eklendi. Seçilince her okuyucu sayfası, basılı
mushafta olduğu gibi tek parça resim olarak gösterilir: ekrana sığdırılır,
iki parmakla büyütme kapalıdır, Arapça ve Türkmençe metin katmanı yoktur.
İlk okuyucu sayfası (Fatiha + Bakara başı) iki sayfa yan yana (sağdan sola).
Sayfa çevirme, yer imine gitme ve gezinme paneli aynen çalışır; arama sonucu
açılınca meal görünsün diye görünüm "Arapça + Türkmençe"ye döner.

## Kaynak ve üretim

- Kaynak: `assets/data/pages.json` → `source.path` (sahibin Arapça mushaf PDF'i,
  Adobe InDesign vektör PDF, 616 sayfa, git dışı). SHA-256 pages.json'daki ile
  tutmazsa üretici durur.
- `tools/mushaf/build_mushaf.py`: her `pdfPage` pdftoppm ile 140 dpi
  (1048×1516) çizilir, 16 renge indirilir (titreşimsiz), kayıpsız WebP.
  Palet = sayfanın 15 ana rengi (MEDIANCUT) + baskıdaki tam kırmızı
  (223, 28, 64). Düz 16 renk MEDIANCUT kırmızıyı pembeye/griye çeviriyordu
  (Allah lafzı, vakıf işaretleri); 2026-12-23'te sabit kırmızıyla yeniden
  üretildi, boyut aynı (~35 MB). Test: `test/test_mushaf_build.py`.
  Metin yeniden yazılmaz, kesilmez. `--check` dosyaları manifest hash'leriyle
  karşılaştırır.
- Çıktı: `assets/mushaf/pages/pNNN.webp` (NNN = PDF sayfası; okuyucu "Sahypa N"
  = PDF sayfası N+2) ve `assets/mushaf/manifest.json`.
- Aşağı-yukarı okumada mushaf sayfalarının altında "Sahypa N" yazısı yok (basılı
  sayfa numarası resimde zaten var; sahip 2026-12-23); sayfalar arası çizgi kalır.
- Fail-closed: resim yoksa Türkmençe "Mushaf sahypasy ýüklenmedi…" (`mushaf-missing`).

## Kararlar

1. **Boyut (sahip kararı 2026-12-23):** resimler uygulamanın içinde ve git'te.
   605 sayfa ≈ 35 MB; WebP zaten sıkıştırılmış olduğundan Play indirmesi de
   ≈35 MB artar (~6 → ~40 MB). İndirme paketi ve kaldırma reddedildi
   ("mushaf isteyen olacak").
   Reddedilen alternatifler: metinden mushaf oluşturmak (~0,1 MB) — satır
   bilgisi hiçbir kaynakta yok, PDF'in hattı Süleyman Feyzullahoğlu (bizim
   font Shaikh Hamdullah), Flutter'da keşide yok; hafızın güvendiği satır
   düzeni tutmaz. 120 dpi (~29 MB) harekeleri bulanıklaştırır; ≤8 renk
   kırmızıyı yok eder.
2. **Hak (açık):** sayfa düzeni/hat (Diyanet mushafı, Süleyman Feyzullahoğlu hattı) için
   yeniden dağıtım izni belgelenmedi; bkz. `TELIF_HAKLARI_INCELEMESI.md`.
   Play'e yüklemeden önce karar gerekir.
