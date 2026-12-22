# Kurany Kerim gezinme paneli (2026-12-23)

Okuyucunun sağ alt liste düğmesi (`surah-menu`) "Kurany Kerim" alt sayfasını açar
(`surah-sheet`). Üç sekme (`navigation-tabs`):

1. **Süreler** (`tab-surahs`, varsayılan) — önceki sure listesi, ad araması aynen.
2. **Jüzler** (`tab-juz`) — 30 satır (`juz-1`…`juz-30`): "N-nji jüz", ilk ayetin
   suresi ve `sure:ayet`, sayfa aralığı (`sah. 001–020`). Dokununca o cüzün ilk
   sayfasının başı açılır. İçinde bulunulan cüz vurgulu ve görünür konumdadır.
3. **Sahypa** (`tab-page`) — sayfa numarası alanı (`page-jump-field`), **Git**
   (`page-jump-go`), kaydırıcı (`page-jump-slider`) ve önizleme (sayfa, ilk ayetin
   suresi, cüz). Aralık dışı sayıda Türkmençe uyarı; panel kapanmaz.

## Cüz sınırları nereden geliyor

`lib/reader/domain/quran_juz.dart` — ayrı bir ayet tablosu yok; sınırlar
`assets/data/pages.json`'daki basılı sayfa numaralarından okunur. Diyanet hafız
düzeninde her cüz tam 20 sayfadır: cüz n (n ≥ 2) basılı sayfa 20n − 19'un başında
başlar; okuyucudaki "Sahypa N" basılı sayfa N'dir. Gerçek veride doğrulandı
(`test/quran_navigation_test.dart`): 2. cüz 2:142, 15. cüz 17:1, 30. cüz 78:1.
Bu düzende bazı cüzler Medine mushafından birkaç ayet farklı başlar (4. cüz 3:92,
7. cüz 5:83, 11. cüz 9:94, 26. cüz 45:33) — Türk mushaf düzeninin kendisi.

Fail-closed: basılı numara eksik/sırasızsa cüz listesi yerine
"Jüzleriň sahypa maglumatlary elýeterli däl." (`juz-unavailable`) görünür.

## Açık konular (sahip onayı bekliyor)

- Adlandırma: "Jüzler" / "N-nji jüz" mi, yoksa "Pāra"? Sekme adı "Sahypa" uygun mu?
- Ekran görüntüsündeki "Ayete git (78/6)" kutusu eklenmedi; Gözle zaten `2:255` ile
  ayete geçiyor. İstenirse Süreler aramasına eklenebilir.
