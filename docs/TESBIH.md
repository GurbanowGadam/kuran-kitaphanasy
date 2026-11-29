# Tesbih (alt menü, 3. sekme)

Durum: 2026-11-29. Sahibin isteği: Hasaplar'ın sağına ayrı bir tesbih bölümü; Hasaplar'daki
"Tesbih" şablonu kaldırıldı. Tasarım ve mantık Claude'a bırakıldı, sahip değerlendirecek.

Alt menü: **Kitaphana · Hasaplar · Tesbih · Sazlamalar** (anahtar `tab-tesbih`). İkon,
Material'da karşılığı olmadığı için çizilmiş boncuk halkası + püskül (`TesbihIcon`).

## Davranış

- Zikir seçimi (çipler): Subhanalla, Elhamdulilla, Allahu ekber, La ilaha illalla,
  Estagfirulla, Salawat, Erkin sanaw. Her zikrin sayısı ve tur sayısı ayrı tutulur.
- Seçili zikrin Arapçası (DiyanetAmasya fontu) ve okunuşu kartta. "Erkin sanaw"da Arapça yok.
- Büyük yuvarlak boncuğa her dokunuş +1, hafif titreşim. Hedefe (33 / 99 / 100) ulaşınca
  güçlü titreşim, halka altın renkte parlar, sayı 0'a döner, "Tegelek" +1. `∞` = hedefsiz.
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

- Zikirlerin Türkmen okunuşları ve Arapça yazımı sahibin kontrolünü bekliyor.
- Uygulama içi gizlilik metni yerel verileri sayarken ("sazlamalar, okalyş ýagdaýy,
  bellikler, hasaplar we ýüklenen sesler") tesbihi ayrıca anmıyor; istenirse metin,
  `docs/PRIVACY.md` ve `site/privacy.html` birlikte güncellenmeli.
- Hasaplar'da daha önce açılmış sayaç (eski tesbih) hasapları silinmedi, çalışmaya devam eder.
