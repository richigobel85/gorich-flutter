import 'package:flutter_test/flutter_test.dart';
import 'package:gorich_app/core/analytics/finance_engine.dart';
import 'package:gorich_app/core/crypto/vault_crypto.dart';
import 'package:gorich_app/core/formatters.dart';
import 'package:gorich_app/core/models.dart';
import 'package:gorich_app/core/nlp/chat_parser.dart';

void main() {
  final goals = [
    const GoalItem(
        id: 'g1',
        title: 'Liburan keluarga',
        targetAmount: 10000000,
        updatedAt: 1),
    const GoalItem(
        id: 'g2', title: 'Dana darurat', targetAmount: 15000000, updatedAt: 1),
  ];

  group('ChatParser', () {
    test('parses Indonesian formats, quantities, and traps accurately', () {
      final p1 = ChatParser.parse('Kopi 2 gelas 45rb', goals: goals)!;
      expect(p1.amount, 45000);
      expect(p1.txType, -1);
      expect(p1.category, 'Makan & Minum');
      expect(p1.description, 'Kopi 2 gelas');

      final p2 = ChatParser.parse('1.5jt gaji', goals: goals)!;
      expect(p2.amount, 1500000);
      expect(p2.txType, 1);
      expect(p2.category, 'Gaji');

      final p3 = ChatParser.parse('Tiket masuk 50rb', goals: goals)!;
      expect(p3.txType, -1);
      expect(p3.category, 'Hiburan');

      final p4 = ChatParser.parse('Kirim paket JNE 25rb', goals: goals)!;
      expect(p4.txType, -1);

      final p5 = ChatParser.parse('Tarik tabungan 100rb', goals: goals)!;
      expect(p5.txType, 3);
      expect(p5.amount, 100000);

      final p6 = ChatParser.parse('Nabung liburan 250rb', goals: goals)!;
      expect(p6.txType, 2);
      expect(p6.goalId, 'g1');

      expect(ChatParser.parse('beli 2 gelas', goals: goals), isNull);
    });
  });

  group('FinanceEngine', () {
    final profile = FamilyProfile(
      roomId: 'GR-482910',
      roomPin: '4829',
      deviceId: 'dev1',
      role: 0,
      name0: 'Ayah',
      name1: 'Ibu',
      payday0: 25,
      payday1: 28,
      salary0: 6500000,
      salary1: 5500000,
      darkMode: false,
      autoSync: false,
      lastSyncAt: 0,
      updatedAt: 0,
    );

    final t = todayIso();
    final rows = [
      TxItem(id: '1', deviceId: 'dev1', person: 0, txType: 1, amount: 6000000, description: 'Gaji Ayah', txDate: t, category: 'Gaji', scope: 'bersama', createdAt: 1, updatedAt: 1),
      TxItem(id: '2', deviceId: 'dev1', person: 1, txType: 1, amount: 4000000, description: 'Gaji Ibu', txDate: t, category: 'Gaji', scope: 'bersama', createdAt: 2, updatedAt: 2),
      TxItem(id: '3', deviceId: 'dev1', person: 0, txType: -1, amount: 1000000, description: 'Belanja', txDate: t, category: 'Belanja', scope: 'bersama', createdAt: 3, updatedAt: 3),
      TxItem(id: '4', deviceId: 'dev1', person: 0, txType: 2, amount: 2000000, description: 'Nabung', txDate: t, category: 'Tabungan', scope: 'bersama', goalId: 'g1', createdAt: 4, updatedAt: 4),
      TxItem(id: '5', deviceId: 'dev1', person: 1, txType: 3, amount: 500000, description: 'Tarik', txDate: t, category: 'Tabungan', scope: 'bersama', goalId: 'g1', createdAt: 5, updatedAt: 5),
    ];

    test('maintains accounting invariants & auto monthly budget from income', () {
      final tot = FinanceEngine.computeTotals(rows, goals: goals);
      expect(tot.saved, 1500000);
      expect(tot.totalAsset, tot.sum + tot.saved);
      expect(tot.goalSaved['g1'], 1500000);

      final autoBudget = FinanceEngine.autoMonthlyBudget(
        profile: profile,
        rows: rows,
        goals: goals,
      );
      expect(autoBudget, 10000000); // Total pemasukan tercatat bulan ini

      final fallbackBudget = FinanceEngine.autoMonthlyBudget(
        profile: profile,
        rows: const [],
        goals: goals,
      );
      expect(fallbackBudget, 12000000); // Fallback ke salary0 + salary1
    });

    test('simulates decision and generates family meeting report', () {
      final sim = FinanceEngine.simulateDecision(
        input: 'Kalau beli AC 3jt aman?',
        profile: profile,
        rows: rows,
        fixedExpenses: const [],
        goals: goals,
      );
      expect(sim, isNotNull);
      expect(sim, contains('Simulasi pengeluaran Rp3.000.000'));

      final rep = FinanceEngine.buildFamilyMeeting(
        weekly: false,
        profile: profile,
        rows: rows,
        fixedExpenses: const [],
        goals: goals,
      );
      expect(rep.current.inc, 10000000);
      expect(rep.current.spent, 1000000);
      expect(rep.savePct, closeTo(15.0, 0.01));
    });
  });

  group('VaultCrypto & 2-Phone Pairing', () {
    test('AES-256-GCM encrypts and decrypts cleanly across 2 paired phones',
        () async {
      final phoneA = FamilyProfile(
        roomId: 'GR-482910',
        roomPin: '4829',
        deviceId: 'devA',
        role: 0,
        name0: 'Ayah',
        name1: 'Ibu',
        payday0: 25,
        payday1: 28,
        salary0: 6500000,
        salary1: 5500000,
        darkMode: false,
        autoSync: false,
        lastSyncAt: 0,
        updatedAt: 0,
      );
      final phoneB = phoneA.copyWith(deviceId: 'devB', role: 1);
      expect(phoneA.joinCode, 'GR-482910-4829');
      expect(phoneA.syncSecret, phoneB.syncSecret);

      const secret = '{"app":"GoRich","amount":123456}';
      final enc =
          await VaultCrypto.encryptWithPassword(secret, phoneA.syncSecret);
      final dec =
          await VaultCrypto.decryptWithPassword(enc, phoneB.syncSecret);
      expect(dec, secret);
    });
  });
}
