# Üretime geçiş — 1.1.0+4 (2026-12-06)

> **Durum (2026-12-22):** üretim erişimi başvurusu 2026-12-21'de gönderildi ve onaylandı.
> 2026-12-22'de üretim sürümü 4 (1.1.0), tam yayın (%100), 177 ülke + dünyanın geri kalanı
> olarak incelemeye gönderildi. Yönetilen yayın kapalı: Google onaylayınca kendiliğinden yayına girer.

Kapalı test 14 günü tamamlandı (sahip, 2026-12-06). Bu belge sırasıyla yapılacakları ve
"Apply for production" formunun cevap taslaklarını içerir. Yükleme ve gönderme sahiptedir
(Claude yüklemez, göndermez).

## 0. Elde olanlar

| Öğe | Yer |
|---|---|
| İmzalı paket | `~/kuran-kitaphanasy-release/kuran-kitaphanasy-1.1.0+4.aab` (68,3 MB) |
| SHA-256 | `5949ae2cd69fcf71b76930781dbbdff5a9802a1b8c2a7525b21064ed5c3d3204` |
| Yükleme sertifikası | CN=Kuran Kitaphanasy, SHA-256 `CC:2F:47:5D:…:87:7C:E2:30` (1.0.0+3 ile aynı) |
| Sürüm | versionName 1.1.0, versionCode 4 (Play'de daha önce kullanılmadı: önceki tüm derlemeler 3) |
| İstenen izinler | INTERNET, ACCESS_NETWORK_STATE, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM, RECEIVE_BOOT_COMPLETED, VIBRATE — gizlilik politikasıyla aynı. (`android.permission.DUMP` yalnız androidx profileinstaller alıcısını korur; istek değildir, beyan gerekmez.) |
| Mağaza metni | `STORE_LISTING_TR.md` (asıl), `STORE_LISTING_TK.md`; sınırlar `tools/release/check_store_texts.py` ile denetli |
| Sürüm notu | `RELEASE_NOTES_TK.md` |
| Ekran görüntüleri | `assets/screenshots/01…08-*.png` (1080×2125, 2026-12-06, temiz örnek veriyle) |
| Gizlilik politikası | GitHub Pages `site/privacy.html` (bildirim izinleri dahil, güncel) |

## 1. Yeni sürümü kapalı teste ver

1. Play Console → uygulama → **Test et ve yayınla → Kapalı test** → mevcut kanal →
   **Yeni sürüm oluştur**.
2. AAB'yi yükle (`kuran-kitaphanasy-1.1.0+4.aab`). Sürüm adı otomatik "4 (1.1.0)" olur.
3. "Bu sürümdeki yenilikler": `RELEASE_NOTES_TK.md` içindeki `<tr-TR>` bloğu.
4. **Sonraki → Kaydet → İncelemeye gönder.** Test kullanıcıları güncellemeyi Play'den alır.
5. Uyarı çıkarsa:
   - *"Bu sürüm yeni izinler istiyor"* (bildirim, alarm, açılış, titreşim): beklenen;
     gizlilik politikası bunları anlatıyor.
   - *Tam zamanlı alarm (SCHEDULE_EXACT_ALARM)*: Uygulama içeriği → izin beyanı sorulursa
     "Alarm clock / calendar-reminder-like core function: prayer-time reminders at exact times
     chosen by the user" deyin. (`USE_EXACT_ALARM` kullanılmıyor.)

## 2. Mağaza girişini güncelle (Büyüme → Mağaza girişi → Ana mağaza girişi)

1. Kısa açıklama ve tam açıklama: `STORE_LISTING_TR.md` kod blokları.
2. Telefon ekran görüntüleri: eski 7 görüntüyü silin, `01…08` sırayla yükleyin.
3. Simge ve öne çıkan görsel değişmedi.
4. Kaydet. (Mağaza girişi değişikliği de incelemeye gider; sürümle birlikte gönderilebilir.)

## 3. Uygulama içeriği kontrolü (Politika → Uygulama içeriği)

- **Veri güvenliği:** değişiklik yok — veri toplanmıyor, paylaşılmıyor. Bildirim ayarları,
  hasaplar ve tesbih yalnız cihazda (`DATA_SAFETY.md`).
- **İçerik derecelendirmesi:** yeni soru gerekmiyor (kullanıcılar arası etkileşim, konum
  paylaşımı, satın alma yok). Namaz vakti için il seçimi elle yapılır; konum izni yok.
- **Hedef kitle:** değişmedi.
- **Reklam:** yok.

## 4. "Apply for production" formu (Kontrol paneli → Üretime erişim başvurusu)

Form İngilizce sorar; cevaplar İngilizce önerilir. `[SAHİP: …]` olan yerleri kendi
bilgilerinizle doldurun — test kullanıcılarının gerçekte ne dediğini yalnız siz bilirsiniz;
uydurma geri bildirim yazmayın (Google, test kanalındaki gerçek katılım ve geri bildirimle
karşılaştırır).

### Part 1 — About your closed test

**How easy was it to recruit testers for your app?**
> [SAHİP: Seçeneklerden birini seçin: Very easy / Easy / Neither / Difficult / Very difficult]

**Describe the engagement you received from testers during your closed test.**
> Testers were friends, family and members of our local community who read the Quran in
> Turkmen. They installed the app from the closed-test link and used it daily over the 14 days:
> reading the Arabic text with the Turkmen translation, downloading recitations for offline
> listening, and — after we added them during the test — prayer-time notifications, the qada
> (missed prayer) tracker and the tasbih counter. [SAHİP: kaç kişinin düzenli kullandığını,
> varsa en çok kullanılan bölümleri ekleyin.]

**Provide a summary of the feedback you received from testers. Include how you collected it.**
> We collected feedback in person and by messages/phone. [SAHİP: gerçek geri bildirimleri
> 2–4 madde olarak yazın. Bu süreçte sahibin kendisinin istediği ve yapılan değişiklikler
> şunlardı; test kullanıcılarından gelenler varsa onları da ekleyin:]
> - Requests for daily prayer times for Ashgabat and the five provinces, with reminders → added,
>   with per-prayer settings, reminders before the prayer time and a separate Friday row.
> - A simple way to track missed (qada) prayers → added as a fixed tracker with a 30-day chart
>   and a written history.
> - A tasbih counter with a vibration at the end of each round → added; the round-end
>   vibration was strengthened after it was hard to notice.
> - Search in the Quran translation → added (multi-word, phrase, surah filter, go to verse).
> - Notification sounds: the placeholder tones were replaced with three calm sounds.

### Part 2 — About your app or game

**Who is the intended audience of your app?**
> Turkmen-speaking Muslims, mainly in Turkmenistan, who want to read the Holy Quran with its
> Turkmen translation offline, and keep track of daily prayer times and their own worship
> (missed prayers, Quran completion, tasbih). No account is needed; the app is free and has
> no ads.

**Describe how your app provides value to users.**
> It puts the complete Quran (Arabic text and the Turkmen translation with notes), the
> official prayer and fasting books in Turkmen, accurate local prayer times with reminders,
> and simple personal trackers in one offline app. Everything works without internet except
> optional recitation downloads, and all data stays on the device.

**How many installs do you expect your app to have in your first year?**
> [SAHİP: Seçin — ör. 1,000–10,000]

### Part 3 — Production readiness

**What changes did you make to your app based on what you learned during your closed test?**
> Version 1.1.0 (code 4) adds prayer times for Ashgabat and the five provinces with configurable
> notifications and three notification sounds, a fixed qada-prayer tracker with a 30-day chart
> and history, a tasbih counter with a stronger end-of-round vibration, the Turkmen prayer and
> fasting books, and full-text search in the Turkmen translation. We removed an unfinished
> Hadith placeholder section, fixed a tracker bug that could save invalid data, and fixed
> layout issues on small screens with large text.

**How did you decide that your app is ready for production?**
> All automated tests pass (434 widget/unit tests and the content-integrity checks that verify
> all 6,236 verses and the translation are unchanged). We tested the release build on a real
> device (Samsung Galaxy A15): offline reading, search, notification settings and sounds, and
> the trackers. [SAHİP: ses indirmeyi son sürümde denediyseniz "recitation downloads" ekleyin.] The privacy policy and Data safety form match the app's permissions and behaviour.
> [SAHİP: test kullanıcılarından son hafta hata bildirimi gelmediyse bunu ekleyin.]

## 5. Onaydan sonra

1. Google onay e-postası gelince (genelde birkaç gün): **Test et ve yayınla → Üretim →
   Yeni sürüm oluştur** → *Kitaplıktan ekle* ile aynı 4 numaralı paketi seçin (yeniden
   yüklemeye gerek yok) ya da kapalı test sürümünü **Üretime yükselt**.
2. Ülkeler/bölgeler: Türkmenistan + istediğiniz diğer ülkeler.
3. Kademeli yayın önerisi: %20 ile başlayıp birkaç gün çökme raporu (Android Vitals) yoksa
   %100.
4. İncelemeye gönder.
