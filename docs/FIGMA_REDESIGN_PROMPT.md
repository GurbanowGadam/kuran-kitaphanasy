# Figma redesign brief — "Kuran Kitaphanasy" (full UI redesign)

You are a senior product designer. Redesign the complete mobile UI of **Kuran Kitaphanasy**
("Quran Library"), an existing, shipped Android app. Keep every feature and flow described
below (this is a redesign, not a new product). Produce a coherent design system and
high-fidelity frames for every screen, sheet, dialog and state listed here.

---

## 1. Product in one paragraph

An **offline** Quran reader and prayer companion for **Türkmen-speaking Muslims**. It shows
the full Quran (114 surahs, 6,236 verses, 604 reader pages) in **Arabic** with a
**Türkmen translation (meal) and explanatory notes**; lets the user listen to verse-by-verse
recitations downloaded on demand; shows **prayer times** (Türkmenistan from an official
yearly table, the rest of the world calculated on the device); and offers a few worship
tools: **Tesbih** (dhikr counter), **Kaza hasaby** (missed-prayer tracker), **Imsakiýe**
(monthly prayer timetable) and **Dini günler** (religious days). Two small Islamic books
(Namaz kitaby, Oraza kitaby) are included as readers. No account, no ads, no analytics,
no internet needed except for optional audio downloads.

## 2. Users and context

- Türkmen Muslims of every age, **including elderly users with weak eyesight** and low
  smartphone experience. Many read daily, often after prayer, sometimes at night.
- Primary device: **Android phone, 360 × 800 dp** (design at 360 wide; check 320 wide and
  tablets up to 760 dp content width). Portrait first.
- Must support **system text scale up to 1.8×** without clipping, **light and dark** themes,
  and one-handed use (important actions within thumb reach).

## 3. Non-negotiable rules

1. **All interface text is in Türkmen** (Latin alphabet with ä, ç, ň, ö, ş, ü, ý, ž). Use the
   real strings given in this brief; never lorem ipsum, never English or Turkish UI text.
   Türkmen words are long: layouts must survive long labels (wrap, never truncate key info).
2. **Sacred text is shown exactly**: Arabic verses are right-to-left with full diacritics
   (harakat); never cut, hyphenate, overlay or decorate over the Arabic or the translation.
   Arabic uses a Naskh Quran typeface (the app ships "Shaikh Hamdullah Mushaf"); translation
   uses a readable serif (currently Noto Serif). Treat reading content as a separate
   typography layer from the UI.
3. **Fail-closed states**: when data cannot load, the app never shows guessed content; it
   shows a short Türkmen error and a **"Täzeden synanyş"** (Try again) button. Design these.
4. **Privacy-first look**: no login screens, no profile, no social, no ads, no promo banners.
5. Respectful, calm Islamic aesthetic. **No images of living beings.** Geometric ornament
   may be used sparingly (e.g. surah headers, covers), never behind text.
6. **Do not copy the visual identity of any existing Quran or prayer app.** Original work.
7. Implementable in **Flutter / Material 3**: standard components (navigation bar, bottom
   sheets, dialogs, list tiles, segmented buttons, switches, sliders). Touch targets ≥ 48 dp,
   text contrast ≥ 4.5:1 (also for accent colors on cards), state colors not the only signal.

## 4. Current visual language (a starting point you may evolve)

- Light: page `#FAF7EF`, card `#FFFDF7`, card border `#E2DDD0`, brand green `#174E40`,
  gold accent `#8A5D0A`. Dark: page `#142320`, card `#1B302B`, border `#2D4741`,
  green `#B7D7C8`, gold `#E3C27A`.
- Type scale (UI): 22/700 page title · 18/600 section & sheet title · 16/600 card title ·
  16 & 14 body · 12 secondary · 14/12/11 labels. Spacing 4·8·12·16·24. Radii: controls 12,
  cards 16, sheets & dialogs 20.
- The owner's past complaint: **every section had its own colors and sizes**. The redesign
  must be strictly consistent: one card style, one sheet style, one header style.
- Reading themes for the Quran pages (independent of app theme): **Ýagty** (light),
  **Krem** (cream/sepia), **Garaňky** (dark).

