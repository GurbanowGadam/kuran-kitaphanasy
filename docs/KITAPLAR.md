# Namaz we oraza kitaplary

Kitaphana'da "Kurany Kerim" kartının hemen altında **Namaz we oraza** rafı. Kitaplar
çevrimdışı, pakete gömülü; ağ isteği, yeni izin veya SDK yok.

## Durum (2026-11-27)

| Uygulama id | Kaynak PDF | Başlık | Basılı sayfa | Uygulamadaki sayfa | Görüntü |
|---|---|---|---|---|---|
| `namaz` | `namaz_kitaby.pdf` (2013, 186 s.) | Namaz kitaby | 186 | 181 | 143 |
| `oraza` | `oraza_kitaby.pdf` (2019, 128 s.) | Oraza kitaby | 128 | 126 | 33 |

Atlanan sayfalar JSON'da `skippedPages` alanında açıkça yazılıdır: basılı "Mazmuny"
sayfaları (namaz 182–185, oraza 124–125; yerlerine dokunulabilir içindekiler var) ve
namaz s. 123 (boş sayfa). Paket boyutu artışı ~5,7 MB.

Kitaphana rafındaki küçük kapaklar (2026-11-29): `assets/images/{namaz,oraza}-kitaby-cover.jpg`,
sahibin verdiği PNG'lerden (`~/Downloads/*_kitaby.png`, 1086×1448) 240×320 JPEG'e küçültüldü
(~20 KB). Bunlar uygulama çizimidir, yayıncının resmî kapağı değildir.

Hazırlayan: Türkmenistanyň Müftüsiniň müdiriýeti; yayıncı Türkmen döwlet neşirýat
gullugy. **Hak durumu (sahip kararı 2026-12-06):** Kurany Kerim'in Türkmençe mealiyle aynı
muamele: yayımlanır; kaynak "Çeşmeler we programma barada"da adıyla belirtilir, metin
değiştirilmez. Açık yeniden dağıtım izni belgesi yoktur (meal için de yoktur); risk sahip
tarafından kabul edildi. TARİHSEL: önceki not "mağazadan önce yazılı izin alınmalı" diyordu.
Bkz. `TELIF_HAKLARI_INCELEMESI.md`.

## Okuyucu (kullanıcı için)

- Alt gezinme çubuğu yok (2026-11-27 sahibin isteğiyle kaldırıldı). Her sayfanın
  **en altında** basılı sayfa numarası durur; sayfa kısa olsa da numara ve dipnotlar
  ekranın dibine itilir. Yukarı-aşağı modunda her sayfa numarası ve ince bir çizgiyle biter.
- Üst çubukta o anki bölüm: sayfada bir bölüm başlıyorsa ilki, yoksa önceki son bölüm.
- **Mazmuny**: açılıp kapanan ağaç (en çok 4 seviye: 0–3). Başlığa dokununca o
  sayfaya gider, ok simgesi alt başlıkları açar/kapatır. Açılışta yalnız şu anki
  bölümün yolu açıktır; "Hemmesini ýap" hepsini kapatır. Başlıkta "Sahypa geç"
  ile numarayla sayfaya geçilir.
- **Gözle**: kitap içi arama (büyük/küçük harf duyarsız; başlık, metin, dipnot,
  görüntü altyazıları). Sonuca dokununca sayfa açılır ve terim vurgulanır.
- **Sazlamalar** (ayar simgesi): görünüm, yazı boyutu (Arapça görüntüler de aynı
  oranda büyür) ve sayfaların geçişi. Ayarlar iki kitapta ortaktır: `ReaderStore`
  anahtarı `kitap-sazlamalar` (sürüm 1). Okunan sayfa kitaba özeldir: `kitap-<id>`
  (sürüm 1, `page`). Panel, görünüm değişince anında yeniden renklenir.
