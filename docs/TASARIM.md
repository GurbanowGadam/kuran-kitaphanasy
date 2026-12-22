# Tasarım sistemi (arayüz tutarlılığı)

Durum: 2026-11-29. Sahibin şikâyeti: her bölümün kendi rengi, yazı boyutu ve ikon
boyutu vardı (namaz kartı lacivert, Kuran kartı krem-beyaz, raf açık mavi, Hasaplar
gri-mavi; 10–24 arası 13 farklı yazı boyutu; üç sayfanın başlığı üç farklı).
Çözüm: tek kaynak `lib/app/app_theme.dart` + ortak parçalar `lib/app/app_ui.dart`.

## Kurallar

Yeni ekran veya bileşen yazarken **sabit renk, `fontSize`, köşe yarıçapı veya boşluk
yazılmaz**; aşağıdaki değerler kullanılır. Test: `test/design_system_test.dart`.

### Renk (`context.palette`, `context.colors`)

| Rol | Açık | Koyu | Nerede |
|---|---|---|---|
| Sayfa zemini (`surface`) | `#FAF7EF` | `#142320` | her sayfa |
| Kart (`palette.card`) | `#FFFDF7` | `#1B302B` | tüm kartlar, alt sayfalar, diyaloglar, alt menü |
| Kart çizgisi (`palette.cardBorder`) | `#E2DDD0` | `#2D4741` | kart kenarı, ayırıcılar |
| Marka yeşili (`primary`) | `#174E40` | `#B7D7C8` | düğmeler, ikonlar, bölüm etiketleri, ilerleme |
| Altın vurgu (`palette.accent`) | `#8A5D0A` (koyu altın) | `#E3C27A` | namaz kartındaki vurgular (geri sayım, seçili vakit, Hicri tarih) |

Namaz kartı da sıradan bir `AppCard`'dır (sahip, 2026-11-29: "diğer kartlar gibi"):
aynı zemin, kenarlık ve köşe; yazılar normal yazı renkleri. Ayrı "öne çıkan kart"
rengi yoktur. Altının kart zeminindeki kontrastı test edilir (≥4,5).

### Yazı ölçeği (6 boyut, `context.text`)

| Stil | Boyut | Rol |
|---|---|---|
| `titleLarge` | 22 / 700 | sayfa başlığı, ana kitap adı |
| `titleMedium` | 18 / 600 | bölüm, alt sayfa ve diyalog başlığı |
| `titleSmall` | 16 / 600 | kart ve liste öğesi başlığı, okuyucu üst çubuğu |
| `bodyLarge` / `bodyMedium` | 16 / 14 | metin, liste satırı |
| `bodySmall` | 12, soluk | ikincil satır, alt yazı |
| `labelLarge` / `labelMedium` / `labelSmall` | 14 / 12 / 11 | düğme, yoğun etiket, üst etiket |

İstisna (bilerek): Kuran metni, meal, okuma görünümleri (Açyk/Krem/Garaňky), sure
açılışları, secde işaretleri, kapak çizimleri, namaz kartındaki geri sayım (20) ve
ses çubuğundaki saat (10). Sure listesindeki bakır vurgu sure açılışıyla aynı tondadır.

### Boşluk, köşe, ikon

- Boşluk (`Gap`): 4 · 8 · 12 · 16 · 24. Sayfa kenarı 16, kartlar arası 12,
  bölüm etiketi üstü 24.
- Köşe (`Radii`): kontrol 12 · kart 16 · alt sayfa / diyalog 20 (`Radii.sheet`).
- İkon (`IconSizes`): 18 düğme içi · 22 başlık, liste ve tek başına ikon düğmesi ·
  28 (ayrılmış; şu an kullanılmıyor). Alt menü 24.

### Ortak parçalar (`app_ui.dart`)

- `AppPageHeader` — Kitaphana, Hasaplar, Sazlamalar: 60 px, ikon + başlık + isteğe
  bağlı düğme, tam genişlik ayırıcı; başlık kaymaz (sabit).
- `AppCard` — tek kart görünümü (kart rengi, ince kenar, 16 köşe).
- `SectionLabel` — kart grubunun üstündeki küçük yeşil etiket ("Namaz we oraza",
  Sazlamalar bölümleri).
- `SheetTitle` — alt sayfa başlığı.
- `SheetGrabber` — açıkken rengi değişebilen alt sayfada (okuyucu Sazlamalar) elle çizilen tutamaç.

### Alt sayfalar (tek standart, 2026-12-23)

Her alt sayfa tema üzerinden aynı görünür (`bottomSheetTheme`): üst köşeler 20,
`Clip.antiAlias` (renkli iç içerik köşeyi bozmaz), üstte 36×4 tutamaç. Okuyucu
sayfaları arka planı okuyucu temasının `surface` rengiyle verir. Ses dinleme paneli
alt çubukla aynı renktedir (`readingChrome`), açılınca üst köşeleri yuvarlanır.

Okuma görünümleri de `themeFromScheme` ile aynı temadan kurulur (`reading_look.dart`);
böylece okuyucudaki menü ve düğmeler aynı ölçeği alır.
