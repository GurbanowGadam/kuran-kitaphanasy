import 'dart:async';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'startup_page.dart';
import '../library.dart';
import '../reader_data.dart';
import '../reader/presentation/reader.dart';
import '../library/data/book_repository.dart';
import '../reader/settings/reader_preferences.dart';
import '../audio/quran_audio_controller.dart';
import '../settings/settings_page.dart';
import '../trackers/data/tracker_book.dart';
import '../trackers/presentation/kaza_page.dart';
import '../tesbih/data/tesbih_store.dart';
import '../tesbih/presentation/tesbih_page.dart';
import '../books/data/book_repository.dart';
import '../books/presentation/book_reader_page.dart';
import '../prayer_times/alerts/prayer_alerts_controller.dart';
import '../prayer_times/alerts/prayer_alerts_sheet.dart';
import '../prayer_times/alerts/prayer_notifier.dart';
import '../prayer_times/domain/hijri_calendar.dart';
import '../prayer_times/domain/prayer_timetable.dart';
import '../prayer_times/domain/world_cities.dart';
import '../prayer_times/location/device_location.dart';
import '../prayer_times/location/prayer_location_controller.dart';
import '../prayer_times/presentation/monthly_times_page.dart';
import '../prayer_times/presentation/prayer_times_card.dart';
import '../prayer_times/presentation/religious_days_page.dart';

class QuranApp extends StatefulWidget {
  const QuranApp({
    super.key,
    this.data,
    this.repository,
    this.store,
    this.trackerStore,
    this.tesbihStore,
    this.prayerNotifier,
    this.soundPreview,
    this.loadPrayerTimetable,
    this.loadHijriCalendar,
    this.deviceLocation,
    this.loadWorldCities,
    this.audioController,
    this.onStartupReady,
  });

  /// Called after the first library or recoverable error frame is laid out.
  /// Only the production entry point defers engine submission, not widget tests.
  final VoidCallback? onStartupReady;
  final Future<ReaderData>? data;
  final BookRepository? repository;
  final ReaderStore? store;
  final TrackerStore? trackerStore;
  final TesbihStore? tesbihStore;

  /// Prayer-time notifications; tests get a no-op unless they pass one.
  final PrayerNotifier? prayerNotifier;
  final AlertSoundPreview? soundPreview;

  /// Bundled prayer tables; tests pass already parsed ones.
  final Future<List<PrayerProvince>> Function()? loadPrayerTimetable;
  final Future<HijriCalendar> Function()? loadHijriCalendar;

  /// The phone's position for prayer times; tests never ask unless given one.
  final DeviceLocation? deviceLocation;
  final Future<WorldCities> Function()? loadWorldCities;
  final QuranAudioController? audioController;
  @override
  State<QuranApp> createState() => _QuranAppState();
}

class _QuranAppState extends State<QuranApp> {
  bool dark = false, reading = false;
  late final BookRepository repository =
      widget.repository ?? BundledBookRepository();
  late final ReaderStore store =
      widget.store ??
      (widget.data != null
          ? MemoryReaderStore()
          : SharedPreferencesReaderStore());
  LibraryBook? selectedBook;
  late final ShelfRepository shelfRepository = ShelfRepository();

  /// Bottom navigation: 0 Kitaphana, 1 Tesbih, 2 Sazlamalar. (The Hasaplar
  /// tab was removed 2026-12-24; kaza is a Kitaphana tool, read on opening.)
  int tab = 0;

  late final PrayerAlerts alerts = PrayerAlerts(
    store: store,
    notifier:
        widget.prayerNotifier ??
        (widget.data != null ? NoopPrayerNotifier() : LocalPrayerNotifier()),
    loadTimetable: widget.loadPrayerTimetable,
  );
  late final AlertSoundPreview soundPreview =
      widget.soundPreview ?? JustAudioSoundPreview();

  /// The prayer card's place; the alerts follow every change.
  late final PrayerLocation prayerLocation =
      PrayerLocation(
          store: store,
          device:
              widget.deviceLocation ??
              (widget.data != null
                  ? const NoDeviceLocation()
                  : ChannelDeviceLocation()),
          loadCities: widget.loadWorldCities,
          // Before alerts.start() the notifier is not ready; start() schedules.
        )
        ..onPlaceChanged = () {
          if (alerts.loaded) unawaited(alerts.reschedule());
        };
  void openAlerts(BuildContext context) =>
      showPrayerAlertsSheet(context, alerts, soundPreview);

