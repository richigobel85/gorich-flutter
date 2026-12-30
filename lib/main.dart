import 'package:flutter/material.dart';
import 'app/store.dart';
import 'app/theme.dart';
import 'core/db/app_db.dart';
import 'core/formatters.dart';
import 'ui/sync_sheet.dart';
import 'ui/tabs/analisis_tab.dart';
import 'ui/tabs/beranda_tab.dart';
import 'ui/tabs/chat_tab.dart';
import 'ui/tabs/impian_tab.dart';
import 'ui/tabs/pengaturan_tab.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GoRichApp());
}

class GoRichApp extends StatefulWidget {
  const GoRichApp({super.key});

  @override
  State<GoRichApp> createState() => _GoRichAppState();
}

class _GoRichAppState extends State<GoRichApp> with WidgetsBindingObserver {
  late final GoRichStore _store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = GoRichStore(AppDb());
    _store.init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_store.ready) return;
    if (state == AppLifecycleState.resumed) {
      _store.startAutoWifiSync();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _store.pauseAutoWifiSync();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.lanSync.stopAll();
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final dark = _store.ready ? _store.profile.darkMode : false;
        return MaterialApp(
          title: 'GoRich · Catat bersama',
          debugShowCheckedModeBanner: false,
          theme: buildGoRichTheme(false),
          darkTheme: buildGoRichTheme(true),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: _store.ready
              ? _HomeShell(store: _store)
              : const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}

class _HomeShell extends StatelessWidget {
  final GoRichStore store;
  const _HomeShell({required this.store});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pend = store.pendingCount;
    final online = store.isPeerOnline;

    final tabs = [
      BerandaTab(
        store: store,
        onOpenSync: () => showSyncSheet(context, store),
      ),
      AnalisisTab(store: store),
      ChatTab(store: store),
      ImpianTab(store: store),
      PengaturanTab(
        store: store,
        onOpenSync: () => showSyncSheet(context, store),
      ),
    ];

    final stripText = store.syncingNow
        ? '🔵 Menyinkronkan otomatis di Wi-Fi…'
        : (pend > 0
            ? '🟡 Menunggu sinkronisasi · $pend baru (${rp(store.pendingExpenseTotal)})'
            : (online
                ? '🟢 Pasangan aktif di Wi-Fi · Selalu update (${fmtTimeHm(store.profile.lastSyncAt)})'
                : '🟢 Tersinkron pukul ${fmtTimeHm(store.profile.lastSyncAt)} · Auto-sync Wi-Fi siap'));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                children: const [
                  TextSpan(text: 'Go'),
                  TextSpan(
                    text: 'Rich',
                    style: TextStyle(color: GoRichColors.emeraldBright),
                  ),
                ],
              ),
            ),
            Text(
              'Catat bersama',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: Theme.of(context).hintColor,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: store.toggleDarkMode,
            tooltip: 'Ganti mode gelap',
            icon: Icon(
              dark ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
              size: 20,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(store.profile.name0)),
                ButtonSegment(value: 1, label: Text(store.profile.name1)),
              ],
              selected: {store.activePerson},
              onSelectionChanged: (s) => store.setActivePerson(s.first),
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(38),
          child: InkWell(
            onTap: () => showSyncSheet(context, store),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: pend > 0
                    ? (dark ? const Color(0xFF2B2411) : const Color(0xFFFFF8E1))
                    : (dark ? const Color(0xFF113026) : const Color(0xFFEAF7F1)),
                border: Border(
                  top: BorderSide(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.25)),
                  bottom: BorderSide(
                      color: Theme.of(context)
                          .dividerColor
                          .withValues(alpha: 0.25)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      stripText,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: pend > 0
                            ? (dark
                                ? const Color(0xFFF7D98B)
                                : const Color(0xFF664800))
                            : (dark
                                ? const Color(0xFF6FE0B8)
                                : const Color(0xFF075E48)),
                      ),
                    ),
                  ),
                  if (pend > 0)
                    Text(
                      'Sinkronkan →',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: dark
                            ? const Color(0xFF20B58A)
                            : GoRichColors.emerald,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: tabs[store.tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: store.tabIndex,
        onDestinationSelected: store.setTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Analisis',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.flag_outlined),
            selectedIcon: Icon(Icons.flag),
            label: 'Goals',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
