import 'dart:convert';
import 'dart:math';
import 'package:path/path.dart' as p;
import 'dart:io';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../formatters.dart';
import '../models.dart';

class AppDb {
  static const _uuid = Uuid();
  static Future<bool> secureDatabaseExists() async =>
      databaseExists(p.join(await getDatabasesPath(), 'gorich_secure.db'));

  AppDb(this._password);
  final String _password;
  Database? _db;
  static const tables = [
    'family_profile',
    'goals',
    'recurring_rules',
    'transactions',
    'chat_notes'
  ];

  Future<void> _migrate(String source, String target) async {
    final temp = '$target.pending';
    await deleteDatabase(temp);
    final old = await openDatabase(source, readOnly: true);
    try {
      final version = await old.getVersion();
      if (version < 1 || version > 3) throw StateError('Unknown schema');
      final copy = await openDatabase(temp, password: _password, version: 3,
          onCreate: (out, _) async {
        await _createSchema(out);
        for (final table in tables) {
          final rows = await old.query(table);
          for (final row in rows) {
            if (version < 2 &&
                table == 'recurring_rules' &&
                row['tx_type'] == 1) {
              continue;
            }
            final values = Map<String, Object?>.from(row);
            if (table == 'family_profile') {
              values.putIfAbsent('room_pin', () => '1234');
              values.putIfAbsent('payday_1', () => 25);
              values.putIfAbsent('salary_0', () => 6500000);
              values.putIfAbsent('salary_1', () => 5500000);
            }
            await out.insert(table, values);
          }
        }
      });
      await copy.close();
      final check =
          await openDatabase(temp, password: _password, readOnly: true);
      try {
        if ((await check.rawQuery('PRAGMA integrity_check'))
                    .single
                    .values
                    .first !=
                'ok' ||
            (await check.query('family_profile', where: 'id=1')).length != 1) {
          throw StateError('Migration verification failed');
        }
        for (final table in tables) {
          final filter = version < 2 && table == 'recurring_rules'
              ? ' WHERE tx_type != 1'
              : '';
          final count =
              (await old.rawQuery('SELECT COUNT(*) FROM $table$filter'))
                  .single
                  .values
                  .first;
          if (count !=
              (await check.rawQuery('SELECT COUNT(*) FROM $table'))
                  .single
                  .values
                  .first) {
            throw StateError('Incomplete copy');
          }
        }
      } finally {
        await check.close();
      }
    } finally {
      await old.close();
    }
    await File(temp).rename(target);
  }

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final legacy = p.join(dir, 'gorich_v1.db');
    final dbPath = p.join(dir, 'gorich_secure.db');
    final migrating =
        await databaseExists(legacy) && !await databaseExists(dbPath);
    if (migrating) {
      await _migrate(legacy, dbPath);
    }
    _db = await openDatabase(
      dbPath,
      password: _password,
      version: 3,
      onCreate: (database, version) async {
        await _createSchema(database);
        await _seedDemo(database);
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await database.execute(
              'ALTER TABLE family_profile ADD COLUMN payday_1 INTEGER NOT NULL DEFAULT 25');
          await database.execute(
              'ALTER TABLE family_profile ADD COLUMN salary_0 INTEGER NOT NULL DEFAULT 6500000');
          await database.execute(
              'ALTER TABLE family_profile ADD COLUMN salary_1 INTEGER NOT NULL DEFAULT 5500000');
          await database.delete('recurring_rules', where: 'tx_type = 1');
        }
        if (oldVersion < 3) {
          await database.execute(
              "ALTER TABLE family_profile ADD COLUMN room_pin TEXT NOT NULL DEFAULT '1234'");
        }
      },
    );
    if (migrating) {
      await _db!.query('family_profile', limit: 1);
      await deleteDatabase(legacy);
    }
    return _db!;
  }

  /// Compact fingerprint of all synced tables (does NOT change on markAllSynced).
  Future<String> computeDataRev() async {
    final d = await db;
    final txRes = await d.rawQuery(
        'SELECT COALESCE(MAX(updated_at),0) AS m, COUNT(*) AS c FROM transactions');
    final gRes = await d.rawQuery(
        'SELECT COALESCE(MAX(updated_at),0) AS m, COUNT(*) AS c FROM goals');
    final rRes = await d.rawQuery(
        'SELECT COALESCE(MAX(updated_at),0) AS m, COUNT(*) AS c FROM recurring_rules');
    final pRes = await d.rawQuery(
        'SELECT COALESCE(updated_at,0) AS m FROM family_profile WHERE id = 1');
    return '${txRes.first['m']}:${txRes.first['c']}|${gRes.first['m']}:${gRes.first['c']}|${rRes.first['m']}:${rRes.first['c']}|${pRes.first['m']}';
  }

  Future<void> _createSchema(Database d) async {
    await d.execute('''
      CREATE TABLE family_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        room_id TEXT NOT NULL,
        room_key TEXT NOT NULL,
        room_pin TEXT NOT NULL DEFAULT '1234',
        device_id TEXT NOT NULL,
        role INTEGER NOT NULL DEFAULT 0,
        name_0 TEXT NOT NULL DEFAULT 'Ayah',
        name_1 TEXT NOT NULL DEFAULT 'Ibu',
        payday INTEGER NOT NULL DEFAULT 25,
        payday_1 INTEGER NOT NULL DEFAULT 25,
        salary_0 INTEGER NOT NULL DEFAULT 6500000,
        salary_1 INTEGER NOT NULL DEFAULT 5500000,
        budget INTEGER NOT NULL DEFAULT 12000000,
        budget_scope TEXT NOT NULL DEFAULT 'all',
        dark_mode INTEGER NOT NULL DEFAULT 0,
        auto_sync INTEGER NOT NULL DEFAULT 0,
        last_sync_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL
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
      CREATE TABLE recurring_rules (
        id TEXT PRIMARY KEY,
        person INTEGER NOT NULL,
        tx_type INTEGER NOT NULL,
        amount INTEGER NOT NULL,
        description TEXT NOT NULL,
        category TEXT NOT NULL,
        scope TEXT NOT NULL DEFAULT 'bersama',
        wallet_name TEXT NOT NULL DEFAULT 'Kas',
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
        wallet_name TEXT NOT NULL DEFAULT 'Kas',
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
    final rng = Random.secure();
    final roomId = 'GR-${(100000 + rng.nextInt(900000))}';
    final roomPin = List.generate(32, (_) => rng.nextInt(16).toRadixString(16))
        .join()
        .toUpperCase();

    await d.insert(
      'family_profile',
      FamilyProfile(
        roomId: roomId,
        roomPin: roomPin,
        deviceId: devId,
        role: 0,
        name0: 'Ayah',
        name1: 'Ibu',
        payday0: 25,
        payday1: 28,
        salary0: 6500000,
        salary1: 5500000,
        darkMode: false,
        autoSync: false,
        lastSyncAt: lastSync,
        updatedAt: now,
      ).toMap(),
    );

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

    // Pengeluaran tetap
    final fixed = [
      FixedExpenseRule(
        id: 'fix1',
        person: 1,
        amount: 650000,
        description: 'Listrik & internet rumah',
        category: 'Tagihan',
        scope: 'bersama',
        dayOfMonth: 5,
        updatedAt: now,
      ),
      FixedExpenseRule(
        id: 'fix2',
        person: 0,
        amount: 1200000,
        description: 'Cicilan rumah / kos',
        category: 'Tagihan',
        scope: 'bersama',
        dayOfMonth: 10,
        updatedAt: now,
      ),
    ];
    for (final r in fixed) {
      await d.insert('recurring_rules', r.toMap());
    }

    final t = todayIso();
    final y = shiftDateIso(-1);
    final d2 = shiftDateIso(-2);
    final d3 = shiftDateIso(-4);
    final prevYm = stepMonthYm(t.substring(0, 7), -1);

    final demoRows = <TxItem>[
      // Bulan lalu
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: 1,
          amount: 6500000,
          description: 'Gaji bulan lalu',
          txDate: '$prevYm-05',
          category: 'Gaji',
          scope: 'bersama',
          createdAt: lastSync - 900000,
          updatedAt: lastSync - 900000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 1,
          txType: 1,
          amount: 5500000,
          description: 'Gaji bulan lalu',
          txDate: '$prevYm-05',
          category: 'Gaji',
          scope: 'bersama',
          createdAt: lastSync - 890000,
          updatedAt: lastSync - 890000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: -1,
          amount: 1200000,
          description: 'Cicilan rumah / kos',
          txDate: '$prevYm-12',
          category: 'Tagihan',
          scope: 'bersama',
          createdAt: lastSync - 850000,
          updatedAt: lastSync - 850000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 1,
          txType: -1,
          amount: 650000,
          description: 'Listrik & internet',
          txDate: '$prevYm-12',
          category: 'Tagihan',
          scope: 'bersama',
          createdAt: lastSync - 840000,
          updatedAt: lastSync - 840000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 1,
          txType: -1,
          amount: 1400000,
          description: 'Belanja bulanan',
          txDate: '$prevYm-15',
          category: 'Belanja',
          scope: 'bersama',
          createdAt: lastSync - 830000,
          updatedAt: lastSync - 830000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: -1,
          amount: 450000,
          description: 'Makan & kopi bulan lalu',
          txDate: '$prevYm-20',
          category: 'Makan & Minum',
          scope: 'bersama',
          createdAt: lastSync - 820000,
          updatedAt: lastSync - 820000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: 2,
          amount: 1500000,
          description: 'Nabung dana darurat',
          txDate: '$prevYm-20',
          category: 'Tabungan',
          scope: 'bersama',
          goalId: g2,
          createdAt: lastSync - 810000,
          updatedAt: lastSync - 810000,
          syncedAt: lastSync),
      // Bulan ini
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: 1,
          amount: 6500000,
          description: 'Gaji bulanan Ayah',
          txDate: d3,
          category: 'Gaji',
          scope: 'bersama',
          createdAt: lastSync - 500000,
          updatedAt: lastSync - 500000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 1,
          txType: 1,
          amount: 5500000,
          description: 'Gaji bulanan Ibu',
          txDate: d3,
          category: 'Gaji',
          scope: 'bersama',
          createdAt: lastSync - 490000,
          updatedAt: lastSync - 490000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: -1,
          amount: 1200000,
          description: 'Cicilan rumah / kos',
          txDate: d2,
          category: 'Tagihan',
          scope: 'bersama',
          recId: 'fix2',
          createdAt: lastSync - 400000,
          updatedAt: lastSync - 400000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 1,
          txType: -1,
          amount: 1650000,
          description: 'Belanja bulanan & pasar',
          txDate: y,
          category: 'Belanja',
          scope: 'bersama',
          createdAt: lastSync - 300000,
          updatedAt: lastSync - 300000,
          syncedAt: lastSync),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: 2,
          amount: 2500000,
          description: 'Nabung liburan keluarga',
          txDate: y,
          category: 'Tabungan',
          scope: 'bersama',
          goalId: g1,
          createdAt: lastSync - 200000,
          updatedAt: lastSync - 200000,
          syncedAt: lastSync),
      // 3 transaksi lokal baru (belum disinkronkan = Rp325.000)
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: -1,
          amount: 120000,
          description: 'Kopi & sarapan pagi',
          txDate: t,
          category: 'Makan & Minum',
          scope: 'bersama',
          createdAt: now - 90000,
          updatedAt: now - 90000,
          syncedAt: null),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: -1,
          amount: 95000,
          description: 'Jajan makan siang',
          txDate: t,
          category: 'Makan & Minum',
          scope: 'bersama',
          createdAt: now - 60000,
          updatedAt: now - 60000,
          syncedAt: null),
      TxItem(
          id: _uuid.v4(),
          deviceId: devId,
          person: 0,
          txType: -1,
          amount: 110000,
          description: 'Kopi sore & bensin',
          txDate: t,
          category: 'Makan & Minum',
          scope: 'bersama',
          createdAt: now - 30000,
          updatedAt: now - 30000,
          syncedAt: null),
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

  Future<List<FixedExpenseRule>> getFixedExpenses() async {
    final d = await db;
    final rows = await d.query('recurring_rules',
        where: 'deleted_at IS NULL AND tx_type = -1',
        orderBy: 'day_of_month ASC');
    return rows.map(FixedExpenseRule.fromMap).toList();
  }

  Future<void> upsertFixedExpense(FixedExpenseRule r) async {
    final d = await db;
    await d.insert('recurring_rules', r.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> softDeleteFixedExpense(String id) async {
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
      'goals',
      'recurring_rules',
      'transactions',
      'chat_notes',
    ]) {
      await d.delete(tbl);
    }
    await _seedDemo(d);
  }

  Future<String> exportSnapshotJson({bool deltaOnly = false}) async {
    final d = await db;
    final prof = await getProfile();
    final txs = deltaOnly
        ? (await d.query('transactions', where: 'synced_at IS NULL'))
            .map(TxItem.fromMap)
            .toList()
        : await getTransactions(includeDeleted: true);
    final goals = (await d.query('goals')).map(GoalItem.fromMap).toList();
    final fixed = (await d.query('recurring_rules'))
        .map(FixedExpenseRule.fromMap)
        .toList();

    return jsonEncode({
      'app': 'GoRich-Flutter',
      'version': 3,
      'roomId': prof.roomId,
      'deviceId': prof.deviceId,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'profile': {
        'name0': prof.name0,
        'name1': prof.name1,
        'payday0': prof.payday0,
        'payday1': prof.payday1,
        'salary0': prof.salary0,
        'salary1': prof.salary1,
        'updatedAt': prof.updatedAt,
      },
      'goals': goals.map((e) => e.toMap()).toList(),
      'recurring': fixed.map((e) => e.toMap()).toList(),
      'transactions': txs.map((e) => e.toMap()).toList(),
    });
  }

  Future<void> joinPartnerRoom({
    required String roomId,
    required String roomPin,
    required int role,
    required bool clearLocalData,
  }) async {
    final d = await db;
    final cur = await getProfile();
    if (clearLocalData) {
      await d.delete('transactions');
      await d.delete('chat_notes');
      await d.delete('goals');
      await d.delete('recurring_rules');
    }
    final updated = cur.copyWith(
      roomId: roomId.trim().toUpperCase(),
      roomPin: roomPin.trim(),
      role: role,
      updatedAt: 0, // so partner's profile prefs win on first sync
    );
    await saveProfile(updated);
  }

  Future<int> mergeIncomingJson(String rawJson) async {
    final d = await db;
    final data = jsonDecode(rawJson) as Map<String, dynamic>;
    final now = DateTime.now().millisecondsSinceEpoch;
    var merged = 0;

    // Merge profile metadata if incoming is newer
    final incProf = data['profile'] as Map<String, dynamic>?;
    if (incProf != null) {
      final cur = await getProfile();
      final incUpd = (incProf['updatedAt'] as int?) ?? 0;
      if (incUpd > cur.updatedAt) {
        await saveProfile(cur.copyWith(
          name0: (incProf['name0'] as String?) ?? cur.name0,
          name1: (incProf['name1'] as String?) ?? cur.name1,
          payday0: (incProf['payday0'] as int?) ?? cur.payday0,
          payday1: (incProf['payday1'] as int?) ?? cur.payday1,
          salary0: (incProf['salary0'] as int?) ?? cur.salary0,
          salary1: (incProf['salary1'] as int?) ?? cur.salary1,
          updatedAt: incUpd,
        ));
      }
    }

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

    await mergeTable('goals', data['goals'] as List<dynamic>?);
    await mergeTable('recurring_rules', data['recurring'] as List<dynamic>?);
    await mergeTable('transactions', data['transactions'] as List<dynamic>?,
        isTx: true);

    await markAllSynced();
    return merged;
  }
}