Deliver: color tokens (light + dark + 3 reading themes), type tokens (UI + Arabic + translation
sizes), spacing, radii, elevation, iconography rules, and a component library.

## 5. Information architecture

Bottom navigation (3 destinations, icon + label recommended; today icons only):

1. **Kitaphana** (Library, home)
2. **Tesbih**
3. **Sazlamalar** (Settings)

The Quran reader and the book readers open **full screen, without the bottom bar**. System
back from Tesbih/Sazlamalar returns to Kitaphana first.

Kitaphana (scrolling, top to bottom):
1. Page header "Kitaphana".
2. **Namaz wagtlary** card (prayer times, collapsible).
3. **Kurany Kerim** card (opens the Quran reader). Book cover + title + subtitle +
   button "Okap başla" (Start reading).
4. Section **"Namaz we oraza"**: two book rows — *Namaz kitaby* (2013) and *Oraza kitaby*
   (2019), each with a small cover, "author · year · N sahypa", chevron.
5. Section **"Gurallar"** (Tools): three tiles — **Kaza hasaby**, **Imsakiýe**, **Dini günler**.

## 6. Screens and flows (design every item, including states)

### 6.1 First launch
- Short neutral startup frame while data loads; startup error with "Täzeden synanyş".
- Then, once, the system **location permission** (approximate) is requested, then the
  system **notification permission**. Design a pre-permission explanation pattern for both
  (optional), and the app still fully works if refused.

### 6.2 Namaz wagtlary card (on Kitaphana)
- **Collapsed**: place name (e.g. "Ahal welaýaty", or "Istanbul, Türkiýe" with a GPS icon
  when the location came from the phone), the label "INDIKI WAGT" (next time) with the
  prayer and its time ("Ikindi 16:25"), a live countdown ("2 sag 15 min galdy"), and an
  expand chevron.
- **Expanded**: Gregorian date ("25 dekabr 2026") and Hijri date ("15 · Rejep · 1448" — the
  dots are required because some Hijri month names start with a number, e.g. "4 Tirkeşik 1");
  a row of time cells. The current period is highlighted; the next time stands out.
  - Türkmenistan: **7 cells** — Agyz beklemek (start of fasting), Ertir (dawn prayer),
    Gün dogýar (sunrise), Öýle, Ikindi, Agşam, Ýassy.
    Example (Ahal, 25 Dec): 06:30 · 07:10 · 08:20 · 13:30 · 16:25 · 18:05 · 19:25.
  - Elsewhere: **6 cells**; the first cell is a merged "Ertir / Agyz beklemek".
  - Must fit 7 cells on a 320 dp phone.
- One **settings button** (tune icon, tooltip "Sazlamalar") opens the prayer settings sheet.
- Error state: "Bu ýeriň namaz wagtlaryny hasaplap bolmady." + button "Ýeri üýtget".

### 6.3 Prayer settings sheet (tall bottom sheet, title "Namaz wagtlary")
Segmented control with two tabs: **Ýerleşýän ýeri** (Place) · **Bildirişler** (Alerts).

**Tab Ýerleşýän ýeri**
1. "Häzirki ýerim" (My current location) row with subtitle "Telefonyň ýerleşişi boýunça
   (takmynan)" or the found city; loading spinner while locating; error row with message and,
   when permission is denied, a "Sazlamalar" link. Error texts, e.g.:
   "Ýerleşiş rugsady berilmedi. Şäheri sanawdan saýlap bilersiňiz." /
   "Telefonyň ýerleşiş hyzmaty öçük. Ony açyň ýa-da şäheri saýlaň."
2. **Hasaplama** (only for places outside Türkmenistan): "Hasaplama usuly" (calculation
   method; subtitle e.g. "Ýurda görä: Musulman dünýä ligasy") opening a picker of 19
   methods + "Ýurda görä" (by country); and "Ikindi wagty" opening a picker with exactly two
   options: **Asr-y ewwel** — "Kölege 1 esse · Şafygy" and **Asr-y sany** — "Kölege 2 esse ·
   Hanafy" (default).
