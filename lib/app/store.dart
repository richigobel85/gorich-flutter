import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../core/analytics/finance_engine.dart';
import '../core/crypto/vault_crypto.dart';
import '../core/db/app_db.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../core/nlp/chat_parser.dart';
import '../core/sync/lan_sync.dart';

class GoRichStore extends ChangeNotifier {
  final AppDb db;
  final LanSyncService lanSync = LanSyncService();
  static const _uuid = Uuid();

  bool ready = false;
  bool syncingNow = false;
  int tabIndex = 0;
  int activePerson = 0; // 0 = Ayah, 1 = Ibu
  bool weeklyMeeting = false;
  String reportMonth = todayIso().substring(0, 7);

  late FamilyProfile profile;
  List<GoalItem> goals = [];
  List<FixedExpenseRule> fixedExpenses = [];
  List<TxItem> rows = [];
  List<ChatNote> chatNotes = [];

  GoRichStore(this.db);

  bool get isPeerOnline => lanSync.isPeerOnline;
  bool get isInviting => lanSync.inviting;

  List<TxItem> get unsyncedRows => rows.where((r) => r.isUnsynced).toList();
  int get pendingCount => unsyncedRows.length;
  int get pendingExpenseTotal => unsyncedRows
      .where((r) => r.txType == -1)
      .fold<int>(0, (s, r) => s + r.amount);

  PaydayRunway get runway => FinanceEngine.computePaydayRunway(
        profile: profile,
        rows: rows,
        fixedExpenses: fixedExpenses,
        goals: goals,
      );

  FinanceTotals get allTotals => runway.all;

  FamilyMeetingReport get meetingReport => FinanceEngine.buildFamilyMeeting(
        weekly: weeklyMeeting,
        profile: profile,
        rows: rows,
        fixedExpenses: fixedExpenses,
        goals: goals,
      );

  Future<void> init() async {
    await reload();
    activePerson = profile.role;
    ready = true;
    notifyListeners();
    await startAutoWifiSync();
  }

  Future<void> startAutoWifiSync() async {
    await lanSync.startAutoPeer(
      db: db,
      onSynced: (merged) async {
        await reload();
      },
      onPeerChanged: () {
        notifyListeners();
      },
    );
    notifyListeners();
  }

  Future<void> pauseAutoWifiSync() async {
    await lanSync.stopAll();
    notifyListeners();
  }

  void _triggerBackgroundPush() {
    if (!lanSync.isPeerOnline) return;
    lanSync.pushToKnownPeer(db).then((merged) async {
      if (merged != null) await reload();
    });
  }

  Future<void> reload() async {
    profile = await db.getProfile();
    goals = await db.getGoals();
    fixedExpenses = await db.getFixedExpenses();
    rows = await db.getTransactions();
    chatNotes = await db.getChatNotes();
    notifyListeners();
  }

  void setTab(int idx) {
    tabIndex = idx;
    notifyListeners();
  }

  void setActivePerson(int p) {
    activePerson = p;
    notifyListeners();
  }

  void setWeeklyMeeting(bool w) {
    weeklyMeeting = w;
    notifyListeners();
  }

  void shiftReportMonth(int delta) {
    if (reportMonth == 'all') {
      reportMonth = todayIso().substring(0, 7);
    } else {
      reportMonth = stepMonthYm(reportMonth, delta);
    }
    notifyListeners();
  }

  void toggleAllPeriod() {
    reportMonth = reportMonth == 'all' ? todayIso().substring(0, 7) : 'all';
    notifyListeners();
  }

