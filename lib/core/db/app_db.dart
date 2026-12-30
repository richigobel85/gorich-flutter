import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../crypto/vault_crypto.dart';
import '../formatters.dart';
import '../models.dart';

class AppDb {
  static const _uuid = Uuid();
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final dbPath = p.join(dir, 'gorich_v1.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (database, version) async {
        await _createSchema(database);
        await _seedDemo(database);
      },
    );
    return _db!;
  }

  Future<void> _createSchema(Database d) async {
    await d.execute('''
      CREATE TABLE family_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        room_id TEXT NOT NULL,
        room_key TEXT NOT NULL,
        device_id TEXT NOT NULL,
        role INTEGER NOT NULL DEFAULT 0,
        name_0 TEXT NOT NULL DEFAULT 'Ayah',
        name_1 TEXT NOT NULL DEFAULT 'Ibu',
        payday INTEGER NOT NULL DEFAULT 25,
        budget INTEGER NOT NULL DEFAULT 5500000,
        budget_scope TEXT NOT NULL DEFAULT 'all',
        dark_mode INTEGER NOT NULL DEFAULT 0,
        auto_sync INTEGER NOT NULL DEFAULT 0,
        last_sync_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL
      )
    ''');
    await d.execute('''
      CREATE TABLE wallets (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await d.execute('''
      CREATE TABLE goals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        target_amount INTEGER NOT NULL,
        deadline_ym TEXT,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await d.execute('''
      CREATE TABLE agreements (
        id TEXT PRIMARY KEY,
        text TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await d.execute('''
      CREATE TABLE recurring_rules (
        id TEXT PRIMARY KEY,
        person INTEGER NOT NULL,
        tx_type INTEGER NOT NULL,
        amount INTEGER NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        scope TEXT NOT NULL DEFAULT 'bersama',
        wallet_name TEXT NOT NULL,
        day_of_month INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER
      )
    ''');
    await d.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        device_id TEXT NOT NULL,
        person INTEGER NOT NULL,
        tx_type INTEGER NOT NULL,
        amount INTEGER NOT NULL,
        description TEXT NOT NULL,
        tx_date TEXT NOT NULL,
        category TEXT NOT NULL,
        scope TEXT NOT NULL DEFAULT 'bersama',
        wallet_name TEXT NOT NULL,
        goal_id TEXT,
        rec_id TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER,
        synced_at INTEGER
      )
    ''');
    await d.execute(
        'CREATE INDEX idx_tx_date ON transactions(tx_date DESC, created_at DESC)');
    await d.execute('CREATE INDEX idx_tx_updated ON transactions(updated_at)');
    await d.execute('''
      CREATE TABLE chat_notes (
        id TEXT PRIMARY KEY,
        person INTEGER NOT NULL,
        question TEXT NOT NULL,
        answer TEXT NOT NULL,
        is_simulation INTEGER NOT NULL DEFAULT 0,
        tx_date TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _seedDemo(Database d) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final lastSync = now - 2 * 3600 * 1000;
    final devId = _uuid.v4().substring(0, 8);
    final roomId = 'GR-${_uuid.v4().substring(0, 6).toUpperCase()}';
    final roomKey = VaultCrypto.generateRoomKey();

    await d.insert(
      'family_profile',
      FamilyProfile(
        roomId: roomId,
        roomKey: roomKey,
        deviceId: devId,
        role: 0,
        name0: 'Ayah',
        name1: 'Ibu',
        payday: 25,
        budget: 5500000,
        budgetScope: 'all',
        darkMode: false,
        autoSync: false,
        lastSyncAt: lastSync,
        updatedAt: now,
      ).toMap(),
    );

    for (final w in ['Tunai', 'Bank', 'E-Wallet']) {
      await d.insert(
          'wallets', WalletItem(id: _uuid.v4(), name: w, updatedAt: now).toMap());
    }

    const g1 = 'goal-liburan';
    const g2 = 'goal-darurat';
    await d.insert(
      'goals',
      GoalItem(
        id: g1,
        title: 'Liburan keluarga',
        targetAmount: 10000000,
        deadlineYm: addMonthsYm(6),
        updatedAt: now,
      ).toMap(),
    );
    await d.insert(
      'goals',
      GoalItem(
        id: g2,
        title: 'Dana darurat',
        targetAmount: 15000000,
        deadlineYm: addMonthsYm(12),
        updatedAt: now,
      ).toMap(),
    );

    await d.insert(
      'agreements',
      AgreementItem(
        id: _uuid.v4(),
        text: 'Sisihkan minimal 20% pendapatan ke Impian setiap habis gajian',
        isDone: true,
        updatedAt: now,
      ).toMap(),
    );
    await d.insert(
      'agreements',
      AgreementItem(
        id: _uuid.v4(),
        text: 'Belanja rumah tangga di atas Rp500.000 disimulasikan dulu di Chat',
        isDone: false,
        updatedAt: now,
      ).toMap(),
    );

    final recs = [
      RecurringRule(
          id: 'rec1',
          person: 0,
          txType: 1,
          amount: 6500000,
          description: 'Gaji bulanan Ayah',
          category: 'Gaji',
          scope: 'bersama',
          walletName: 'Bank',
          dayOfMonth: 25,
          updatedAt: now),
      RecurringRule(
          id: 'rec2',
          person: 1,
          txType: 1,
          amount: 5500000,
          description: 'Gaji bulanan Ibu',
          category: 'Gaji',
          scope: 'bersama',
          walletName: 'Bank',
          dayOfMonth: 25,
          updatedAt: now),
      RecurringRule(
          id: 'rec3',
          person: 1,
          txType: -1,
          amount: 650000,
          description: 'Listrik & internet rumah',
          category: 'Tagihan',
          scope: 'bersama',
          walletName: 'E-Wallet',
          dayOfMonth: 5,
          updatedAt: now),
      RecurringRule(
          id: 'rec4',
          person: 0,
          txType: -1,
          amount: 1200000,
          description: 'Cicilan rumah / kos',
          category: 'Tagihan',
          scope: 'bersama',
          walletName: 'Bank',
          dayOfMonth: 10,
          updatedAt: now),
    ];
    for (final r in recs) {
      await d.insert('recurring_rules', r.toMap());
    }

    final t = todayIso();
    final y = shiftDateIso(-1);
    final d2 = shiftDateIso(-2);
    final d3 = shiftDateIso(-4);
    final prevYm = stepMonthYm(t.substring(0, 7), -1);

    final demoRows = <TxItem>[
      // Bulan lalu
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: 1, amount: 6500000, description: 'Gaji bulan lalu', txDate: '$prevYm-05', category: 'Gaji', scope: 'bersama', walletName: 'Bank', createdAt: lastSync - 900000, updatedAt: lastSync - 900000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 1, txType: 1, amount: 5500000, description: 'Gaji bulan lalu', txDate: '$prevYm-05', category: 'Gaji', scope: 'bersama', walletName: 'Bank', createdAt: lastSync - 890000, updatedAt: lastSync - 890000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: -1, amount: 1200000, description: 'Cicilan rumah / kos', txDate: '$prevYm-12', category: 'Tagihan', scope: 'bersama', walletName: 'Bank', createdAt: lastSync - 850000, updatedAt: lastSync - 850000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 1, txType: -1, amount: 650000, description: 'Listrik & internet', txDate: '$prevYm-12', category: 'Tagihan', scope: 'bersama', walletName: 'E-Wallet', createdAt: lastSync - 840000, updatedAt: lastSync - 840000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 1, txType: -1, amount: 1400000, description: 'Belanja bulanan', txDate: '$prevYm-15', category: 'Belanja', scope: 'bersama', walletName: 'E-Wallet', createdAt: lastSync - 830000, updatedAt: lastSync - 830000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: -1, amount: 450000, description: 'Makan & kopi bulan lalu', txDate: '$prevYm-20', category: 'Makan & Minum', scope: 'bersama', walletName: 'Tunai', createdAt: lastSync - 820000, updatedAt: lastSync - 820000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: 2, amount: 1500000, description: 'Nabung dana darurat', txDate: '$prevYm-20', category: 'Tabungan', scope: 'bersama', walletName: 'Bank', goalId: g2, createdAt: lastSync - 810000, updatedAt: lastSync - 810000, syncedAt: lastSync),
      // Bulan ini
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: 1, amount: 6500000, description: 'Gaji bulanan Ayah', txDate: d3, category: 'Gaji', scope: 'bersama', walletName: 'Bank', recId: 'rec1', createdAt: lastSync - 500000, updatedAt: lastSync - 500000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 1, txType: 1, amount: 5500000, description: 'Gaji bulanan Ibu', txDate: d3, category: 'Gaji', scope: 'bersama', walletName: 'E-Wallet', recId: 'rec2', createdAt: lastSync - 490000, updatedAt: lastSync - 490000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: 1, amount: 800000, description: 'Kas tunai rumah', txDate: d3, category: 'Lainnya', scope: 'bersama', walletName: 'Tunai', createdAt: lastSync - 480000, updatedAt: lastSync - 480000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: -1, amount: 1200000, description: 'Cicilan rumah / kos', txDate: d2, category: 'Tagihan', scope: 'bersama', walletName: 'Bank', recId: 'rec4', createdAt: lastSync - 400000, updatedAt: lastSync - 400000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 1, txType: -1, amount: 1650000, description: 'Belanja bulanan & pasar', txDate: y, category: 'Belanja', scope: 'bersama', walletName: 'E-Wallet', createdAt: lastSync - 300000, updatedAt: lastSync - 300000, syncedAt: lastSync),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: 2, amount: 2500000, description: 'Nabung liburan keluarga', txDate: y, category: 'Tabungan', scope: 'bersama', walletName: 'Bank', goalId: g1, createdAt: lastSync - 200000, updatedAt: lastSync - 200000, syncedAt: lastSync),
      // 3 transaksi lokal baru (belum disinkronkan = Rp325.000)
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: -1, amount: 120000, description: 'Kopi & sarapan pagi', txDate: t, category: 'Makan & Minum', scope: 'bersama', walletName: 'Tunai', createdAt: now - 90000, updatedAt: now - 90000, syncedAt: null),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: -1, amount: 95000, description: 'Jajan makan siang', txDate: t, category: 'Makan & Minum', scope: 'bersama', walletName: 'E-Wallet', createdAt: now - 60000, updatedAt: now - 60000, syncedAt: null),
      TxItem(id: _uuid.v4(), deviceId: devId, person: 0, txType: -1, amount: 110000, description: 'Kopi sore & bensin', txDate: t, category: 'Makan & Minum', scope: 'bersama', walletName: 'Tunai', createdAt: now - 30000, updatedAt: now - 30000, syncedAt: null),
    ];
    for (final tx in demoRows) {
      await d.insert('transactions', tx.toMap());
    }
  }

  Future<FamilyProfile> getProfile() async {
    final d = await db;
    final rows = await d.query('family_profile', where: 'id = 1');
    return FamilyProfile.fromMap(rows.first);
  }

  Future<void> saveProfile(FamilyProfile profile) async {
    final d = await db;
    await d.update('family_profile', profile.toMap(), where: 'id = 1');
  }

  Future<List<WalletItem>> getWallets() async {
    final d = await db;
    final rows = await d.query('wallets', where: 'deleted_at IS NULL');
    return rows.map(WalletItem.fromMap).toList();
  }

  Future<void> addWallet(String name) async {
    final d = await db;
    await d.insert(
      'wallets',
      WalletItem(
              id: _uuid.v4(),
              name: name,
              updatedAt: DateTime.now().millisecondsSinceEpoch)
          .toMap(),
    );
  }

  Future<List<GoalItem>> getGoals() async {
    final d = await db;
    final rows = await d.query('goals', where: 'deleted_at IS NULL');
    return rows.map(GoalItem.fromMap).toList();
  }

  Future<void> upsertGoal(GoalItem g) async {
    final d = await db;
    await d.insert('goals', g.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeleteGoal(String id) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await d.update('goals', {'deleted_at': now, 'updated_at': now},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<List<AgreementItem>> getAgreements() async {
    final d = await db;
    final rows = await d.query('agreements',
        where: 'deleted_at IS NULL', orderBy: 'updated_at DESC');
    return rows.map(AgreementItem.fromMap).toList();
  }

  Future<void> upsertAgreement(AgreementItem a) async {
    final d = await db;
    await d.insert('agreements', a.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeleteAgreement(String id) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await d.update('agreements', {'deleted_at': now, 'updated_at': now},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<List<RecurringRule>> getRecurring() async {
    final d = await db;
    final rows = await d.query('recurring_rules',
        where: 'deleted_at IS NULL', orderBy: 'day_of_month ASC');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<void> upsertRecurring(RecurringRule r) async {
    final d = await db;
    await d.insert('recurring_rules', r.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeleteRecurring(String id) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await d.update('recurring_rules', {'deleted_at': now, 'updated_at': now},
        where: 'id = ?', whereArgs: [id]);
  }

  Future<List<TxItem>> getTransactions({bool includeDeleted = false}) async {
    final d = await db;
    final rows = await d.query(
      'transactions',
      where: includeDeleted ? null : 'deleted_at IS NULL',
      orderBy: 'tx_date ASC, created_at ASC',
    );
    return rows.map(TxItem.fromMap).toList();
  }

  Future<void> upsertTransaction(TxItem tx) async {
    final d = await db;
    await d.insert('transactions', tx.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeleteTransaction(String id) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await d.update(
      'transactions',
      {'deleted_at': now, 'updated_at': now, 'synced_at': null},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> markAllSynced() async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final count = await d.update(
      'transactions',
      {'synced_at': now},
      where: 'synced_at IS NULL',
    );
    await d.update('family_profile', {'last_sync_at': now}, where: 'id = 1');
    return count;
  }

  Future<List<ChatNote>> getChatNotes() async {
    final d = await db;
    final rows = await d.query('chat_notes', orderBy: 'created_at ASC');
    return rows.map(ChatNote.fromMap).toList();
  }

  Future<void> addChatNote(ChatNote note) async {
    final d = await db;
    await d.insert('chat_notes', note.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearChatNotes() async {
    final d = await db;
    await d.delete('chat_notes');
  }

  Future<void> clearTransactions() async {
    final d = await db;
    await d.delete('transactions');
    await d.delete('chat_notes');
  }

  Future<void> resetDemo() async {
    final d = await db;
    for (final tbl in [
      'family_profile',
      'wallets',
      'goals',
      'agreements',
      'recurring_rules',
      'transactions',
      'chat_notes',
    ]) {
      await d.delete(tbl);
    }
    await _seedDemo(d);
  }

  /// Export full snapshot / delta payload as JSON string
  Future<String> exportSnapshotJson({bool deltaOnly = false}) async {
    final d = await db;
    final prof = await getProfile();
    final txs = deltaOnly
        ? (await d.query('transactions', where: 'synced_at IS NULL'))
            .map(TxItem.fromMap)
            .toList()
        : await getTransactions(includeDeleted: true);
    final wallets = (await d.query('wallets')).map(WalletItem.fromMap).toList();
    final goals = (await d.query('goals')).map(GoalItem.fromMap).toList();
    final agrees =
        (await d.query('agreements')).map(AgreementItem.fromMap).toList();
    final recs = (await d.query('recurring_rules'))
        .map(RecurringRule.fromMap)
        .toList();

    return jsonEncode({
      'app': 'GoRich-Flutter',
      'version': 1,
      'roomId': prof.roomId,
      'deviceId': prof.deviceId,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'profile': {
        'name0': prof.name0,
        'name1': prof.name1,
        'payday': prof.payday,
        'budget': prof.budget,
        'budgetScope': prof.budgetScope,
      },
      'wallets': wallets.map((e) => e.toMap()).toList(),
      'goals': goals.map((e) => e.toMap()).toList(),
      'agreements': agrees.map((e) => e.toMap()).toList(),
      'recurring': recs.map((e) => e.toMap()).toList(),
      'transactions': txs.map((e) => e.toMap()).toList(),
    });
  }

  /// Deterministic LWW merge of incoming delta/snapshot JSON
  Future<int> mergeIncomingJson(String rawJson) async {
    final d = await db;
    final data = jsonDecode(rawJson) as Map<String, dynamic>;
    final now = DateTime.now().millisecondsSinceEpoch;
    var merged = 0;

    Future<void> mergeTable(String table, List<dynamic>? list,
        {bool isTx = false}) async {
      if (list == null) return;
      for (final raw in list) {
        final incoming = Map<String, Object?>.from(raw as Map);
        final id = incoming['id'] as String?;
        if (id == null) continue;
        final existing =
            await d.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
        final incUpd = (incoming['updated_at'] as int?) ?? 0;
        if (existing.isEmpty) {
          if (isTx) incoming['synced_at'] = now;
          await d.insert(table, incoming,
              conflictAlgorithm: ConflictAlgorithm.replace);
          merged++;
        } else {
          final curUpd = (existing.first['updated_at'] as int?) ?? 0;
          if (incUpd > curUpd) {
            if (isTx) incoming['synced_at'] = now;
            await d.update(table, incoming, where: 'id = ?', whereArgs: [id]);
            merged++;
          }
        }
      }
    }

    await mergeTable('wallets', data['wallets'] as List<dynamic>?);
    await mergeTable('goals', data['goals'] as List<dynamic>?);
    await mergeTable('agreements', data['agreements'] as List<dynamic>?);
    await mergeTable('recurring_rules', data['recurring'] as List<dynamic>?);
    await mergeTable('transactions', data['transactions'] as List<dynamic>?,
        isTx: true);

    await markAllSynced();
    return merged;
  }
}
