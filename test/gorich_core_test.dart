import 'package:flutter_test/flutter_test.dart';
import 'package:gorich_app/core/analytics/finance_engine.dart';
import 'package:gorich_app/core/crypto/vault_crypto.dart';
import 'package:gorich_app/core/formatters.dart';
import 'package:gorich_app/core/models.dart';
import 'package:gorich_app/core/nlp/chat_parser.dart';

void main() {
  final wallets = ['Tunai', 'Bank', 'E-Wallet'];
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
      final p1 = ChatParser.parse('Kopi 2 gelas 45rb',
          wallets: wallets, goals: goals)!;
      expect(p1.amount, 45000);
      expect(p1.txType, -1);
      expect(p1.category, 'Makan & Minum');
      expect(p1.description, 'Kopi 2 gelas');

      final p2 = ChatParser.parse('1.5jt gaji', wallets: wallets, goals: goals)!;
      expect(p2.amount, 1500000);
      expect(p2.txType, 1);
      expect(p2.category, 'Gaji');

      final p3 = ChatParser.parse('Tiket masuk 50rb',
          wallets: wallets, goals: goals)!;
      expect(p3.txType, -1);
      expect(p3.category, 'Hiburan');

      final p4 = ChatParser.parse('Kirim paket JNE 25rb',
          wallets: wallets, goals: goals)!;
      expect(p4.txType, -1);

      final p5 = ChatParser.parse('Tarik tabungan 100rb',
          wallets: wallets, goals: goals)!;
      expect(p5.txType, 3);
      expect(p5.amount, 100000);

      final p6 = ChatParser.parse('Nabung liburan 250rb',
          wallets: wallets, goals: goals)!;
      expect(p6.txType, 2);
      expect(p6.goalId, 'g1');

      expect(ChatParser.parse('beli 2 gelas', wallets: wallets, goals: goals),
          isNull);
    });
  });

  group('FinanceEngine', () {
    final profile = FamilyProfile(
      roomId: 'GR-TEST',
      roomKey: 'test-key',
      deviceId: 'dev1',
      role: 0,
      name0: 'Ayah',
      name1: 'Ibu',
      payday: 25,
      budget: 5000000,
      budgetScope: 'all',
      darkMode: false,
      autoSync: false,
      lastSyncAt: 0,
      updatedAt: 0,
    );

    final t = todayIso();
    final rows = [
      TxItem(id: '1', deviceId: 'dev1', person: 0, txType: 1, amount: 6000000, description: 'Gaji Ayah', txDate: t, category: 'Gaji', scope: 'bersama', walletName: 'Bank', createdAt: 1, updatedAt: 1),
      TxItem(id: '2', deviceId: 'dev1', person: 1, txType: 1, amount: 4000000, description: 'Gaji Ibu', txDate: t, category: 'Gaji', scope: 'bersama', walletName: 'E-Wallet', createdAt: 2, updatedAt: 2),
      TxItem(id: '3', deviceId: 'dev1', person: 0, txType: -1, amount: 1000000, description: 'Belanja', txDate: t, category: 'Belanja', scope: 'bersama', walletName: 'E-Wallet', createdAt: 3, updatedAt: 3),
      TxItem(id: '4', deviceId: 'dev1', person: 0, txType: 2, amount: 2000000, description: 'Nabung', txDate: t, category: 'Tabungan', scope: 'bersama', walletName: 'Bank', goalId: 'g1', createdAt: 4, updatedAt: 4),
      TxItem(id: '5', deviceId: 'dev1', person: 1, txType: 3, amount: 500000, description: 'Tarik', txDate: t, category: 'Tabungan', scope: 'bersama', walletName: 'Bank', goalId: 'g1', createdAt: 5, updatedAt: 5),
    ];

    test('maintains wallet and asset accounting invariants', () {
      final tot = FinanceEngine.computeTotals(rows, wallets: wallets, goals: goals);
      final wSum = tot.walletBal.values.fold<int>(0, (a, b) => a + b);
      expect(wSum, tot.sum);
      expect(tot.saved, 1500000);
      expect(tot.totalAsset, tot.sum + tot.saved);
      expect(tot.goalSaved['g1'], 1500000);
    });

    test('simulates decision and generates family meeting report', () {
      final sim = FinanceEngine.simulateDecision(
        input: 'Kalau beli AC 3jt aman?',
        profile: profile,
        rows: rows,
        recurring: const [],
        wallets: wallets,
        goals: goals,
      );
      expect(sim, isNotNull);
      expect(sim, contains('Simulasi pengeluaran Rp3.000.000'));

      final rep = FinanceEngine.buildFamilyMeeting(
        weekly: false,
        rows: rows,
        recurring: const [],
        wallets: wallets,
        goals: goals,
      );
      expect(rep.current.inc, 10000000);
      expect(rep.current.spent, 1000000);
      expect(rep.savePct, closeTo(15.0, 0.01));
    });
  });

  group('VaultCrypto', () {
    test('AES-256-GCM encrypts and decrypts cleanly', () async {
      const secret = '{"app":"GoRich","amount":123456}';
      final enc = await VaultCrypto.encryptWithPassword(secret, 'pin1234');
      final dec = await VaultCrypto.decryptWithPassword(enc, 'pin1234');
      expect(dec, secret);
    });
  });
}
