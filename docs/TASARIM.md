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
| Öne çıkan kart (`heroTop/heroBottom`) | `#EEF6F1 → #DEECE4` (açık mint) | `#1D5546 → #113A30` | yalnız namaz vakti kartı |
| Kart üstü yazı (`onHero` / `onHeroMuted`) | `#10392F` / `#3F5C51` | `#FFFFFF` / `#B6D0C5` | namaz kartı |
| Altın vurgu (`palette.accent`) | `#8A5D0A` (koyu altın) | `#E3C27A` | namaz kartındaki vurgular |

Namaz kartı temaya uyar (sahip, 2026-11-29: "açık temada açık, koyu temada koyu"):
açık temada açık mint zemin + koyu yeşil yazı + koyu altın, koyu temada koyu yeşil +
beyaz yazı + sıcak altın. Kart üstü yazı ve vurgu kontrastı test edilir (≥7 ana yazı,
≥4,5 ikincil yazı ve altın).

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
açılışları, secde işaretleri, kapak çizimleri, namaz kartındaki geri sayım (26) ve
ses çubuğundaki saat (10). Sure listesindeki bakır vurgu sure açılışıyla aynı tondadır.

### Boşluk, köşe, ikon

- Boşluk (`Gap`): 4 · 8 · 12 · 16 · 24. Sayfa kenarı 16, kartlar arası 12,
  bölüm etiketi üstü 24.
- Köşe (`Radii`): kontrol 12 · kart 16 · öne çıkan kart / alt sayfa / diyalog 20.
- İkon (`IconSizes`): 18 düğme içi · 22 başlık, liste ve tek başına ikon düğmesi ·
  28 öne çıkan kart. Alt menü 24.

### Ortak parçalar (`app_ui.dart`)

- `AppPageHeader` — Kitaphana, Hasaplar, Sazlamalar: 60 px, ikon + başlık + isteğe
  bağlı düğme, tam genişlik ayırıcı; başlık kaymaz (sabit).
- `AppCard` — tek kart görünümü (kart rengi, ince kenar, 16 köşe).
- `SectionLabel` — kart grubunun üstündeki küçük yeşil etiket ("Namaz we oraza",
  Sazlamalar bölümleri).
- `SheetTitle` — alt sayfa başlığı.

Okuma görünümleri de `themeFromScheme` ile aynı temadan kurulur (`reading_look.dart`);
böylece okuyucudaki menü ve düğmeler aynı ölçeği alır.
