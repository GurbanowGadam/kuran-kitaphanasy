# Tesbih (alt menü, 3. sekme)

Durum: 2026-11-29. Sahibin isteği: Hasaplar'ın sağına ayrı bir tesbih bölümü; Hasaplar'daki
"Tesbih" şablonu kaldırıldı. Tasarım ve mantık Claude'a bırakıldı, sahip değerlendirecek.

Alt menü: **Kitaphana · Hasaplar · Tesbih · Sazlamalar** (anahtar `tab-tesbih`). İkon,
Material'da karşılığı olmadığı için çizilmiş boncuk halkası + püskül (`TesbihIcon`).

## Davranış

- 2026-12-06 (sahip isteği): üstteki zikir çipleri (Subhanalla, Elhamdulilla, Allahu ekber…)
  ve Arapça/okunuş kartı **kaldırıldı**. Sayfada yalnız büyük boncuk, tur, hedef seçimi,
  "Yza al" ve Bu gün/Jemi kalır. Alan modeli (`dhikrs`, kayıtlı `dhikr`) geriye uyumluluk
  için duruyor: eski kayıtta başka zikir seçiliyse sayaç onun sayısıyla devam eder.
- TARİHSEL (2026-11-29 – 2026-12-06): zikir çipleri ve seçili zikrin Arapçası (DiyanetAmasya)
  vardı; her zikrin sayısı ayrı tutuluyordu.
- Büyük yuvarlak boncuğa her dokunuş +1, hafif titreşim. Hedefe (33 / 99 / 100) ulaşınca
  belirgin **çift titreşim** (yerel Android `Vibrator`, `MainActivity` kanalı
  `tm.kuran.kitaphanasy/vibration`, yöntem `roundDone`; Flutter'ın `heavyImpact`'i Android'de
  normal tıklamayla aynı olduğu için fark edilmiyordu. VIBRATE izni bildirim eklentisinden
  zaten var, yeni izin yok), halka altın renkte parlar, sayı 0'a döner, "Aýlaw" +1
  (2026-12-06'ya kadar "Tegelek"). `∞` = hedefsiz. İçerik dikeyde ortalanır.
- İkon (2026-12-06): kapalı boncuk halkası (14 boncuk + ip), altta imame ve üç telli püskül;
  eski açık halka soru işaretine benziyordu.
- "Yza al" bir adım geri alır (tur başındaysa önceki tura döner). "Nola gaýtar" onay ister
  ve yalnız seçili zikrin sayısını/turunu siler; "Bu gün" ve "Jemi" geçmiştir, silinmez.
- "Bu gün" cihazın yerel gününe göre sıfırlanır; "Jemi" tüm zamanlar.
- Titreşim başlıktaki düğmeyle kapatılabilir (izin gerektirmez: `HapticFeedback`).

## Depolama

- `SharedPreferences` anahtarı `kuran_kitaphanasy.tesbih` (yalnız cihazda, ağ yok).
  JSON `{version:1, dhikr, target, counts:{id:[sayı,tur]}, day, today, total, haptics}`.
- Bozuk/bilinmeyen alanlar tek tek varsayılana düşer (sayaç verisi; Hasaplar'daki gibi
  okuma hatasında kilitlenmez). Yazımlar sırayla yapılır, son durum kazanır.
- Kod: `lib/tesbih/{domain,data,presentation}`. Testler: `tesbih_domain_test.dart`,
  `tesbih_page_test.dart`.

## Açık konular (sahip onayı)

- Uygulama içi gizlilik metni yerel verileri sayarken ("sazlamalar, okalyş ýagdaýy,
  bellikler, hasaplar we ýüklenen sesler") tesbihi ayrıca anmıyor; istenirse metin,
  `docs/PRIVACY.md` ve `site/privacy.html` birlikte güncellenmeli.
- Hasaplar'da daha önce açılmış sayaç (eski tesbih) hasapları silinmedi, çalışmaya devam eder.