3. **Ýurt** (Country) row showing the selected country (Türkmenistan first). Tapping opens a
   searchable list of 244 countries in Türkmen ("Ýurdy saýlaň", search "Ýurduň adyny
   ýazyň"), with a back arrow. Choosing a country alone changes nothing.
4. For Türkmenistan: **Welaýatlar** — Aşgabat, Ahal welaýaty, Balkan welaýaty, Daşoguz
   welaýaty, Lebap welaýaty, Mary welaýaty.
5. **Şäherler** (Cities) of the chosen country, most populous first, with a search field
   ("Şäheriň adyny ýazyň"); Türkmen cities show their province underneath. Lists can be
   3,000+ rows (lazy). States: loading "Şäherler ýüklenýär…", empty "Şeýle şäher tapylmady.",
   error "Şäherleriň sanawy açylmady." + "Täzeden synanyş".
Selecting a province or city closes the sheet and updates the card.

**Tab Bildirişler** (notification settings, also reachable from Sazlamalar → "Wagt bildirişleri")
- One row per prayer time, plus a **Juma namazy** row (Friday noon replaces Öýle). Each row:
  switch; expandable details: "Wagt girende" (at the time) sound, "Wagtyndan öň" (early
  reminder) with "Näçe minut öň" stepper (e.g. 30 → 45 min) and its own sound.
- **Sound picker** sheet: groups "Esasy" and "Gysga sesler", each sound with a preview
  play button ("Diňle"); picker stays open to compare.
- "Bildiriş panelinde hemişe görkez" — persistent notification with next time and remaining
  time ("ses çykarmaýar").
- Permission banners: "Bildirişlere rugsat ýok, şonuň üçin hiç zat gelmez." + "Rugsat ber";
  an exact-alarm warning ("Bildirişler birnäçe minut gijä galyp biler…").
- Footer note whose time zone reads "(Türkmenistan wagty)" or "(ýerli wagt)".

### 6.4 Quran reader (full screen) — the most important screen
**Top bar** (must be decluttered in the redesign; today it is crowded):
back to Kitaphana; current surah name + info button ("Süre barada maglumat" → dialog with
the surah description); page counter "Sahypa 5 (5/604)"; **view menu** with 3 options:
"Arapça + Türkmençe", "Arapça", "Türkmençe"; actions: **Süreler** (navigation), **Gözle**
(search), **Bellikler** (bookmarks), **Ses diňle** (listen), **Sazlamalar** (reading
settings), **Doly ekran** (full screen; double tap exits).

**Page content**
- Surah opening block at the start of each surah: surah name, ornamental header, Besmele
  "بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحٖیمِ" (except where not applicable).
- Verse groups: Arabic text (RTL, verse-end markers with numbers) followed by the Türkmen
  translation group. Translation sample:
  "1. Rahman (Mähriban) we Rahym (Rehim-şepagatly) Allanyň ady bilen (başlaýaryn)."
  "2. (Ähli) hamdy-senalar älemleriň Perwerdigäri Alla mahsusdyr."
- Footnote markers in the translation open **"Düşündiriş"** (explanation) notes.
- **Sajdah (secde) markers** on the verses of prostration.
- The verse currently being recited is softly highlighted.
- Page turning: **Saga-çepe** (horizontal swipe, page by page) or **Aşak-ýokary**
  (continuous vertical scroll; default) with a divider and "Sahypa N" between pages.
- Pinch to change text size (a small size bubble shows the value).
- Long press on a verse: exactly two actions — **"Aýaty diňle"** (play this verse) and
  bookmark ("Bellik saýla").

**Navigation sheet** (Süreler) with tabs **Süreler** · **Paralar** · **Sahypa**:
- Süreler: 114 surahs ("2. Bakara süresi"), searchable by name ("Süräniň adyny gözle...",
  Türkmen letters optional), with a Meccan / Medinan marker and the start page;
  empty "Süre tapylmady."
- Paralar: 30 juz ("1-nji para", "6-njy para", page range "sah. 1–21").
- Sahypa: current page "Häzirki sahypa: 5 / 604", slider + number field "Sahypa belgisi",
  preview of the target ("Sahypa 120"), Go button.

**Search sheet** (Türkmen translation and notes only, no Arabic search):
field "Terjimede gözle (meselem: sabyr)"; filters: scope (all surahs or one "Süre"),
match mode ("Söz nähili gabat gelsin"), "Takyk harplar" toggle; summary
"terjime N, düşündiriş M"; result cards with highlighted words, actions "Aýata geç" /
"Süräniň başyna geç"; empty: "Hiç zat tapylmady."; help text about Türkmen letters.

**Bookmarks sheet** ("Bellikler"): named bookmarks, add ("Bellik goş"), rename
("Adyny üýtget"), delete with confirmation ("Belligi pozmalymy?"); empty state
"Täze bellik goşmak üçin + basyň."

**Audio**
- "Kary saýla" reciter picker sheet.
- If the surah is not downloaded: "Süräni ýükle" with progress (%), cancel ("Ýatyr");
  integrity-checked; unavailable state "Bu süre üçin ses elýeterli däl."
- Listening panel (docked at the bottom of the reader, bar color): play/pause, "Öňki aýat",
  "Indiki aýat", "Süräni gaýtala" (repeat surah), seek bar with elapsed/total time, current
  verse label ("Aýat 7"), reciter name, close ("Sesi ýap").

**Reading settings sheet** ("Sazlamalar"): reading theme (Ýagty / Krem / Garaňky),
"Sahypalaryň geçişi" (Saga-çepe / Aşak-ýokary), "Arapça harplaryň ululygy" and
"Türkmençe harplaryň ululygy" steppers with live preview, Arabic alignment in Arabic-only
view ("Sagda", "Ortada", "Iki gyrada"), "Diňe şu kitap üçin" (only for this book),
"Başlangyç sazlamalara dolan" (reset). The sheet must preview changes live behind it.

### 6.5 Book readers (Namaz kitaby, Oraza kitaby)
Page-based reader of a printed book: headings, paragraphs, Arabic passages shown as images,
footnotes, page numbers. Actions: back ("Kitaphana"), **Mazmuny** (table of contents sheet),
**Gözle** (search "Kitapda gözle (meselem: teýemmüm)", min. 2 letters), "Sahypa geç"
(go to page), **Sazlamalar** ("Ýazuw ölçegi" text size), bookmark ("Belligi aýyr" to remove).
Error: "Kitap ýüklenmedi. Çaklama tekst görkezilmeýär." + retry.

### 6.6 Kaza hasaby (missed prayers tracker) — from Gurallar
- App bar: back, title "Kaza hasaby", **+** ("Täze kaza görnüşi").
- Help line: "Kaza edeniňizde aşak oka, galdyranyňyzda ýokary oka basyň. Sany özüňiz ýazmak
  üçin setire basyň."
- Rows: Ertir, Öýle, Ikindi, Agşam, Ýassy, Witr "(Hanafylar)", then the user's own kinds.
  Each row: prayer icon, name, a pill with **↑** (one more missed), the count ("3 000",
  space as thousands separator, up to 7 digits), **↓** (one made up; disabled at 0).
  Tapping the row opens a dialog to type the number ("Galan sany", Sakla / Ýatyr); for
  user-added kinds also rename ("Ady") and delete ("Poz", with confirmation).
- Add sheet "Täze kaza görnüşi": text "Oraza, tilawat sejdesi ýaly yzarlamak isleýän beýleki
  kaza görnüşleriňizi goşup bilersiňiz.", fields "Kazanyň ady" (hint "meselem, Oraza
  kazasy") and "Kazanyň sany", button "Goş"; duplicate name error "Bu at eýýäm bar.".
- Bottom row **"Kaza taryhy"** with the last entry ("Ertir, 07:24") → history page: written
  log only (no charts), grouped by day ("Bu gün", "Düýn", "3 dekabr, çarşenbe"), each line:
  time · kind · "3 kaza edildi" / "1 kaza goşuldy" / "1 yza alyndy". Empty state text.
- States: save failed banner ("Soňky üýtgeşmeler ýatda saklanmady…"), load error with retry.

### 6.7 Imsakiýe (monthly timetable) — from Gurallar
- Month header with ‹ › ("Dekabr 2026"), place line with a pin icon, and for calculated places
  the method line ("Türkiýe Diýanet · Asr-y sany").
- Only **this year and next year** are reachable (arrows disabled at the ends).
- Table: day column (number + weekday short: Db, Sb, Çb, Pb, An, Şb, Ýb; Friday "An"
  accented) and 7 time columns for Türkmenistan (Agyz beklemek, Ertir, Gün, Öýle, Ikindi,
  Agşam, Ýassy) or 6 elsewhere. **Today's row is highlighted** and scrolled into view.
  Tabular figures. Must fit 320 dp with 7 columns — solve the header labels elegantly.

### 6.8 Dini günler (religious days) — from Gurallar
- Year header with ‹ › ("2026", "Hijri 1447 – 1448"); this year and next only.
- Vertical timeline: Regaýyb gijesi, Magraj gijesi, Beragat gijesi, Oraza aýynyň başy,
  Gadyr gijesi, Oraza baýramynyň arafa güni, Oraza baýramy (3 days), Arafa güni,
  Gurban baýramy (4 days), Hijri täze ýyl, Aşyr güni, Mawlid gijesi.
  Each: name (moon icon for nights), Gregorian "15 ýanwar, penşenbe" or range
  "20–22 mart, anna–ýekşenbe", Hijri "26 · Rejep · 1447". **Past items dimmed, the next one
  emphasized.**
- Footer: "Hijri senenama: Ummul-Kura (Mekge). Gijeler görkezilen günüň agşamy başlaýar."

### 6.9 Tesbih (tab)
A large round tappable bead (+1 per tap, light vibration); count and round ("Aýlaw") display;
target selector 33 / 99 / 100 / "Çäksiz" (∞); on reaching the target: double vibration,
gold glow, count back to 0, round +1. "Yza al" (undo one), "Nola gaýtar" (reset, with
confirmation "Sanaw nola gaýtarylsynmy?"), "Bu gün" and "Jemi" (today / all-time totals),
vibration toggle ("Wibrasiýa: açyk / ýapyk"). Must be usable without looking (big target,
thumb zone) and work in the dark.

### 6.10 Sazlamalar (tab)
Groups: **Görnüş** — "Garaňky görnüş" switch; **Sesler** — "Ýüklenen sesler" ("Göwrümini
görüň we gereksizini pozuň") → downloads page listing downloaded surahs with size and delete
(confirm "Ses pozulsynmy?"; empty state); **Namaz wagtlary** — "Wagt bildirişleri";
**Programma** — "Çeşmeler we programma barada" ("Gizlinlik, ygtyýarnamalar, wersiýa") →
an About dialog with sources, licenses, privacy text and links.

## 7. What the redesign should improve

- A clear visual hierarchy on Kitaphana: prayer times glanceable in one second; the Quran
  as the hero; tools easy to discover.
- A calmer, less crowded reader top bar; reading comfort first (generous line height for
  Arabic, distinct but harmonious translation block, comfortable margins).
- Consistent bottom sheets (one handle, one title style, one close button position).
- Dense tables (prayer cells, Imsakiýe) that stay legible at 320 dp and at large text.
- Beautiful, accessible dark mode and the three reading themes.
- Clear empty, loading, error and permission states everywhere.

## 8. Deliverables

1. Design system page: tokens (colors light/dark + reading themes, typography incl. Arabic,
   spacing, radii, elevation), icon set guidance (include a custom tesbih icon), components
   (header, cards, list rows, section label, segmented tabs, bottom sheet, dialog, search
   field, stepper, counter pill, timeline item, table row, banners, empty/error states,
   navigation bar, audio panel).
2. High-fidelity frames at 360 × 800 for every screen/sheet/dialog in section 6, in light
   and dark; key screens also at 320 wide and with 1.8× text.
3. Reader in all three reading themes and both page-turn modes; with the audio panel open.
4. A clickable prototype of the main flows: open Quran → navigate to a surah → listen to a
   verse; change prayer place by country → city; add a kaza kind and log one made up.
5. Short notes for the developer on spacing, behavior and states (Flutter Material 3).