  Future<void> toggleDarkMode() async {
    profile = profile.copyWith(
      darkMode: !profile.darkMode,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.saveProfile(profile);
    notifyListeners();
  }

  Future<void> saveSettings({
    required String name0,
    required String name1,
    required int payday0,
    required int payday1,
    required int salary0,
    required int salary1,
    required bool autoSync,
  }) async {
    profile = profile.copyWith(
      name0: name0,
      name1: name1,
      payday0: payday0.clamp(1, 31),
      payday1: payday1.clamp(1, 31),
      salary0: salary0 < 0 ? 0 : salary0,
      salary1: salary1 < 0 ? 0 : salary1,
      autoSync: autoSync,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.saveProfile(profile);
    notifyListeners();
    _triggerBackgroundPush();
  }

  // ---- 1-Click Wi-Fi Pairing & Manual Code Pairing ----

  Future<void> toggleOneClickInvite() async {
    if (lanSync.inviting) {
      lanSync.stopInviteBroadcast();
      notifyListeners();
      return;
    }
    if (!lanSync.isRunning) await startAutoWifiSync();
    await lanSync.startInviteBroadcast(db, () => notifyListeners());
    notifyListeners();
  }

  Future<DiscoveredInvite?> findPartnerInvite() async {
    return await lanSync.listenForInvite(timeout: const Duration(seconds: 6));
  }

  Future<int> acceptDiscoveredInvite({
    required DiscoveredInvite invite,
    required int role,
    required bool clearLocalData,
  }) async {
    await db.joinPartnerRoom(
      roomId: invite.roomId,
      roomPin: invite.roomPin,
      role: role,
      clearLocalData: clearLocalData,
    );
    await reload();
    activePerson = role;
    await startAutoWifiSync();

    // Immediately pull partner's data over Wi-Fi!
    if (invite.port > 0) {
      syncingNow = true;
      notifyListeners();
      try {
        final merged = await lanSync.syncWithPeer(
          db,
          invite.ip,
          invite.port,
          profile.syncSecret,
        );
        await reload();
        return merged;
      } finally {
        syncingNow = false;
        notifyListeners();
      }
    }
    return 0;
  }

  Future<String?> joinPartnerRoom({
    required String rawCode,
    required int role,
    required bool clearLocalData,
  }) async {
    final cleaned = rawCode.trim().toUpperCase().replaceAll(' ', '');
    final m = RegExp(r'^(GR-?[A-Z0-9]{4,10})[-:]([A-Z0-9]{4,8})$')
        .firstMatch(cleaned);
    if (m == null) {
      return 'Format kode tidak valid. Contoh: GR-482910-4829';
    }
    var roomId = m.group(1)!;
    if (!roomId.startsWith('GR-')) roomId = 'GR-${roomId.substring(2)}';
    final pin = m.group(2)!;

    await db.joinPartnerRoom(
      roomId: roomId,
      roomPin: pin,
      role: role,
      clearLocalData: clearLocalData,
    );
    await reload();
    activePerson = role;
    await startAutoWifiSync();
    return null;
  }

  Future<void> saveTransaction(TxItem tx) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final toSave = tx.copyWith(
      updatedAt: now,
      syncedAt: profile.autoSync ? now : null,
      clearSynced: !profile.autoSync,
    );
    await db.upsertTransaction(toSave);
    if (profile.autoSync) {
      profile = profile.copyWith(lastSyncAt: now);
      await db.saveProfile(profile);
    }
    await reload();
    _triggerBackgroundPush();
  }

  Future<void> deleteTransaction(String id) async {
    await db.softDeleteTransaction(id);
    await reload();
    _triggerBackgroundPush();
  }

  Future<void> saveGoal(GoalItem g) async {
    await db.upsertGoal(g);
    await reload();
    _triggerBackgroundPush();
  }

  Future<String?> deleteGoal(String id) async {
    if (goals.length <= 1) return 'Minimal harus ada 1 goal bersama.';
    final saved = allTotals.goalSaved[id] ?? 0;
    if (saved > 0) {
      return 'Tarik dulu saldo ${rp(saved)} sebelum menghapus goal ini.';
    }
    await db.softDeleteGoal(id);
    await reload();
    _triggerBackgroundPush();
    return null;
  }

  Future<void> addFixedExpense(FixedExpenseRule r) async {
    await db.upsertFixedExpense(r);
    await reload();
    _triggerBackgroundPush();
  }

  Future<void> deleteFixedExpense(String id) async {
    await db.softDeleteFixedExpense(id);
    await reload();
    _triggerBackgroundPush();
  }

  Future<void> recordFixedExpense(FixedExpenseRule rec) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await saveTransaction(TxItem(
      id: _uuid.v4(),
      deviceId: profile.deviceId,
      person: rec.person,
      txType: -1,
      amount: rec.amount,
      description: rec.description,
      txDate: todayIso(),
      category: rec.category,
      scope: rec.scope,
      recId: rec.id,
      createdAt: now,
      updatedAt: now,
    ));
  }

