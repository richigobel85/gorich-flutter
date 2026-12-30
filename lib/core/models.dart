class FamilyProfile {
  final String roomId;
  final String roomPin;
  final String deviceId;
  final int role; // 0 = Ayah, 1 = Ibu
  final String name0;
  final String name1;
  final int payday0; // Tgl gajian Ayah
  final int payday1; // Tgl gajian Ibu
  final int salary0; // Nominal gaji Ayah
  final int salary1; // Nominal gaji Ibu
  final bool darkMode;
  final bool autoSync;
  final int lastSyncAt;
  final int updatedAt;

  const FamilyProfile({
    required this.roomId,
    required this.roomPin,
    required this.deviceId,
    required this.role,
    required this.name0,
    required this.name1,
    required this.payday0,
    required this.payday1,
    required this.salary0,
    required this.salary1,
    required this.darkMode,
    required this.autoSync,
    required this.lastSyncAt,
    required this.updatedAt,
  });

  String nameOf(int p) => p == 1 ? name1 : name0;
  int get totalSalary => salary0 + salary1;

  /// Kunci sinkronisasi deterministik: identik di 2 HP selama Kode Ruang & PIN sama.
  String get syncSecret => '${roomId.trim().toUpperCase()}:${roomPin.trim()}';

  /// Kode gabung 1 baris yang mudah dibagikan ke WA (contoh: GR-482910-4829)
  String get joinCode => '${roomId.trim().toUpperCase()}-${roomPin.trim()}';

  FamilyProfile copyWith({
    String? roomId,
    String? roomPin,
    String? deviceId,
    int? role,
    String? name0,
    String? name1,
    int? payday0,
    int? payday1,
    int? salary0,
    int? salary1,
    bool? darkMode,
    bool? autoSync,
    int? lastSyncAt,
    int? updatedAt,
  }) =>
      FamilyProfile(
        roomId: roomId ?? this.roomId,
        roomPin: roomPin ?? this.roomPin,
        deviceId: deviceId ?? this.deviceId,
        role: role ?? this.role,
        name0: name0 ?? this.name0,
        name1: name1 ?? this.name1,
        payday0: payday0 ?? this.payday0,
        payday1: payday1 ?? this.payday1,
        salary0: salary0 ?? this.salary0,
        salary1: salary1 ?? this.salary1,
        darkMode: darkMode ?? this.darkMode,
        autoSync: autoSync ?? this.autoSync,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, Object?> toMap() => {
        'id': 1,
        'room_id': roomId,
        'room_key': syncSecret,
        'room_pin': roomPin,
        'device_id': deviceId,
        'role': role,
        'name_0': name0,
        'name_1': name1,
        'payday': payday0,
        'payday_1': payday1,
        'salary_0': salary0,
        'salary_1': salary1,
        'budget': totalSalary,
        'budget_scope': 'all',
        'dark_mode': darkMode ? 1 : 0,
        'auto_sync': autoSync ? 1 : 0,
        'last_sync_at': lastSyncAt,
        'updated_at': updatedAt,
      };

  static FamilyProfile fromMap(Map<String, Object?> m) => FamilyProfile(
        roomId: (m['room_id'] as String?) ?? 'GR-100001',
        roomPin: (m['room_pin'] as String?) ?? '1234',
        deviceId: (m['device_id'] as String?) ?? 'dev1',
        role: (m['role'] as int?) ?? 0,
        name0: (m['name_0'] as String?) ?? 'Ayah',
        name1: (m['name_1'] as String?) ?? 'Ibu',
        payday0: (m['payday'] as int?) ?? 25,
        payday1: (m['payday_1'] as int?) ?? 25,
        salary0: (m['salary_0'] as int?) ?? 6500000,
        salary1: (m['salary_1'] as int?) ?? 5500000,
        darkMode: ((m['dark_mode'] as int?) ?? 0) == 1,
        autoSync: ((m['auto_sync'] as int?) ?? 0) == 1,
        lastSyncAt: (m['last_sync_at'] as int?) ?? 0,
        updatedAt: (m['updated_at'] as int?) ?? 0,
      );
}

class GoalItem {
  final String id;
  final String title;
  final int targetAmount;
  final String? deadlineYm;
  final int updatedAt;
  final int? deletedAt;

  const GoalItem({
    required this.id,
    required this.title,
    required this.targetAmount,
    this.deadlineYm,
    required this.updatedAt,
    this.deletedAt,
  });

  GoalItem copyWith({
    String? title,
    int? targetAmount,
    String? deadlineYm,
    int? updatedAt,
    int? deletedAt,
  }) =>
      GoalItem(
        id: id,
        title: title ?? this.title,
        targetAmount: targetAmount ?? this.targetAmount,
        deadlineYm: deadlineYm ?? this.deadlineYm,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'target_amount': targetAmount,
        'deadline_ym': deadlineYm,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  static GoalItem fromMap(Map<String, Object?> m) => GoalItem(
        id: m['id'] as String,
        title: m['title'] as String,
        targetAmount: (m['target_amount'] as int?) ?? 0,
        deadlineYm: m['deadline_ym'] as String?,
        updatedAt: (m['updated_at'] as int?) ?? 0,
        deletedAt: m['deleted_at'] as int?,
      );
}

class FixedExpenseRule {
  final String id;
  final int person;
  final int amount;
  final String description;
  final String category;
  final String scope;
  final int dayOfMonth;
  final int updatedAt;
  final int? deletedAt;

  const FixedExpenseRule({
    required this.id,
    required this.person,
    required this.amount,
    required this.description,
    required this.category,
    required this.scope,
    required this.dayOfMonth,
    required this.updatedAt,
    this.deletedAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'person': person,
        'tx_type': -1,
        'amount': amount,
        'description': description,
        'category': category,
        'scope': scope,
        'wallet_name': 'Kas',
        'day_of_month': dayOfMonth,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  static FixedExpenseRule fromMap(Map<String, Object?> m) => FixedExpenseRule(
        id: m['id'] as String,
        person: (m['person'] as int?) ?? 0,
        amount: (m['amount'] as int?) ?? 0,
        description: (m['description'] as String?) ?? '',
        category: (m['category'] as String?) ?? 'Tagihan',
        scope: (m['scope'] as String?) ?? 'bersama',
        dayOfMonth: (m['day_of_month'] as int?) ?? 1,
        updatedAt: (m['updated_at'] as int?) ?? 0,
        deletedAt: m['deleted_at'] as int?,
      );
}

class TxItem {
  final String id;
  final String deviceId;
  final int person; // 0 = Ayah, 1 = Ibu
  final int txType; // -1 Keluar, 1 Masuk, 0 Transfer, 2 Tabungan, 3 Tarik
  final int amount;
  final String description;
  final String txDate; // YYYY-MM-DD
  final String category;
  final String scope; // 'bersama' | 'pribadi'
  final String? goalId;
  final String? recId;
  final int createdAt;
  final int updatedAt;
  final int? deletedAt;
  final int? syncedAt;

  const TxItem({
    required this.id,
    required this.deviceId,
    required this.person,
    required this.txType,
    required this.amount,
    required this.description,
    required this.txDate,
    required this.category,
    required this.scope,
    this.goalId,
    this.recId,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncedAt,
  });

  bool get isUnsynced => syncedAt == null && deletedAt == null;

  TxItem copyWith({
    int? person,
    int? txType,
    int? amount,
    String? description,
    String? txDate,
    String? category,
    String? scope,
    String? goalId,
    int? updatedAt,
    int? deletedAt,
    int? syncedAt,
    bool clearSynced = false,
  }) =>
      TxItem(
        id: id,
        deviceId: deviceId,
        person: person ?? this.person,
        txType: txType ?? this.txType,
        amount: amount ?? this.amount,
        description: description ?? this.description,
        txDate: txDate ?? this.txDate,
        category: category ?? this.category,
        scope: scope ?? this.scope,
        goalId: goalId ?? this.goalId,
        recId: recId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: deletedAt ?? this.deletedAt,
        syncedAt: clearSynced ? null : (syncedAt ?? this.syncedAt),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'device_id': deviceId,
        'person': person,
        'tx_type': txType,
        'amount': amount,
        'description': description,
        'tx_date': txDate,
        'category': category,
        'scope': scope,
        'wallet_name': 'Kas',
        'goal_id': goalId,
        'rec_id': recId,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'synced_at': syncedAt,
      };

  static TxItem fromMap(Map<String, Object?> m) => TxItem(
        id: m['id'] as String,
        deviceId: (m['device_id'] as String?) ?? 'local',
        person: (m['person'] as int?) ?? 0,
        txType: (m['tx_type'] as int?) ?? -1,
        amount: (m['amount'] as int?) ?? 0,
        description: (m['description'] as String?) ?? '',
        txDate: (m['tx_date'] as String?) ?? '',
        category: (m['category'] as String?) ?? 'Lainnya',
        scope: (m['scope'] as String?) ?? 'bersama',
        goalId: m['goal_id'] as String?,
        recId: m['rec_id'] as String?,
        createdAt: (m['created_at'] as int?) ?? 0,
        updatedAt: (m['updated_at'] as int?) ?? 0,
        deletedAt: m['deleted_at'] as int?,
        syncedAt: m['synced_at'] as int?,
      );
}

class ChatNote {
  final String id;
  final int person;
  final String question;
  final String answer;
  final bool isSimulation;
  final String txDate;
  final int createdAt;

  const ChatNote({
    required this.id,
    required this.person,
    required this.question,
    required this.answer,
    required this.isSimulation,
    required this.txDate,
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'person': person,
        'question': question,
        'answer': answer,
        'is_simulation': isSimulation ? 1 : 0,
        'tx_date': txDate,
        'created_at': createdAt,
      };

  static ChatNote fromMap(Map<String, Object?> m) => ChatNote(
        id: m['id'] as String,
        person: (m['person'] as int?) ?? 0,
        question: (m['question'] as String?) ?? '',
        answer: (m['answer'] as String?) ?? '',
        isSimulation: ((m['is_simulation'] as int?) ?? 0) == 1,
        txDate: (m['tx_date'] as String?) ?? '',
        createdAt: (m['created_at'] as int?) ?? 0,
      );
}

const kExpCategories = [
  'Makan & Minum',
  'Belanja',
  'Transport',
  'Tagihan',
  'Kesehatan',
  'Hiburan',
  'Lainnya',
];

const kIncCategories = [
  'Gaji',
  'Bonus',
  'Usaha/Freelance',
  'Lainnya',
];

String typeLabel(int t) => switch (t) {
      0 => 'Transfer',
      1 => 'Pemasukan',
      2 => 'Tabungan',
      3 => 'Tarik Tabungan',
      _ => 'Pengeluaran',
    };

String typePrefix(int t) => switch (t) {
      -1 => '-',
      1 => '+',
      0 => '⇄ ',
      2 => '→ ',
      3 => '← ',
      _ => '',
    };
