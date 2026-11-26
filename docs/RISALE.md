# Risale-i Nur koleksiyonu

> **TARİHSEL / ASKIDA (2026-11-27):** Sahibin isteğiyle Risale-i Nur bölümü (ve Hadis
> yer tutucusu) uygulamadan kaldırıldı; yerine "Namaz we oraza" rafı geldi
> (`KITAPLAR.md`). `lib/risale` silindi (git geçmişinde), `assets/risale/tebigat.json`
> ve `tools/risale/` depoda duruyor ama JSON pakete girmiyor. Geri eklenirken genel
> kitap okuyucusu (`lib/books`, şema `kuran_kitaphanasy.book.v1`) kullanılmalı.

Kitaphana'da "Hadyslar"ın hemen altında **Risale-i Nur** bölümü. Kitaplar
çevrimdışı, pakete gömülü; ağ isteği, yeni izin veya SDK yok.

## Durum (2026-11-22)

| Uygulama id | Kaynak anahtarı | Başlık | Sayfa | Durum |
|---|---|---|---|---|
| `tebigat` | `tm_tabiat` | Tebigat hakda hakykat | 45 | Eklendi |

Kaynakta 14 Türkmençe kitap daha var (`tm_23soz`, `tm_genclik`, `tm_lemalar`, ...);
sahibin isteğiyle sonraya bırakıldı.

## Kaynak (git dışı)

- Ham eksport: `~/kuran-kitaphanasy-kaynak/risale/` (`catalog.json` + `tm_*/{text,toc,footnotes}.txt`).
  Sağlayıcı risaleoku.com. **Depoya konmaz.** Başka konum için `RISALE_SOURCE_DIR`.
- Üretilen JSON'da her kaynak dosyanın SHA-256'sı var; üretici bunları `catalog.json`
  içindeki risaleoku.com hash'leriyle karşılaştırır.

## Hat

```sh
python3 tools/risale/build_risale_book.py tebigat          # assets/risale/tebigat.json üret
python3 tools/risale/build_risale_book.py tebigat --check  # depodaki JSON kaynakla aynı mı
python3 -m unittest discover -s test -p 'test_risale*.py'
flutter test test/risale_test.dart
```

Metin elle düzenlenmez. Üretici yalnız işaretlemeyi kaldırır ve sonunda kaynağın
işaretlemesiz harflerini çıktıyla harf harf karşılaştırır (boşluklar hariç).

### Kaynak işaretlemesi (risaleoku eksportu)

| İşaret | Anlam | Destek |
|---|---|---|
| `#N` | Basılı sayfa N başlar | var |
| `` `Başlık> `` (satır başı) | Bölüm başlığı | var |
| `\Metin>` | Kalın (satır içi) | var |
| `~Arapça\|id@` | Arapça ibare (satır = blok, içinde = satır içi) | var |
| ` (Bellik)` / `(Bellik 2)` | Dipnot işareti; `footnotes.txt` içinde `sayfa\|etiket\|metin` | var |
| 3 boşluk girinti / 1 boşluk | Yeni paragraf / önceki sayfadan devam eden paragraf | var |
| `€ £ ÷ < , § ∑ & { } [ ]`, `~…\|id﹜` | Diğer kitaplarda; anlamı henüz doğrulanmadı | **yok, üretici durur** |

Yeni bir kitap eklerken: `BOOKS` sözlüğüne ekle, gerekirse yeni işareti anlamı
doğrulanarak ayrıştırıcıya ekle (fail-closed kalmalı), `risaleBooks` kataloğuna
(`lib/risale/domain/risale_book.dart`) ekle.

## Uygulama

- `lib/risale/domain` model + katalog, `data/risale_repository.dart` fail-closed
  ayrıştırıcı (şema/sayfa sırası/dipnot eşleşmesi/içindekiler aralığı), hata olursa
  "Kitap ýüklenmedi. Çaklama tekst görkezilmeýär." + "Täzeden synanyş".
- `presentation/risale_reader_page.dart`: basılı sayfaya göre sayfalama, içindekiler
  ("Mazmuny"), dipnot sayfası ("Bellik"), yazı boyutu. Son sayfa ve yazı boyutu
  `ReaderStore` içinde `risale-<id>` anahtarıyla (sürüm 1) saklanır.

## Hak durumu

Türkmençe çeviri metni risaleoku.com eksportundan alındı. Açık bir yeniden dağıtım
lisansı belgelenmedi. Herkese açık mağaza yayınından önce çeviri hak sahibinden
yazılı izin alınmalı. Bkz. `TELIF_HAKLARI_INCELEMESI.md`.
