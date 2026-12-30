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

  // Filter Beranda
  String searchQuery = '';
  String filterType = 'all';
  String filterScope = 'all';
  String filterCat = 'all';

  late FamilyProfile profile;
  List<WalletItem> wallets = [];
  List<GoalItem> goals = [];
  List<AgreementItem> agreements = [];
  List<RecurringRule> recurring = [];
  List<TxItem> rows = [];
  List<ChatNote> chatNotes = [];

  ({String ip, int port})? lanHostInfo;

  GoRichStore(this.db);

  List<String> get walletNames => wallets.map((e) => e.name).toList();
  List<TxItem> get unsyncedRows => rows.where((r) => r.isUnsynced).toList();
  int get pendingCount => unsyncedRows.length;
  int get pendingExpenseTotal => unsyncedRows
      .where((r) => r.txType == -1)
      .fold<int>(0, (s, r) => s + r.amount);

  PaydayRunway get runway => FinanceEngine.computePaydayRunway(
        profile: profile,
        rows: rows,
        recurring: recurring,
        wallets: walletNames,
        goals: goals,
      );

  FinanceTotals get allTotals => runway.all;

  FamilyMeetingReport get meetingReport => FinanceEngine.buildFamilyMeeting(
        weekly: weeklyMeeting,
        rows: rows,
        recurring: recurring,
        wallets: walletNames,
        goals: goals,
      );

  Future<void> init() async {
    await reload();
    activePerson = profile.role;
    ready = true;
    notifyListeners();
  }

  Future<void> reload() async {
    profile = await db.getProfile();
    wallets = await db.getWallets();
    goals = await db.getGoals();
    agreements = await db.getAgreements();
    recurring = await db.getRecurring();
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

  void updateFilter({String? q, String? t, String? scope, String? cat}) {
    if (q != null) searchQuery = q;
    if (t != null) filterType = t;
    if (scope != null) filterScope = scope;
    if (cat != null) filterCat = cat;
    notifyListeners();
  }

  void resetFilter() {
    searchQuery = '';
    filterType = 'all';
    filterScope = 'all';
    filterCat = 'all';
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

  Future<void> updateProfilePrefs({
    required String name0,
    required String name1,
    required int payday,
  }) async {
    profile = profile.copyWith(
      name0: name0,
      name1: name1,
      payday: payday.clamp(1, 31),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.saveProfile(profile);
    notifyListeners();
  }

  Future<void> updateBudget(int amount, String scope) async {
    profile = profile.copyWith(
      budget: amount < 0 ? 0 : amount,
      budgetScope: scope,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.saveProfile(profile);
    notifyListeners();
  }

  Future<void> setAutoSync(bool v) async {
    profile = profile.copyWith(
      autoSync: v,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.saveProfile(profile);
    notifyListeners();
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
  }

  Future<void> deleteTransaction(String id) async {
    await db.softDeleteTransaction(id);
    await reload();
  }

  Future<int> markSyncedNow() async {
    syncingNow = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final count = await db.markAllSynced();
    syncingNow = false;
    await reload();
    return count;
  }

  Future<void> addWallet(String name) async {
    if (wallets.any((w) => w.name.toLowerCase() == name.toLowerCase())) return;
    await db.addWallet(name);
    await reload();
  }

  Future<void> saveGoal(GoalItem g) async {
    await db.upsertGoal(g);
    await reload();
  }

  Future<String?> deleteGoal(String id) async {
    if (goals.length <= 1) return 'Minimal harus ada 1 impian bersama.';
    final saved = allTotals.goalSaved[id] ?? 0;
    if (saved > 0) {
      return 'Tarik dulu saldo ${rp(saved)} sebelum menghapus impian ini.';
    }
    await db.softDeleteGoal(id);
    await reload();
    return null;
  }

  Future<void> addAgreement(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    await db.upsertAgreement(AgreementItem(
      id: _uuid.v4(),
      text: clean,
      isDone: false,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    await reload();
  }

  Future<void> toggleAgreement(AgreementItem item) async {
    await db.upsertAgreement(item.copyWith(
      isDone: !item.isDone,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    ));
    await reload();
  }

  Future<void> deleteAgreement(String id) async {
    await db.softDeleteAgreement(id);
    await reload();
  }

  Future<void> addRecurring(RecurringRule r) async {
    await db.upsertRecurring(r);
    await reload();
  }

  Future<void> deleteRecurring(String id) async {
    await db.softDeleteRecurring(id);
    await reload();
  }

  Future<void> recordRecurring(RecurringRule rec) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await saveTransaction(TxItem(
      id: _uuid.v4(),
      deviceId: profile.deviceId,
      person: rec.person,
      txType: rec.txType,
      amount: rec.amount,
      description: rec.description,
      txDate: todayIso(),
      category: rec.category,
      scope: rec.scope,
      walletName: rec.walletName,
      recId: rec.id,
      createdAt: now,
      updatedAt: now,
    ));
  }

  /// Returns a [ParsedDraft] if the message should open the confirm dialog,
  /// otherwise handles simulation / Q&A and returns null.
  Future<ParsedDraft?> handleChatInput(String input) async {
    final txt = input.trim();
    if (txt.isEmpty) return null;

    if (ChatParser.isSimulationQuery(txt)) {
      final sim = FinanceEngine.simulateDecision(
        input: txt,
        profile: profile,
        rows: rows,
        recurring: recurring,
        wallets: walletNames,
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
      final draft = ChatParser.parse(
        txt,
        wallets: walletNames,
        goals: goals,
      );
      if (draft != null) return draft;
    }

    final reply = FinanceEngine.answerQuery(
      input: txt,
      profile: profile,
      rows: rows,
      recurring: recurring,
      wallets: walletNames,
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

  // ---- Zero-Server Sync & Encrypted Backup ----

  Future<({String ip, int port})> toggleLanHost() async {
    if (lanSync.isHosting) {
      await lanSync.stopHost();
      lanHostInfo = null;
      notifyListeners();
      return (ip: '', port: 0);
    }
    final info = await lanSync.startHost(db, profile.roomKey);
    lanHostInfo = info;
    notifyListeners();
    return info;
  }

  Future<int> syncOverLan(String ip, int port) async {
    syncingNow = true;
    notifyListeners();
    try {
      final merged = await lanSync.syncWithPeer(db, ip, port, profile.roomKey);
      await reload();
      return merged;
    } finally {
      syncingNow = false;
      notifyListeners();
    }
  }

  Future<void> shareEncryptedDeltaFile() async {
    final json = await db.exportSnapshotJson(deltaOnly: false);
    final enc = await VaultCrypto.encryptWithPassword(json, profile.roomKey);
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/gorich-sync-${todayIso()}.gorichsync');
    await f.writeAsString(enc);
    await Share.shareXFiles(
      [XFile(f.path)],
      text: 'Paket sinkronisasi terenkripsi GoRich (Ruang ${profile.roomId})',
    );
  }

  Future<int?> importEncryptedDeltaFile() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    if (picked == null || picked.files.single.path == null) return null;
    final content = await File(picked.files.single.path!).readAsString();
    final plain = await VaultCrypto.decryptWithPassword(content, profile.roomKey);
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
      'Tanggal,Pencatat,Jenis,Keterangan,Nominal,Kategori,Kepemilikan,Dompet,Tersinkron',
      ...rows.map((r) => [
            r.txDate,
            profile.nameOf(r.person),
            typeLabel(r.txType),
            r.description,
            '${r.amount}',
            r.category,
            r.scope,
            r.walletName,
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
