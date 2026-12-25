# Kuran Kitaphanasy 1.2.0 (versionCode 5) — 2026-12-25

1.1.0+4 üretimde (2026-12-22) olduktan sonraki ilk güncelleme adayı.

- Namaz wagtlary bütün dünyada: ülke → şehir seçimi (GeoNames, çevrimdışı) veya yaklaşık konum
  (`ACCESS_COARSE_LOCATION`, yalnız cihazda); Türkmenistan resmî tablosuyla kalır, diğer ülkeler
  `adhan_dart` ile cihazda hesaplanır; ülkeye göre varsayılan yöntem, Ikindi Hanafy varsayılan.
- Kart: tek sazlama düğmesi (Ýerleşýän ýeri · Bildirişler), kısa etiketler (Agyz/Gün), Häzir/Indiki
  kutuları ve açıklama satırı; geri sayım dakika başında güncellenir.
- Kitaphana'da "Gurallar": Kaza hasaby (↑/↓, kendi türleri, yazılı geçmiş), Namaz senenamasy
  (aylık vakitler, eski adı Imsakiýe), Dini günler (bu yıl ve gelecek yıl), Tesbih kısayolu.
- Hasaplar sekmesi ve pano yedeği kaldırıldı; kaza dışındaki takipler ilk açılışta silinir,
  kaza sayıları korunur. Alt menü: Kitaphana · Tesbih · Sazlamalar.
- Kuran okuyucusu: Süreler · Paralar · Sahypa gezinme paneli; tüm kitaplarda varsayılan
  sayfa geçişi Aşak-ýokary.
- Tesbih yeniden tasarlandı (maksat seçimi, 33 boncuklu halka, bugün/jemi kartları).
- Performans: şehir listesi ve arama dizini arka planda, daha hızlı metin katlama, bildirimler
  yalnız değişeni yeniden planlar, kapak küçük çözülür. Ayrıntı: docs/PERFORMANS.md
- Mushaf görünümü denendi ve bu sürümde yok (sahibin kararı).

# Kuran Kitaphanasy 1.1.0 (versionCode 4) — 2026-12-06

Kapalı testten (1.0.0+3) sonra; üretime aday.

- Namaz wagtlary: Aşgabat ve 5 welaýat, sıradaki vakit ve geri sayım, Hicri tarih (çevrimdışı).
- Vakit bildirimleri: 7 vakit + Juma, vaktinde ve 5–120 dk önce, üç bildirim sesi
  (sahibin sesi, CC0 arp, CC0 celesta), bildirim panelinde sıradaki vakit.
- Hasaplar: sabit "Kaza namazlary" (30 günlük çizgi grafik, yazılı geçmiş), kitap/hatim,
  günlük endik; pano yedeği. Borç satırının hedefi aşıp bozuk kayıt yazması düzeltildi.
- Tesbih: 33/99/100/∞ aýlaw, tur sonunda belirgin çift titreşim.
- Namaz we oraza rafı: "Namaz kitaby" (2013), "Oraza kitaby" (2019).
- Kuran'da Türkmençe arama (meal + düşündiriş).
- Hadis yer tutucusu ve Risale-i Nur bölümü kaldırıldı.

# Kuran Kitaphanasy 1.0.0

İlk ürün sürümü: tam çevrimdışı Kur'an ve Türkmençe meal.

## Eklenen / üretime taşınan
- Tam 114 sure ve 6236 ayet; onaylı Türkmençe isimler, meal grupları, açıklamalar.
- İlk iki kaynak grubunun birleşimiyle 604 okuyucu sayfası.
- Uygulama/kitap kataloğu/okuyucu/veri/ayar katmanları ayrıldı.
- Tam kitap için tembel dikey okuma ve sınırlı konum önbelleği.
- Kitap bazlı kalıcı okuma durumu ve ayrı kalıcı kütüphane teması.
- Onaylı demo tasarımı, dipnot satır aralığı, font örnekleri ve tam ekran davranışı korundu.
- Kuran Kitaphanasy adı, onaylı kitap simgesi, Android ve iOS kimlikleri.
- Yerel kaynak/font lisans bilgisi ve gizlilik açıklaması.
- Deterministik tam içerik üretimi, kaynak/karakter korunumu ve font testleri.
- CI tanımı, owner kontrollü release imzalama, yayın kontrol belgeleri.

## Secde işaretleri
- Resmî Diyanet işaretçi kaynağına bağlı 14 secde konumu, ham/çözülmüş kaynak ve SHA-256 doğrulamasıyla eklendi.
- Ayetin hemen üstünde sağa hizalı küçük bilgi simgesi ve `(Sežde aýaty)` etiketi; üç okuma modu ve iki tema desteklenir. Gruplu meal ve kanonik metinler değişmedi.
- Kaynak politikası ve konum listesi: `docs/SAJDAH_MARKERS.md`.

## Son düzenleme
- Sure seçicisinde başlık/kapatma ve arama bölgesi, temaya uygun daha koyu sabit bant ve alt ayırıcıyla ayrıldı.
- Yalnız Türkmençe sure adlarında anlık arama, sade harf eşleme, temizleme ve boş sonuç durumu eklendi; ayet/meal metni veya metaveri aranmaz. Klavye açıkken liste ve kapatma kontrolü görünür kalır.

## Önceki düzenleme
- Sure listesi: Mekge/Medine simgeleri, numaralı Türkmençe ad, yer/ayet bilgisi ve gerçek başlangıç sayfası rozeti. Cüz veya arama alanı eklenmedi; açık/koyu tema, 320px ve büyütülmüş yazı testleri mevcut.

## Yayın durumu
Android test APK'sı üretildi ve cihazda çalıştırıldı. Release AAB üretildi ama sahibin imza anahtarı olmadığı için imzasızdır. iOS native proje hazır; macOS/Xcode derlemesi ve Apple signing yapılmadı. Mağazaya yükleme/yayın yapılmadı. Naziat 79:40–41 kaynak etiket eşlemesi ürün sahibi tarafından başka kaynaklarla karşılaştırılarak onaylandı; kayıt PDF/paragraf hash’lerine bağlıdır.

Ayrıntılı rapor: docs/V1_RELEASE_STATUS.md.
