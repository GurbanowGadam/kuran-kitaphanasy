# Kurany Kerim'de arama

Durum: 2026-12-06 (ilk sürüm; sahip: "şimdilik Türkmençe arama yeterli, Arapça henüz gerekmez,
arama detaylı olsun"). Yalnız Türkmençe meal ve düşündirişler aranır; Arapça metin aranmaz.

## Kullanıcı için

- Okuyucunun alt çubuğunda **Gözle** (büyüteç) düğmesi → arama penceresi.
- Yazdıkça sonuçlar gelir; her sonuç: süre adı + `süre:aýat` (meal grubu birden çok ayetse
  aralık), "Düşündiriş" etiketi (not sonucuysa), kaç kez geçtiği ve eşleşen sözcükler
  vurgulu kısa bir alıntı. Özet satırı: "N ýerde, jemi M gezek · terjime X, düşündiriş Y · K sürede".
- Kurallar:
  - Birden çok söz: hepsi aynı meal grubunda (ya da aynı notta) geçmeli, sıra fark etmez.
  - `"sabyr edijiler"` / `«…»`: tırnak içi, sözler bitişik ve bu sırada aranır.
  - Türkmen harfleri olmadan yazılabilir: `sure` → `süre`, `yagsy` → `ýagşy`
    (ä/a, ç/c, ň/n, ö/o, ş/s, ü/u, ý/y, ž/z eşit). **Takyk harplar** bunu kapatır.
  - Eşleşme: **Sözüň başy** (varsayılan; Türkmençe ekler yüzünden `namaz` → `namazy`,
    `namazlaryňyz`; `amaz` → `namaz` bulunmaz) · **Doly söz** · **Islendik ýeri**.
  - Kapsam: **Hemmesi · Terjime · Düşündiriş**. Süre süzgeci yalnız sözün geçtiği sureleri
    sayılarıyla listeler.
  - `2:255` (ya da `2 255`) → "aýata geç"; süre adı (`bakar`, `ali ymran`) → "süräniň başyna geç".
  - Sonuç bulunamazsa hangi ayarın aramayı daralttığı söylenir.
- Sonuca dokununca o ayetin sayfası açılır, meal grubu görünür yere kaydırılır ve aranan sözler
  sayfalarda vurgulanır. Not sonucunda not penceresi de vurgulu açılır. Yalnız Arapça kipteyse
  meal görünsün diye "Arapça + Türkmençe"ye geçilir.
- Altta "«…» bellendi · netijeler" çubuğu: dokununca arama kaldığı gibi açılır; ✕ vurguyu kaldırır.
  Arama metni ve ayarlar okuyucu açık kaldıkça hatırlanır (cihaza kaydedilmez).

## Teknik

- `lib/reader/domain/quran_search.dart` (saf Dart): `QuranSearchIndex` (ReaderData başına bir kez
  katlanmış metinler, `Expando` önbelleği), `parseQuery`, `foldText` (bir kod birimi → bir kod
  birimi; aralıklar kaynak metne birebir oturur), `searchSpans` (alıntı penceresi), `markRanges`
  (sayfa vurgusu: sözlerden biri yeter).
- Kaynak metin hiç değiştirilmez; yalnız gösterimde vurgu `TextSpan`'leri eklenir.
- Paylaşılan bir not, ilk meal grubunda bir kez listelenir.
- Arayüz: `lib/reader/presentation/quran_search_sheet.dart`; okuyucu bağlantısı
  `reader_search.dart` (`part`). Gezinti yer imi atlamasını (`jumpToBookmark`) kullanır.
- Ölçüm (masaüstü, JIT): dizin ~80 ms, arama 5–12 ms. (TARİHSEL.) 2026-12-25: `foldText` hızlandı
  (ASCII satır içi, diğer harfler bir kez katlanıp tabloda), dizin ~45 ms; gerçek veride katlama
  arka plan isolate'inde (`QuranSearchIndex.load`, panel ilk açılışta ince ilerleme çubuğu
  `quran-search-preparing`). Küçük veri (testler) eşzamanlı (`ready`). Eşdeğerlik:
  `test/text_fold_equivalence_test.dart`. Bkz. docs/PERFORMANS.md
- Testler: `test/quran_search_test.dart` (gerçek veri: `namaz` sözün başı 93, doly söz 33 meal grubu),
  `test/quran_search_reader_test.dart` (akış, not, 2:7, süre adı, Arapça kip, 320 px + büyük yazı).

## Açık konular

- Arapça arama (harekesiz eşleştirme) — sahip istediğinde.
- Arama geçmişi kaydedilmiyor.
