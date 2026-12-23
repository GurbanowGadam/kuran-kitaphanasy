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
  Metin yeniden yazılmaz, kesilmez. `--check` dosyaları manifest hash'leriyle
  karşılaştırır.
- Çıktı: `assets/mushaf/pages/pNNN.webp` (NNN = PDF sayfası; okuyucu "Sahypa N"
  = PDF sayfası N+2) ve `assets/mushaf/manifest.json`.
- Fail-closed: resim yoksa Türkmençe "Mushaf sahypasy ýüklenmedi…" (`mushaf-missing`).

## Açık kararlar (sahip)

1. **Boyut:** 605 sayfa ≈ 35 MB; APK/AAB bu kadar büyür. Şimdilik resimler
   git dışı (`.gitignore`), yalnız manifest ve üretici git'te. Seçenekler:
   pakete koymak, ya da sesler gibi isteğe bağlı indirme paketi yapmak.
2. **Hak:** sayfa düzeni/hat (Diyanet mushafı, Shaikh Hamdullah hattı) için
   yeniden dağıtım izni belgelenmedi; bkz. `TELIF_HAKLARI_INCELEMESI.md`.
   Play'e yüklemeden önce karar gerekir.