- **İki parmakla yakınlaştırma** (`PinchTextSize`, Kurany Kerim okuyucusunda da):
  parmaklar açılıp kapanırken yazı boyutu canlı değişir (tam puan adımlarıyla);
  üstte «Harplar: N» görünür. İkinci parmak değdiği andan parmaklar kalkana dek
  içerideki tüm kaydırma/sayfa çevirme kilitlenir (`ScrollConfiguration` +
  `NeverScrollableScrollPhysics`), sayfa parmaklarla kaymaz. Sınırlar ayar
  sürgüsüyle aynıdır; değer aynı ayar anahtarına kaydedilir. Kuran'da Arapça ve
  Türkmençe boyut birlikte aynı oranda değişir.

### Kur'an okuyucusuyla ortak ayarlar (2026-11-27)

İki okuyucunun ayar panelleri aynı parçaları kullanır (`lib/reader/settings/reading_look.dart`):

- **Görnüş**: Ýagty / Krem / Garaňky (renk örnekli seçimler). 2026-11-27'de
  "Programma" seçeneği kaldırıldı; `ReadingLook.app` yalnız "henüz seçim yok"
  (ve eski kayıtlar) için içeride kalır: uygulamanın genel ayarını izler ve
  seçicide eşleşen Ýagty/Garaňky işaretli görünür (`ReadingLook.resolve`).
  "Başlangyç sazlamalara dolan" yine bu duruma döner.
  "Tema" yerine "Görnüş": Türkmençede *tema* öncelikle "konu" (mowzuk) anlamına
  gelir; *görnüş* (görünüm) uygulamanın Sazlamalar sekmesindeki "Görnüş →
  Garaňky görnüş" ile de aynıdır. "Açyk" yerine "Ýagty": *açyk* "açık (kapalı
  değil)" anlamıyla karışır; ışık/karanlık çifti *ýagty/garaňky*dır.
- **Sahypalaryň geçişi**: ↔ Saga-çepe (sayfa sayfa kaydırma) / ↕ Aşak-ýokary
  (kesintisiz). Hareketi anlatan adlar ve simgeler, "Keseligine/Dikligine"
  soyut adlarının yerini aldı. İki seçenekli tek seçim olduğu için segmentli düğme.
  **Varsayılan Aşak-ýokary** (sahip, 2026-11-29; Kuran ve raf kitapları). Tek yer:
  `verticalPagesByDefault` (`reader_preferences.dart`). Seçim yeni alanlarda saklanır
  (Kuran `pageTurn`, kitaplar `turn`); eski kayıtlardaki `vertical`/`mode` yalnız eski
  varsayılanı tuttuğu için bir kez Aşak-ýokary okunur. Eski yatay davranışı test eden
  widget testleri `test/flutter_test_config.dart` ile yatay başlar; gerçek varsayılan
  `test/page_turn_default_test.dart` ile kilitlidir.
- Kur'an tercihleri `look` alanını yazar; eski kayıtlardaki `dark` (true/false/yok)
  Garaňky/Ýagty/Programma olarak okunur ve uyumluluk için yazılmaya devam eder.

- Koyu görünümde Arapça yazı tema rengine boyanır, fotoğraflar değişmez.

### Mazmuny seviyeleri

Basılı Mazmuny'de girinti yok; sıra ve başlık metinleri aynen korunur, seviye
kitabın içindeki başlık biçiminden alınır (`tocLevels`):

- **Namaz** (`styles`): "I/II/III BÖLÜM" → 0; BÜYÜK HARFLİ başlıklar ("TÄRET",
  "NAMAZ") → 1; normal başlıklar ("Täretiň alnyşy") → 2; ≤14,5 pt normal başlıklar
  ("1. Ertir namazynyň wagty") → 3. BÖLÜM satırıyla aynı başlık bloğundaki
  numarasız ad ("Iman-ynanç esaslary") bölümün alt yazısı (`subtitle`) olur.
- **Oraza** (`flat`): bütün başlıklar aynı biçimde (16 pt kalın, ortalı); kitap tek
  seviyeli, uydurma kategori eklenmez.

## Kaynak (git dışı) ve hat

- PDF'ler: `~/kuran-kitaphanasy-kaynak/namaz/` (`KITAP_SOURCE_DIR` ile değiştirilebilir).
  SHA-256'ları üreticideki `BOOKS` sözlüğünde sabittir; tutmazsa üretici durur.