  /// Returns list of pending monthly salaries (0 = Ayah, 1 = Ibu) not yet recorded this month.
  List<({int person, String name, int amount, int day})>
      pendingSalariesThisMonth() {
    final ym = todayIso().substring(0, 7);
    final monthIncomes = rows
        .where((r) =>
            r.deletedAt == null && r.txType == 1 && r.txDate.startsWith(ym))
        .toList();
    final result = <({int person, String name, int amount, int day})>[];
    for (final p in [0, 1]) {
      final sal = p == 0 ? profile.salary0 : profile.salary1;
      final day = p == 0 ? profile.payday0 : profile.payday1;
      if (sal <= 0) continue;
      final already = monthIncomes.any((r) =>
          r.person == p &&
          (r.category == 'Gaji' ||
              r.description.toLowerCase().contains('gaji')));
      if (!already) {
        result.add((person: p, name: profile.nameOf(p), amount: sal, day: day));
      }
    }
    return result;
  }

  Future<void> recordMonthlySalary(int person) async {
    final sal = person == 0 ? profile.salary0 : profile.salary1;
    if (sal <= 0) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await saveTransaction(TxItem(
      id: _uuid.v4(),
      deviceId: profile.deviceId,
      person: person,
      txType: 1,
      amount: sal,
      description: 'Gaji bulanan ${profile.nameOf(person)}',
      txDate: todayIso(),
      category: 'Gaji',
      scope: 'bersama',
      createdAt: now,
      updatedAt: now,
    ));
  }

  Future<ParsedDraft?> handleChatInput(String input) async {
    final txt = input.trim();
    if (txt.isEmpty) return null;

    if (ChatParser.isSimulationQuery(txt)) {
      final sim = FinanceEngine.simulateDecision(
        input: txt,
        profile: profile,
        rows: rows,
        fixedExpenses: fixedExpenses,
        goals: goals,
      );
      if (sim != null) {
        await db.addChatNote(ChatNote(
          id: _uuid.v4(),
          person: activePerson,
          question: txt,
          answer: sim,
          isSimulation: true,
          txDate: todayIso(),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ));
        await reload();
        return null;
      }
    }

    final startsQuery =
        RegExp(r'^(cek|lihat|berapa|saldo|sisa|aman)\b|\?$', caseSensitive: false)
            .hasMatch(txt);
    if (RegExp(r'\d').hasMatch(txt) && !startsQuery) {
      final draft = ChatParser.parse(txt, goals: goals);
      if (draft != null) return draft;
    }

    final reply = FinanceEngine.answerQuery(
      input: txt,
      profile: profile,
      rows: rows,
      fixedExpenses: fixedExpenses,
      goals: goals,
      pendingSyncCount: pendingCount,
    );
    await db.addChatNote(ChatNote(
      id: _uuid.v4(),
      person: activePerson,
      question: txt,
      answer: reply,
      isSimulation: false,
      txDate: todayIso(),
      createdAt: DateTime.now().millisecondsSinceEpoch,
    ));
    await reload();
    return null;
  }

  Future<void> clearChatNotes() async {
    await db.clearChatNotes();
    await reload();
  }