  /// Tesbih is built (and its storage read) on first visit.
  bool tesbihOpened = false;
  late final TesbihBook tesbih = TesbihBook(
    widget.tesbihStore ??
        (widget.data != null
            ? MemoryTesbihStore()
            : SharedPreferencesTesbihStore()),
  );

  /// The kaza tracker, read when Kaza hasaby is first opened.
  late final TrackerBook trackers = TrackerBook(
    store:
        widget.trackerStore ??
        (widget.data != null
            ? MemoryTrackerStore()
            : SharedPreferencesTrackerStore()),
  );

  /// One player for the reader and Sazlamalar, so deleting a recording there
  /// stops it here. Created lazily; its constructor never touches plugins.
  QuranAudioController? ownedAudio;
  QuranAudioController get audio =>
      widget.audioController ?? (ownedAudio ??= QuranAudioController());
  late final PreferenceWriter libraryWriter = PreferenceWriter(
    store,
    '_library',
  );

  bool initializing = true;
  bool initializationFailed = false;
  bool startupNotified = false;
  final loadedBooks = <String, Future<ReaderData>>{};

  Future<ReaderData> loadBook(String id) => loadedBooks.putIfAbsent(id, () {
    final future =
        widget.data ?? Future<ReaderData>.sync(() => repository.load(id));
    // Observe preload failures immediately, even when no reader is mounted.
    // Keep the original failed future for the actionable book error screen.
    future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return future;
  });

