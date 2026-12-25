# Performans

Durum: 2026-12-25 (sahibin isteği: "detaylı bir performans optimizasyonu").

## Ölçüm yöntemi

- Saf Dart işleri: geçici bir `flutter test` benchmark'ı (gerçek `assets/` dosyaları, masaüstü JIT;
  telefonda kabaca 3–6 kat yavaş). Dosya commit edilmedi; aynı ölçüm gerekirse yeniden yazılır.
- Cihazda kare süreleri ölçülemedi: telefon kilitliydi. **Uyarı:** `flutter build apk --profile`
  `tm.kuran.kitaphanasy` kimliğini (Play sürümü!) kullanır; telefona kurmak Play sürümüyle çakışır.
  Ölçüm için geçici `profile { applicationIdSuffix = ".profile" }` + debug imzası kullanıldı ve geri
  alındı; kare süresi için `SchedulerBinding.addTimingsCallback` kaydı geçici eklenip çıkarıldı.

## Bulgular ve yapılanlar

| Konu | Önce | Sonra |
|---|---|---|
| Şehir listesi (1,7 MB) çözme | 83–169 ms, UI isolate (konum "Häzirki ýerim" ise açılışta) | `compute` arka planda; ham metin önbelleğe alınmaz |
| Kuran arama dizini | 91 ms, UI isolate (panel ilk açılış) | `foldText` hızlandı (~45 ms) + arka plan isolate'i |
| `foldPlaceName` | her harf için String | ASCII kısa yol, kod noktası tablosu; ülke sıralaması anahtarları bir kez |
| Bildirim planlama | her açılış + her ön plana dönüş: ~100 bildirim, eklentide O(n²), Android ana iş parçacığı | süreç içinde yalnız fark (docs/BILDIRISLER.md) |
| Yatay sayfa çevirme (Kuran + raf kitapları) | komşu sayfa kaydırma başlarken kuruluyordu | `allowImplicitScrolling`: komşular boşta hazır |
| Namaz kartı zamanlayıcısı | her 20 s, arka planda da; geri sayım ≤20 s gecikmeli | dakika sınırında bir kez; arka planda durur, dönüşte hemen tazelenir |
| Tesbih kaydı | her dokunuş bir disk yazımı, kuyruk birikir | yazım sürerken gelenler tek yazıma iner; son durum hep yazılır |
| Kuran kapağı | 848×1264 tam çözülüyordu (~4,3 MB bitmap) | gösterilen boyutta (`coverDecodeWidth`, ≤216 dp) |
| Ham JSON önbelleği | ses kataloğu 3,6 MB metin pakette kalıcı | `cache: false` (katalog bir kez çözülür) |
| Namaz tablosu / Hicri takvim | kart, Namaz senenamasy, Dini günler her açılışta yeniden çözüyordu | bir kez çözülüp paylaşılır (değiştirilemez listeler) |

Zaten iyi olanlar (dokunulmadı): Kuran verisi ve ses kataloğu `compute` ile; ilk kare kütüphane
hazır olunca bırakılıyor, Kuran verisi sonra ısıtılıyor; dikey okuma listesi paket gereği iki
ekranlık önbellekle çalışıyor (`minCacheExtent: 0` zararsız); okuyucu tercihleri debounce'lu.

## Bilinçli olarak yapılmayanlar

- Raf kitabı JSON'u (namaz 344 KB, ~8–13 ms masaüstü) hâlâ UI isolate'inde, rota açılırken.
  `compute`'a almak gerçek varlıkla çalışan widget testlerini `runAsync`'e çevirmeyi gerektirir;
  kazanç küçük.
- Arama her tuşta çalışır (~5 ms masaüstü); debounce eklenmedi.
- Kitap görselleri (en büyüğü 1014 px) ekran çözünürlüğüne zaten yakın.

## Açık konular

- Cihazda kare süreleri (okuyucuda kaydırma, sayfa çevirme) ölçülmeli: telefon açıkken yukarıdaki
  geçici profile kurulumu ile.