  /// Manual 1-tap "Sinkronkan Sekarang" over Wi-Fi
  Future<int> syncNowOverWifi() async {
    syncingNow = true;
    notifyListeners();
    try {
      if (!lanSync.isRunning) await startAutoWifiSync();
      if (lanSync.isPeerOnline) {
        final merged = await lanSync.pushToKnownPeer(db);
        if (merged != null) {
          await reload();
          return merged;
        }
      }
      // Wait briefly for heartbeat discovery
      await Future<void>.delayed(const Duration(seconds: 4));
      if (lanSync.isPeerOnline) {
        final merged = await lanSync.pushToKnownPeer(db);
        if (merged != null) {
          await reload();
          return merged;
        }
      }
      throw Exception(
          'HP pasangan belum terdeteksi di Wi-Fi yang sama. Pastikan GoRich sedang terbuka di kedua HP dan sudah terhubung ruang yang sama.');
    } finally {
      syncingNow = false;
      notifyListeners();
    }
  }

  Future<int> syncOverLanManual(String ip, int port) async {
    syncingNow = true;
    notifyListeners();
    try {
      final merged =
          await lanSync.syncWithPeer(db, ip, port, profile.syncSecret);
      await reload();
      return merged;
    } finally {
      syncingNow = false;
      notifyListeners();
    }
  }

  Future<void> shareEncryptedDeltaFile() async {
    final json = await db.exportSnapshotJson(deltaOnly: false);
    final enc = await VaultCrypto.encryptWithPassword(json, profile.syncSecret);
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/gorich-sync-${todayIso()}.gorichsync');
    await f.writeAsString(enc);
    await Share.shareXFiles(
      [XFile(f.path)],
      text:
          'Paket sinkronisasi GoRich (Ruang ${profile.roomId}). Buka GoRich → Sinkronkan → Gabung dari WA.',
    );
  }

  Future<int?> importEncryptedDeltaFile() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    if (picked == null || picked.files.single.path == null) return null;
    final content = await File(picked.files.single.path!).readAsString();
    final plain =
        await VaultCrypto.decryptWithPassword(content, profile.syncSecret);
    final merged = await db.mergeIncomingJson(plain);
    await reload();
    return merged;
  }

  Future<void> shareEncryptedBackup(String password) async {
    final json = await db.exportSnapshotJson(deltaOnly: false);
    final enc = await VaultCrypto.encryptWithPassword(json, password);
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/gorich-backup-${todayIso()}.gorich');
    await f.writeAsString(enc);
    await Share.shareXFiles([XFile(f.path)], text: 'Backup terenkripsi GoRich');
  }

  Future<int?> restoreEncryptedBackup(String password) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    if (picked == null || picked.files.single.path == null) return null;
    final content = await File(picked.files.single.path!).readAsString();
    final plain = await VaultCrypto.decryptWithPassword(content, password);
    final merged = await db.mergeIncomingJson(plain);
    await reload();
    return merged;
  }

  Future<void> shareCsvExport() async {
    String q(String v) => '"${v.replaceAll('"', '""')}"';
    final lines = <String>[
      'Tanggal,Pencatat,Jenis,Keterangan,Nominal,Kategori,Kepemilikan,Tersinkron',
      ...rows.map((r) => [
            r.txDate,
            profile.nameOf(r.person),
            typeLabel(r.txType),
            r.description,
            '${r.amount}',
            r.category,
            r.scope,
            r.isUnsynced ? 'Belum' : 'Ya',
          ].map(q).join(',')),
    ];
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/gorich-laporan-${todayIso()}.csv');
    await f.writeAsString('\uFEFF${lines.join('\n')}');
    await Share.shareXFiles([XFile(f.path)], text: 'Laporan CSV GoRich');
  }

  Future<void> resetDemo() async {
    await db.resetDemo();
    await reload();
  }

  Future<void> clearAllTx() async {
    await db.clearTransactions();
    await reload();
  }
}
