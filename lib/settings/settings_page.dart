import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_ui.dart';

import '../app/about_dialog.dart';
import '../audio/quran_audio_controller.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.dark,
    required this.setDark,
    required this.audio,
    required this.surahNames,
    this.openAlerts,
  });

  /// Prayer-time notification settings; the row is hidden when null.
  final void Function(BuildContext context)? openAlerts;

  final bool dark;
  final ValueChanged<bool> setDark;
  final QuranAudioController Function() audio;
  final Future<Map<int, String>> Function() surahNames;

  void snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    Widget group(List<Widget> tiles) => AppCard(
      child: Column(
        children: [
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const Divider(indent: 56),
            tile,
          ],
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppPageHeader(
              icon: Icons.settings_outlined,
              title: 'Sazlamalar',
            ),
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  // A short page: build every group (no lazy list) so
                  // all settings exist for accessibility and tests.
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Gap.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionLabel('Görnüş', first: true),
                        group([
                          SwitchListTile(
                            key: const Key('settings-dark'),
                            secondary: Icon(
                              dark
                                  ? Icons.dark_mode_outlined
                                  : Icons.light_mode_outlined,
                            ),
                            title: const Text('Garaňky görnüş'),
                            value: dark,
                            onChanged: setDark,
                          ),
                        ]),
                        if (openAlerts case final open?) ...[
                          const SectionLabel('Namaz wagtlary'),
                          group([
                            ListTile(
                              key: const Key('settings-prayer-alerts'),
                              leading: const Icon(Icons.notifications_outlined),
                              title: const Text('Wagt bildirişleri'),
                              subtitle: const Text(
                                'Her wagt üçin bildiriş, ses we öňünden duýduryş',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => open(context),
                            ),
                          ]),
                        ],
                        const SectionLabel('Sesler'),
                        group([
                          ListTile(
                            key: const Key('settings-audio'),
                            leading: const Icon(Icons.library_music_outlined),
                            title: const Text('Ýüklenen sesler'),
                            subtitle: const Text(
                              'Göwrümini görüň we gereksizini pozuň',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => DownloadsPage(
                                  audio: audio(),
                                  surahNames: surahNames,
                                ),
                              ),
                            ),
                          ),
                        ]),
                        const SectionLabel('Programma'),
                        group([
                          ListTile(
                            key: const Key('source-about'),
                            leading: const Icon(Icons.info_outline),
                            title: const Text('Çeşmeler we programma barada'),
                            subtitle: const Text(
                              'Gizlinlik, ygtyýarnamalar, wersiýa',
                            ),
                            onTap: () => showAboutSources(context),
                          ),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _size(int bytes) {
  final mb = bytes / (1024 * 1024);
  return mb >= 100 ? '${mb.round()} MB' : '${mb.toStringAsFixed(1)} MB';
}

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({
    super.key,
    required this.audio,
    required this.surahNames,
  });
  final QuranAudioController audio;
  final Future<Map<int, String>> Function() surahNames;

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  late Future<List<({AudioPackage package, int bytes})>> scan;
  Map<int, String> names = const {};

  @override
  void initState() {
    super.initState();
    scan = widget.audio.scanDownloads();
    widget
        .surahNames()
        .then((n) {
          if (mounted) setState(() => names = n);
        })
        .catchError((Object _) {});
  }

  // A block body: a setState callback must not return the Future.
  void rescan() => setState(() {
    scan = widget.audio.scanDownloads();
  });

  Future<void> delete(AudioPackage p, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ses pozulsynmy?'),
        content: Text(
          '$title enjamdan pozular. Gerek bolsa täzeden ýükläp bolýar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ýatyr'),
          ),
          FilledButton(
            key: const Key('download-delete-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Poz'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.audio.deletePackage(p);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AudioFailure.storage.message)));
      }
    }
    if (mounted) rescan();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ýüklenen sesler')),
    body: SafeArea(
      child: FutureBuilder(
        future: scan,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return Center(
              key: const Key('downloads-error'),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      error is AudioException
                          ? error.failure.message
                          : AudioFailure.initialization.message,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: rescan,
                      child: const Text('Täzeden synanyş'),
                    ),
                  ],
                ),
              ),
            );
          }
          final found = snapshot.data!;
          if (found.isEmpty) {
            return const Center(
              key: Key('downloads-empty'),
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Entek ýüklenen ses ýok. Süräni okaýan wagtyňyz '
                  'ses düwmesinden ýükläp bilersiňiz.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final reciters = {
            for (final r in widget.audio.reciters) r.id: r.name,
          };
          final total = found.fold(0, (a, f) => a + f.bytes);
          return ListView(
            children: [
              ListTile(
                key: const Key('downloads-total'),
                title: Text('Jemi: ${found.length} süre · ${_size(total)}'),
              ),
              const Divider(height: 1),
              for (final f in found)
                Builder(
                  builder: (context) {
                    final p = f.package;
                    final title =
                        '${p.surah}. ${names[p.surah] ?? 'Süre ${p.surah}'}';
                    return ListTile(
                      key: Key('download-${p.reciterId}-${p.surah}'),
                      title: Text(title),
                      subtitle: Text(
                        '${reciters[p.reciterId] ?? p.reciterId} · ${_size(f.bytes)}',
                      ),
                      trailing: IconButton(
                        key: Key('download-delete-${p.reciterId}-${p.surah}'),
                        tooltip: 'Poz',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => delete(p, title),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    ),
  );
}
