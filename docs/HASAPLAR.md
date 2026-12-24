# Kaza hasaby (eski adıyla Hasaplar)

## Güncel durum (2026-12-24, sahip kararı)

- **Hasaplar sekmesi kaldırıldı.** Alt menü: Kitaphana · Tesbih · Sazlamalar. Kaza, Kitaphana'da
  kitapların altındaki **Gurallar** bölümünden açılır (`tool-kaza`, başlık "Kaza hasaby").
- **Kaza dışındaki takipler silinir** (Hatym, Kitap okamak, Gündelik endik, Sanagyç): güncellemeden
  sonra ilk açılışta, kayıt başarıyla okunduktan sonra yalnız kaza kalır ve depoya yazılır
  (`kazaOnly`). Okunamayan kayıt yine üzerine yazılmaz. Eski kaza şablonu benimsenir (`withKazaFirst`).
- **Sazlamalar'daki pano yedeği ("Hasaplary göçür/dikelt") kaldırıldı**; yedek ileride hesap
  girişiyle gelecek (sahip).
- **Ekran** (`lib/trackers/presentation/kaza_page.dart`): açıklama satırı; altı vakit (Witr
  "(Hanafylar)") + kullanıcının eklediği türler. Her satırda ↑ (`kaza-up-i`, kaçırılan: kalan +1,
  geçmişe "kaza goşuldy"), değer (`kaza-value-i`, "3 000"), ↓ (`kaza-down-i`, kaza edildi: −1;
  0'da kapalı). Satıra dokunma (`kaza-row-i`) sayıyı yazdırır (`kaza-count-field`); kullanıcı
  türlerinde ad değişir ve onayla silinir (`kaza-row-delete`). Sağ üstte **+** (`kaza-add`):
  "Täze kaza görnüşi", ad (örnek "meselem, Oraza kazasy") + sayı. Altta **Kaza taryhy**
  (`kaza-history`, son kayıt özeti) → yalnız yazılı geçmiş, gün başlıklı, yeniden eskiye.
  **Grafik yok**, 30 gün özeti yok, yedekleme satırı yok.
- **Şema v3:** kaza hasabı altı vakitten sonra kullanıcı satırları taşıyabilir (adlar benzersiz,
  büyük/küçük harf duyarsız; en çok 20 satır). Sürüm 1–2 okunur. Geçmiş artık 31 günle sınırlı
  değil, son 2000 satır tutulur; silinen satırın geçmişi de silinir, sonraki satır indeksleri kayar.

Aşağısı TARİHSEL (2026-11-22 – 2026-12-24 arası Hasaplar sekmesi).

---

## TARİHSEL: Hasaplar (kullanıcı takipleri) ve alt menü

2026-11-22'de eklendi. Uygulama artık alt menüyle üç sekmeye ayrılır:
**Kitaphana · Hasaplar · Sazlamalar**. Okuyucu açıkken alt menü görünmez
(tam ekran okuma korunur). Başka sekmedeyken sistem "geri" tuşu önce Kitaphana'ya döner.

2026-11-27: alt menüde yalnız simgeler görünür (ad, basılı tutunca ipucu olarak çıkar;
`labelBehavior: alwaysHide`). Hasaplar sayfası sıkılaştırıldı: yüzen "Täze hasap" düğmesi
yerine başlıkta **+** (`tracker-add`), boş durumda ayrıca "Täze hasap" düğmesi
(`trackers-empty-add`); kartlarda değer ile düğmeler aynı satırda, dar ekran/büyük
yazıda düğmeler alt satıra kayar (`Wrap`). "Başga san" artık kalem simgesi (ipucu aynı).

## Sabit "Kaza namazlary" (2026-12-06)

Sahibin isteği: kaza namazı Hasaplar'ın en üstünde **sabit** durur; eklenmez, silinmez,
taşınmaz; "Täze hasap" listesinde artık şablonu yok.

- Kimlik `kaza` (`kazaTrackerId`), satırlar sabit `kazaPrayers` (Ertir…Witr). Doğrulayıcı
  `kaza` kimlikli kaydın tam bu altı satırlı `debt` olmasını ister.
- `withKazaFirst` yüklemede ve yedek geri yüklemede çalışır: `kaza` varsa en başa alır;
  yoksa eski şablondan açılmış ilk kaza hasabını (aynı altı satır) **benimser** (kimliği
  `kaza` olur, değerleri/günleri korunur; satırları eksik ama adında "kaza" geçen bir hasap da
  benimsenir, satırlar vakit adıyla eşlenir, eksik vakitler 0 başlar); o da yoksa boş bir tane ekler (kaydı ilk
  değişiklikte yazılır). Kaza içermeyen eski bir yedek geri yüklenirse kaza boş başlar.
- Hasaplar'da kısa kart (`kaza-card`, dokunma `kaza-open`): Galan, çubuk, Bu gün · %.
  Henüz sayı yoksa "Galan namazlaryňyzy giriziň".
- Ayrıntı sayfası `KazaPage` (`lib/trackers/presentation/kaza_page.dart`):
  (2026-12-06 sahip isteği: üstteki toplam özeti kaldırıldı, toplamlar yalnız Hasaplar
  kartında; sayı girilmemişse yalnız "Sanlary giriz" kartı) wagt satırları (`kaza-done-i`, `kaza-undo-i`,
  `kaza-amount-i`), **son 30 gün** çizgi grafiği (2026-12-06: çubuk yerine çizgi) (dokun/sürükle → o günün sayısı;
  Jemi, Günde ortaça, bu hızla tahmini bitiş günü) ve **Taryh**: her ekleme/çıkarma
  gün başlıklı, saatli yazı satırı ("+3 kaza edildi", "1 yza alyndy",
  "Kaza 30 goşuldy", "Kazadan 5 aýryldy"; 2026-12-06 sahip isteği: kaza ekranlarında "bergi" yerine "kaza" kelimesi, sayı diyaloğunda "Kaza goş"). Düzenle (`kaza-edit`) yalnız galan
  sayıları açar (ad/birim/satır ekle-sil yok; Ýyl+Gün yardımcısı var).
- Geçmiş (`log`) yalnız kaza hasabında tutulur; son 31 gün, en çok 2000 satır.
  Aynı satıra 10 dakika içinde aynı türden dokunuşlar tek satırda birleşir.
  Grafik `days` haritasından çizilir (geçmişten önceki günler de görünür).
- Galan sayının elle değiştirilmesi (`adjustDebt`, editör, "Kaza goş") başlangıç
  toplamını da birlikte oynatır: kaza edilen sayı ve yüzde bozulmaz, gün kaydına
  sayılmaz.
- Düzeltilen hata: eskiden Bergi satırında "Bergä goş" başlangıç toplamını aşınca
  kayıt doğrulamadan geçemiyor, Hasaplar sonraki açılışta okunamıyordu. Artık
  "yza al" düzeltmesi başlangıç toplamında durur, yeni borç `adjustDebt` ile eklenir.

## Takip türleri (`lib/trackers/domain/tracker.dart`)

| Tür (`kind`) | Türkmençe | Davranış | Hazır şablon |
| --- | --- | --- | --- |
| `counter` | Sanagyç | Her basışta `step` kadar artar; isteğe bağlı tur hedefi; "Nola gaýtar" | — (Tesbih şablonu 2026-11-29 kaldırıldı; ayrı Tesbih sekmesi, docs/TESBIH.md. Eski sayaçlar çalışır; "Öz hasabyň" ile açılabilir) |
| `progress` | Maksada çenli | Hedefe kadar ilerler, hedefte durur | Kitap okamak (300 sahypa), Hatym (604 sahypa) |
| `debt` | Bergi | Birden çok satır; her satır kalan sayıdan geri sayar, başlangıç toplamı `target` | — (Kaza 2026-12-06'dan beri sabit hasap; "Öz hasabyň" ile başka bergi açılabilir) |
| `habit` | Gündelik endik | Günde bir kez işaretlenir, ardışık gün serisi; son 7 gün düzeltilebilir | Gündelik endik |

"Öz hasabyň" ile kullanıcı türü kendisi seçer. Oluşturulduktan sonra tür değişmez; ad,
birim, hedef, adım ve satırlar düzenlenebilir. Kaza editöründe "Ýyl (365 gün) + Gün"
yardımcı alanı her satıra aynı sayıyı yazar (yaklaşık hesap; satırlar elle düzeltilebilir).

`days` haritası gün başına olumlu etkinliği tutar (okunan sayfa, kaza edilen namaz,
tesbih sayısı, alışkanlık için 1). "Bu gün" ve seri buradan hesaplanır. Düzeltmeler
(yza al / aýyr) hem değeri hem o günün kaydını geri alır.

## Depolama ve fail-closed

- Anahtar: SharedPreferences `kuran_kitaphanasy.trackers`, JSON zarfı
  `{"format": "kuran-kitaphanasy-hasaplar", "version": 2, "trackers": [...]}`.
  **Anahtar ve `format` değişmemeli**; şema değişirse `version` artırılıp göç yazılır.
  Sürüm 2 (2026-12-06) her hasaba `log` ekledi (yalnız kazada dolu); sürüm 1 verisi
  `log` olmadan okunur (sürüm 1'de `log` alanı reddedilir).
- `decodeTrackers` katıdır: bilinmeyen tür, aralık dışı sayı, hedefi aşan değer,
  tekrarlanan kimlik, geçersiz gün anahtarı → `FormatException`.
- Okuma hatasında `TrackerBook` salt okunur kalır: kayıt **üzerine yazılmaz**,
  Türkmençe hata + "Täzeden synanyş" gösterilir. (Okuyucu tercih deposu hatayı
  "kayıt yok" diye yuttuğu için ayrı `TrackerStore` kullanılır.)
- Hızlı dokunuşlar (tesbih) sıralı, birleştirilmiş tam-liste yazımlarıyla kaydedilir.
- Hasaplar sekmesi ilk açılana kadar depolama okunmaz (başlangıç beklemez);
  Sazlamalar'daki yedekleme gerekirse yüklemeyi kendisi başlatır.

## Yedekleme (Sazlamalar)

"Hasaplary göçür" JSON'u sistem panosuna kopyalar; "Hasaplary dikelt" yapıştırılan
metni aynı katı çözücüyle doğrular, onay sonrası tüm listeyi değiştirir. Geçersiz
metin hiçbir şeyi değiştirmez. Dosya paylaşımı/seçici bilinçli olarak yok: yeni
eklenti (share_plus/file_picker) gizlilik kuralı gereği sahibin onayını gerektirir.

## Sazlamalar sekmesi

Garaňky görnüş (eski kütüphane tema düğmesinin yeni yeri, aynı `_library` tercihi),
Ýüklenen sesler (diskte bulunan tam-sure kayıtları, boyut, silme; silinen kayıt
çalıyorsa önce durdurulur; çalmadan önce SHA-256 doğrulaması her zamanki gibi sürer),
Hasaplary göçür/dikelt ve "Çeşmeler we programma barada" (`source-about`).
Okuyucu ile Sazlamalar aynı `QuranAudioController` örneğini paylaşır.

## Bildirim

Hatırlatma bildirimi yok (sahip kararı, 2026-11-22): izin + eklenti + gizlilik
güncellemesi gerektirdiği için ayrı adım olarak bekliyor.