  @override
  void initState() {
    super.initState();
    widget.data?.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    // Start after layout, which also runs while the native first frame is
    // deferred. Never await a submitted/rasterized frame: that would deadlock.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) initialize();
    });
  }

  Future<void> initialize() async {
    setState(() {
      initializing = true;
      initializationFailed = false;
    });
    try {
      final saved = await store.read('_library');
      if (!mounted) return;
      setState(() {
        if (saved?['version'] == 1 && saved?['dark'] is bool) {
          dark = saved!['dark'] as bool;
        }
        initializing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        initializing = false;
        initializationFailed = true;
      });
    }
    // The state change schedules the library/error layout. Release only at its
    // end, never while the pending page is still the current render tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!startupNotified) {
        startupNotified = true;
        widget.onStartupReady?.call();
        // On the very first start, after the library is on screen: the
        // location permission (prayer times for this place), then the
        // notification permission; then the alerts are scheduled.
        if (!initializationFailed) {
          unawaited(prayerLocation.startup().whenComplete(alerts.start));
        }
      }
      // Warm validated data only after the themed library has laid out.
      if (!initializationFailed && repository.books.isNotEmpty) {
        loadBook(repository.books.first.id);
      }
    });
  }

  Future<List<PrayerProvince>> loadTimetable() =>
      (widget.loadPrayerTimetable ?? loadBundledPrayerTimetable)();
  Future<HijriCalendar> loadHijri() =>
      (widget.loadHijriCalendar ?? loadBundledHijriCalendar)();

  void openTool(BuildContext context, LibraryTool tool) {
    if (tool == LibraryTool.tesbih) {
      // A shortcut: the same Tesbih tab as the bottom menu's.
      setState(() {
        tab = 1;
        tesbihOpened = true;
      });
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => switch (tool) {
          LibraryTool.kaza => KazaPage(book: trackers),
          LibraryTool.imsakiye => MonthlyTimesPage(
            location: prayerLocation,
            load: loadTimetable,
            loadHijri: loadHijri,
          ),
          LibraryTool.religious => ReligiousDaysPage(loadHijri: loadHijri),
          LibraryTool.tesbih => const SizedBox.shrink(),
        },
      ),
    );
  }

  void setTheme(bool value) {
    setState(() => dark = value);
    libraryWriter.schedule({'version': 1, 'dark': dark});
    libraryWriter.flush();
  }

  @override
  void dispose() {
    libraryWriter.dispose();
    alerts.dispose();
    prayerLocation.dispose();
    trackers.dispose();
    ownedAudio?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kuran Kitaphanasy',
      debugShowCheckedModeBanner: false,
      // Restored preferences must apply on the first library frame, not fade
      // through the temporary launch palette.
      themeAnimationDuration: Duration.zero,
      theme: buildAppTheme(dark: dark),
      home: initializing || initializationFailed
          ? StartupPage(failed: initializationFailed, retry: initialize)
          : IndexedStack(
              index: reading ? 1 : 0,
              children: [
                PopScope(
                  canPop: tab == 0,
                  onPopInvokedWithResult: (didPop, result) {
                    if (!didPop && tab != 0) setState(() => tab = 0);
                  },
                  child: Scaffold(
                    body: IndexedStack(
                      index: tab,
                      children: [
                        LibraryPage(
                          dark: dark,
                          books: repository.books,
                          openTool: openTool,
                          prayerTimes: PrayerTimesCard(
                            store: store,
                            load: loadTimetable,
                            loadHijri: loadHijri,
                            location: prayerLocation,
                            alertsPanel: (context) => PrayerAlertsPanel(
                              alerts: alerts,
                              preview: soundPreview,
                              title: false,
                            ),
                          ),
                          openBook: (book) => setState(() {
                            selectedBook = book;
                            reading = true;
                          }),
                          openShelfBook: (context, book) =>
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => BookReaderPage(
                                    book: book,
                                    repository: shelfRepository,
                                    store: store,
                                  ),
                                ),
                              ),
                        ),
                        tesbihOpened
                            ? TesbihPage(book: tesbih)
                            : const SizedBox.shrink(),
                        SettingsPage(
                          dark: dark,
                          setDark: setTheme,
                          openAlerts: openAlerts,
                          audio: () => audio,
                          surahNames: () async =>
                              (await loadBook(repository.books.first.id)).names,
                        ),
                      ],
                    ),
                    bottomNavigationBar: NavigationBar(
                      key: const Key('main-navigation'),
                      // Icons only; each name shows as a tooltip on long press.
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysHide,
                      height: 60,
                      selectedIndex: tab,
                      onDestinationSelected: (i) => setState(() {
                        tab = i;
                        if (i == 1) tesbihOpened = true;
                      }),
                      destinations: [
                        const NavigationDestination(
                          key: Key('tab-library'),
                          icon: Icon(Icons.auto_stories_outlined),
                          selectedIcon: Icon(Icons.auto_stories),
                          label: 'Kitaphana',
                        ),
                        const NavigationDestination(
                          key: Key('tab-tesbih'),
                          icon: TesbihIcon(),
                          selectedIcon: TesbihIcon(filled: true),
                          label: 'Tesbih',
                        ),
                        const NavigationDestination(
                          key: Key('tab-settings'),
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings),
                          label: 'Sazlamalar',
                        ),
                      ],
                    ),
                  ),
                ),
                if (selectedBook != null)
                  FutureBuilder<ReaderData>(
                    // A different book must not inherit the previous snapshot.
                    key: ValueKey(selectedBook!.id),
                    future: loadBook(selectedBook!.id),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        return Reader(
                          key: ValueKey(selectedBook!.id),
                          bookId: selectedBook!.id,
                          store: store,
                          audioController: audio,
                          data: loadBook(selectedBook!.id),
                          active: reading,
                          goHome: () => setState(() => reading = false),
                        );
                      }
                      // FutureBuilder retains the previous error while a retry waits.
                      final failed =
                          snapshot.connectionState == ConnectionState.done &&
                          snapshot.hasError;
                      final media = MediaQuery.of(context);
                      return PopScope(
                        canPop: !reading,
                        onPopInvokedWithResult: (didPop, result) {
                          if (!didPop && reading) {
                            setState(() => reading = false);
                          }
                        },
                        child: Scaffold(
                          key: Key(
                            failed ? 'reader-load-error' : 'reader-loading',
                          ),
                          body: SafeArea(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (failed) ...[
                                    const Padding(
                                      padding: EdgeInsets.all(24),
                                      child: Text(
                                        'Maglumat ýüklenmedi. Çaklama tekst görkezilmeýär.',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                    FilledButton(
                                      key: const Key('reader-load-retry'),
                                      onPressed: () => setState(() {
                                        loadedBooks.remove(selectedBook!.id);
                                      }),
                                      child: const Text('Täzeden synanyş'),
                                    ),
                                  ] else
                                    SizedBox(
                                      width: 112,
                                      child: LinearProgressIndicator(
                                        value:
                                            media.disableAnimations ||
                                                media.accessibleNavigation
                                            ? 0
                                            : null,
                                      ),
                                    ),
                                  TextButton(
                                    key: const Key('reader-load-home'),
                                    onPressed: () =>
                                        setState(() => reading = false),
                                    child: const Text('Kitaphana'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