- Bağımlılık: `pip install -r tools/kitaplar/requirements.txt` (PyMuPDF yalnız
  derleme aracıdır, uygulamaya girmez).

```sh
python3 tools/kitaplar/build_book.py namaz            # assets/kitaplar/namaz/ üret
python3 tools/kitaplar/build_book.py namaz --check    # depodaki çıktı kaynakla aynı mı
python3 -m unittest discover -s test -p 'test_kitaplar*.py'
flutter test test/shelf_books_test.dart
```

## Dönüştürme kuralları (fail-closed)

- **Türkmençe metin değiştirilmez.** Yalnız satırlar birleştirilir, boşluklar
  sadeleştirilir ve satır sonu hece tireleri kaldırılır. Her sayfada kaynaktaki
  (Arapça olmayan) harfler çıktıdaki harflerle sayıca karşılaştırılır; tek harf
  farkında üretici durur.
- **Tire kararı:** tire korunur, eğer önünde rakam varsa ("255-nji"), tireli biçim
  kitapta satır içinde geçiyorsa ("ýa-da", "hem-de"), transliterasyonda Arapça
  harf-i tarif ise ("minel-", "wes-salä:h") veya iki tam sözcükten bileşikse
  ("hezzet-hormat"). Diğerleri hece bölmesi sayılır. `KITAP_HYPHEN_REPORT=1` ile
  bütün kararlar listelenir.
- **PDF yazı tipi hatası:** Namaz PDF'inin kalın Times New Roman'ında büyük harfler
  küçük harf olarak kodlanmış ("alla:hu" görünür, basılısı "Alla:hu"). Glif
  numarasından normal yazı tipindeki karşılığı alınır; yalnız harf büyüklüğü
  düzeltilir. Glif 277 her iki yazı tipinde "ň" diye kodlanmış ama "Ň"dir
  (Oraza PDF'indeki aynı yazı tipi doğru eşler).
- **Arapça metin görüntüdür.** PDF'in Arapça metin katmanı bozuk (harekeler kayıyor,
  "الله" → "اهلل"). Bu yüzden her Arapça satır/blok PDF'in kendisinden 216 dpi
  kesilir (saydam PNG; renk uygulamada temadan gelir). Arapça metin tahmin edilmez.
  Oraza'daki ayetler zaten PDF'te görüntüdür; aynı yolla kesilir. Fotoğraflar JPEG.
  Görüntülerin içindeki Latin yazılar (ör. "Surat 1", bazı sure başlıkları) `alt`
  alanında tutulur ve aranabilir.
- **İçindekiler:** kitabın basılı "Mazmuny"sı esas alınır. Namaz'da sayfa numarası
  yok: her satır sırayla kitaptaki başlıkla eşlenir. Oraza'da basılı numara
  ±3 sayfa içinde doğrulanır (2 satırda basılı numara 1 sayfa kayık; gerçek sayfa
  kullanılır, basılı numara `printedPage` alanında kalır). Kitabın kendi
  tutarsızlıkları `tocAliases` ile açıkça eşlenir; kitapta karşılığı olmayan
  "Gündelik durmuşda okalýan dogalar" satırı `tocOmit` ile atlanır.
- Dipnotlar sayfa altındaki ayırıcı çizgiden tespit edilir; metindeki her üst simge
  numarasının dipnotu olmalıdır (aksi halde üretici durur). Oraza s. 127'deki
  "1/16" gibi künye sayıları `plainSupPages` ile dipnot sayılmaz.

## Bilinen sınırlar

- Namaz s. 141–179 (Arapça yazılı sure ve hutbe bölümü) büyük ölçüde görüntüdür;
  bu bölümdeki bazı başlıklar görüntünün içinde kalır (aramada bulunur).
- Paragraf girintisi ve başlık tespiti yazı tipi/konum sezgileriyle yapılır;
  gövde boyutundaki sol hizalı kalın alt başlıklar ("«Sübhaneke» dogasy") kalın
  paragraf olarak görünür.
