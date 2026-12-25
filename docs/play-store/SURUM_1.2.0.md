# Güncelleme — 1.2.0+5 (2026-12-25)

1.1.0+4 (versionCode 4) 2026-12-22'de üretime gönderildi. Bu belge 1.2.0+5 güncellemesini
Play'e vermek için sırayla yapılacakları listeler. Yükleme ve gönderme sahiptedir (Claude
yüklemez, push etmez).

## 0. Elde olanlar

| Öğe | Yer |
|---|---|
| İmzalı paket | `~/kuran-kitaphanasy-release/kuran-kitaphanasy-1.2.0+5.aab` (69,9 MB) |
| Sürüm | versionName 1.2.0, versionCode 5 |
| Yeni izin | `ACCESS_COARSE_LOCATION` (yaklaşık konum, ön planda). Kesin/arka plan konumu yok |
| Mağaza metni | `STORE_LISTING_TR.md` (asıl, Türkçe + Türkmençe bölüm), `STORE_LISTING_TK.md` |
| Sürüm notu | `RELEASE_NOTES_TK.md` (`<tr-TR>` bloğu) |
| Değişiklik listesi | `../../CHANGELOG.md` 1.2.0 |

## 1. Önce: gizlilik politikasını yayına alın (ZORUNLU)

`site/privacy.html` yerelde konum bölümüyle güncel, ama **GitHub'a push edilmedi**
(origin/main hâlâ 1.1.0+4 sürümünde). Yeni sürüm konum izni istediği için Play inceleyicisi
politikada konumu arar. Sahip push eder → Pages iş akışı yayınlar →
`https://gurbanowgadam.github.io/kuran-kitaphanasy/privacy.html` adresinde
"Konum (namaz vakitleri)" başlığını görün. Bundan önce sürümü göndermeyin.

## 2. 1.1.0+4'ün durumu

Play Console → Yayın özeti: 1.1.0+4 onaylandı mı? İnceleme sürerken yeni sürüm gönderirseniz
eski inceleme iptal olur, yenisi baştan başlar. Önerilen: 4 yayına girdikten sonra 5'i gönderin.

## 3. Uygulama içeriği (Politika → Uygulama içeriği)

- **Veri güvenliği:** konum cihazdan çıkmaz → Google'ın tanımında "toplanan veri" değildir;
  beyan değişmez (`DATA_SAFETY.md`, `../PRIVACY.md`). Console yeni konum izni için uyarı
  gösterirse: konum yalnız cihazda, namaz vakti için, sunucuya gönderilmiyor.
- **Konum izni beyanı:** yalnız ön plan yaklaşık konum → ayrı "arka plan konumu" formu gerekmez.
- **İçerik derecelendirmesi:** "Kullanıcının konumunu başkalarıyla paylaşır mı?" → Hayır.
  Ankete yeniden girmek gerekmez; Console isterse aynı cevaplar.

## 4. Mağaza girişi (Büyüme → Mağazadaki varlık → Ana mağaza girişi)

1. Kısa ve tam açıklama: `STORE_LISTING_TR.md` kod blokları (eski metin "Hesaplar" ve pano
   yedeğinden bahsediyor; artık yanlış).
2. Ekran görüntüleri: 1.1.0+4'ün görüntülerinde kaldırılan Hasaplar sekmesi var (05, 06) ve
   kart/Tesbih eski görünümde (01, 07). Yeni görüntüler: §7.
3. Simge ve öne çıkan görsel değişmedi.

## 5. Sürümü oluştur (Test et ve yayınla → Üretim → Yeni sürüm oluştur)

1. AAB'yi yükle: `kuran-kitaphanasy-1.2.0+5.aab`. Sürüm adı "5 (1.2.0)" olur.
2. "Bu sürümdeki yenilikler": `RELEASE_NOTES_TK.md` içindeki `<tr-TR>` bloğu.
3. Uyarı *"Bu sürüm yeni izin istiyor (konum)"*: beklenen; politika anlatıyor (§1).
4. **Kademeli yayın önerilir:** %20 ile başlayın; 2–3 gün çökme/ANR (Android vitals) ve
   yorumlara bakın, sonra %100. (Bu sürümde kaza dışı takipler kalıcı olarak silindiği için
   geri dönüş veriyi geri getirmez; dikkat gerektiren tek değişiklik budur.)
5. İncelemeye gönder.

## 6. Paket doğrulaması

2026-12-25, `flutter build appbundle --release`:

| Kontrol | Sonuç |
|---|---|
| SHA-256 | `3b8556b28767daa82a4c4e2de7518bac75dc5d84b0bac42ae1fd355f0a1cad44` |
| İmza | `jarsigner -verify` → "jar verified." |
| Yükleme sertifikası | SHA-256 `CC:2F:47:5D:…:87:7C:E2:30` (1.0.0+3 ve 1.1.0+4 ile aynı) |
| İzinler (paketten) | INTERNET, ACCESS_NETWORK_STATE, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM, RECEIVE_BOOT_COMPLETED, VIBRATE, **ACCESS_COARSE_LOCATION** (yeni). `DUMP` yalnız profileinstaller alıcısını korur, istek değildir |
| Testler | `flutter analyze` temiz; `flutter test` 495 geçti; `release_readiness.py --require-signing` PASS (1.2.0+5); `check_full_content.py` PASS; Python unittest OK |

## 7. Ekran görüntüleri

BEKLİYOR: yeni 01…08 görüntüleri telefonda ayrı, boş bir kopyayla (`.shots` kimliği, sahibin
verisi etkilenmez) çekilecek; telefon 2026-12-25'te bağlantıyı kopardı. Gelene kadar eski
görüntülerden yalnız güncel kalanlar kullanılabilir: 02 (okuma), 03 (arama), 04 (bildirimler),
08 (Namaz kitaby). 01, 05, 06, 07 eskidir.

## Kullanıcı verisi ve güncelleme

- Kaza sayıları, yer imleri, okuma konumu, tema, bildirim ayarları, tesbih sayıları ve indirilen
  sesler korunur (depolama anahtarları değişmedi; eski Hasaplar verisi: `test/gurallar_test.dart` "old Hasaplar data", eski mushaf modu: `test/mushaf_mode_test.dart`).
- **Silinenler:** Hatym, Kitap okamak, Gündelik endik, Sanagyç takipleri (sahibin
  2026-12-24 kararı) ve pano yedeği düğmesi.
- Kayıtlı "Mushaf" görünüm modu "ikisi birden" olarak açılır.
- Sahibin telefonundaki **Play sürümü** (`tm.kuran.kitaphanasy`) Play'den güncellenir; debug
  sürümü (`.debug`) ayrıdır, etkilenmez.
