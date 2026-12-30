import '../formatters.dart';
import '../models.dart';
import '../nlp/chat_parser.dart';

class FinanceTotals {
  final List<int> bal;
  final List<int> out;
  final int inc;
  final int saved;
  final int deposited;
  final int withdrawn;
  final int sum;
  final int spent;
  final int netCash;
  final int totalAsset;
  final Map<String, int> byCat;
  final Map<String, int> byCatCount;
  final int bersamaSpent;
  final int pribadiSpent;
  final Map<String, int> goalSaved;

  const FinanceTotals({
    required this.bal,
    required this.out,
    required this.inc,
    required this.saved,
    required this.deposited,
    required this.withdrawn,
    required this.sum,
    required this.spent,
    required this.netCash,
    required this.totalAsset,
    required this.byCat,
    required this.byCatCount,
    required this.bersamaSpent,
    required this.pribadiSpent,
    required this.goalSaved,
  });
}

class PaydayRunway {
  final int freeFunds;
  final int reservedBills;
  final int pendingBillsCount;
  final int days;
  final int nextPaydayDate;
  final String nextPaydayOwner;
  final int perDay;
  final int autoMonthlyBudget; // Otomatis dari total pemasukan
  final FinanceTotals all;

  const PaydayRunway({
    required this.freeFunds,
    required this.reservedBills,
    required this.pendingBillsCount,
    required this.days,
    required this.nextPaydayDate,
    required this.nextPaydayOwner,
    required this.perDay,
    required this.autoMonthlyBudget,
    required this.all,
  });
}

class FamilyMeetingReport {
  final String label;
  final FinanceTotals current;
  final double savePct;
  final List<String> goalSummaries;
  final String riseText;
  final String billText;
  final String savePotText;
  final String budgetText;

  const FamilyMeetingReport({
    required this.label,
    required this.current,
    required this.savePct,
    required this.goalSummaries,
    required this.riseText,
    required this.billText,
    required this.savePotText,
    required this.budgetText,
  });
}

class FinanceEngine {
  static FinanceTotals computeTotals(
    List<TxItem> rows, {
    required List<GoalItem> goals,
  }) {
    final bal = [0, 0];
    final out = [0, 0];
    var inc = 0, saved = 0, deposited = 0, withdrawn = 0;
    var bersama = 0, pribadi = 0;
    final byCat = <String, int>{};
    final byCatCount = <String, int>{};
    final goalSaved = {for (final g in goals) g.id: 0};
    final fallbackG = goals.isNotEmpty ? goals.first.id : null;

    for (final r in rows) {
      if (r.deletedAt != null) continue;
      switch (r.txType) {
        case 1:
          bal[r.person] += r.amount;
          inc += r.amount;
        case -1:
          bal[r.person] -= r.amount;
          out[r.person] += r.amount;
          byCat[r.category] = (byCat[r.category] ?? 0) + r.amount;
          byCatCount[r.category] = (byCatCount[r.category] ?? 0) + 1;
          if (r.scope == 'pribadi') {
            pribadi += r.amount;
          } else {
            bersama += r.amount;
          }
        case 0:
          bal[r.person] -= r.amount;
          bal[1 - r.person] += r.amount;
        case 2:
          bal[r.person] -= r.amount;
          saved += r.amount;
          deposited += r.amount;
          final gid = goalSaved.containsKey(r.goalId) ? r.goalId : fallbackG;
          if (gid != null) goalSaved[gid] = (goalSaved[gid] ?? 0) + r.amount;
        case 3:
          bal[r.person] += r.amount;
          saved -= r.amount;
          withdrawn += r.amount;
          final gid = goalSaved.containsKey(r.goalId) ? r.goalId : fallbackG;
          if (gid != null) goalSaved[gid] = (goalSaved[gid] ?? 0) - r.amount;
      }
    }

    final sum = bal[0] + bal[1];
    final spent = out[0] + out[1];
    final netCash = inc - spent - saved;
    return FinanceTotals(
      bal: bal,
      out: out,
      inc: inc,
      saved: saved,
      deposited: deposited,
      withdrawn: withdrawn,
      sum: sum,
      spent: spent,
      netCash: netCash,
      totalAsset: sum + saved,
      byCat: byCat,
      byCatCount: byCatCount,
      bersamaSpent: bersama,
      pribadiSpent: pribadi,
      goalSaved: goalSaved,
    );
  }

  static List<FixedExpenseRule> pendingFixedThisMonth(
    List<FixedExpenseRule> fixed,
    List<TxItem> rows,
  ) {
    final ym = todayIso().substring(0, 7);
    final activeRows =
        rows.where((r) => r.deletedAt == null && r.txDate.startsWith(ym)).toList();
    return fixed.where((rec) {
      if (rec.deletedAt != null) return false;
      return !activeRows.any((r) =>
          r.recId == rec.id ||
          (r.description.toLowerCase() == rec.description.toLowerCase() &&
              r.amount == rec.amount));
    }).toList();
  }

  static int autoMonthlyBudget({
    required FamilyProfile profile,
    required List<TxItem> rows,
    required List<GoalItem> goals,
  }) {
    final ym = todayIso().substring(0, 7);
    final mNow = computeTotals(
      rows.where((r) => r.txDate.startsWith(ym)).toList(),
      goals: goals,
    );
    return mNow.inc > 0 ? mNow.inc : profile.totalSalary;
  }

  static PaydayRunway computePaydayRunway({
    required FamilyProfile profile,
    required List<TxItem> rows,
    required List<FixedExpenseRule> fixedExpenses,
    required List<GoalItem> goals,
  }) {
    final all = computeTotals(rows, goals: goals);
    final pendingBills = pendingFixedThisMonth(fixedExpenses, rows);
    final reserved = pendingBills.fold<int>(0, (s, r) => s + r.amount);
    final free = all.sum - reserved;

    final d0 = daysUntilPayday(profile.payday0);
    final d1 = daysUntilPayday(profile.payday1);
    final days = d0 <= d1 ? d0 : d1;
    final nextDate = d0 <= d1 ? profile.payday0 : profile.payday1;
    final owner = d0 == d1
        ? '${profile.name0} & ${profile.name1}'
        : (d0 < d1 ? profile.name0 : profile.name1);
    final perDay = free <= 0 ? 0 : free ~/ days;
    final budget = autoMonthlyBudget(profile: profile, rows: rows, goals: goals);

    return PaydayRunway(
      freeFunds: free,
      reservedBills: reserved,
      pendingBillsCount: pendingBills.length,
      days: days,
      nextPaydayDate: nextDate,
      nextPaydayOwner: owner,
      perDay: perDay,
      autoMonthlyBudget: budget,
      all: all,
    );
  }

  static String? simulateDecision({
    required String input,
    required FamilyProfile profile,
    required List<TxItem> rows,
    required List<FixedExpenseRule> fixedExpenses,
    required List<GoalItem> goals,
  }) {
    final best = ChatParser.extractAmount(input);
    if (best == null) return null;
    final amt = best.value;
    final lower = input.toLowerCase();
    final isMonthly =
        RegExp(r'\b(cicil|cicilan|per\s*bulan|\/bln|tiap\s*bulan|bulanan|angsuran)\b')
            .hasMatch(lower);

    final runway = computePaydayRunway(
      profile: profile,
      rows: rows,
      fixedExpenses: fixedExpenses,
      goals: goals,
    );
    final ym = todayIso().substring(0, 7);
    final mt = computeTotals(
      rows.where((r) => r.txDate.startsWith(ym)).toList(),
      goals: goals,
    );
    final baseInc = mt.inc > 0 ? mt.inc : profile.totalSalary;

    if (isMonthly) {
      final monthlySurplus = baseInc - mt.spent;
      final afterSurplus = monthlySurplus - amt;
      final headroom = baseInc > 0
          ? (afterSurplus <= 0 ? 0.0 : (afterSurplus / baseInc) * 100.0)
          : 0.0;
      final status = headroom >= 20
          ? '✅ Relatif aman'
          : (afterSurplus >= 0
              ? '⚠️ Ketat, perlu atur ulang anggaran'
              : '🛑 Berisiko defisit bulanan');
      final saran = headroom >= 20
          ? 'Masih menjaga ruang tabungan ≥20% untuk Goals bersama.'
          : 'Pertimbangkan memangkas pos non-esensial atau menunda hingga target darurat aman.';
      return 'Simulasi komitmen ${rp(amt)}/bulan:\n'
          '• Status: $status\n'
          '• Sisa arus kas bulan ini (sebelum tabungan): ${rp(monthlySurplus)} → menjadi ${rp(afterSurplus)}/bulan.\n'
          '• Ruang tabungan tersisa sekitar ${headroom.toStringAsFixed(1).replaceAll('.', ',')}% dari pemasukan.\n'
          '• Saran: $saran';
    }

    final afterFree = runway.freeFunds - amt;
    final afterPerDay = afterFree <= 0 ? 0 : afterFree ~/ runway.days;
    final budget = runway.autoMonthlyBudget;
    final budgetAfter = mt.spent + amt;
    final overBudget = budget > 0 && budgetAfter > budget;
    final status = afterFree < 0
        ? '🛑 Tidak disarankan saat ini (dana sampai gajian jadi minus)'
        : (overBudget || afterPerDay < 75000)
            ? '⚠️ Bisa dilakukan, tetapi menekan anggaran harian'
            : '✅ Aman dilakukan bulan ini';

    final lines = <String>[
      'Simulasi pengeluaran ${rp(amt)}:',
      '• Status: $status',
      '• Dana bebas sampai gajian (${runway.days} hari): ${rp(runway.freeFunds)} → ${rp(afterFree)}',
      '• Aman belanja/hari: ${rp(runway.perDay)} → ${rp(afterPerDay)}/hari',
    ];
    if (budget > 0) {
      final pct = ((budgetAfter / budget) * 100).round();
      lines.add(
          '• Dampak terhadap pemasukan bulan ini: ${rp(budgetAfter)} / ${rp(budget)} ($pct%)');
    }
    if (afterFree < 0) {
      final monthlyCap = mt.netCash > 250000 ? mt.netCash : 500000;
      final monthsWait = (amt / monthlyCap).ceil().clamp(1, 120);
      lines.add(
          '• Saran: Sisihkan bertahap ±$monthsWait bulan ke tab Goals agar kas harian tetap tenang.');
    }
    return lines.join('\n');
  }

  static String answerQuery({
    required String input,
    required FamilyProfile profile,
    required List<TxItem> rows,
    required List<FixedExpenseRule> fixedExpenses,
    required List<GoalItem> goals,
    required int pendingSyncCount,
  }) {
    final lower = input.toLowerCase();
    final runway = computePaydayRunway(
      profile: profile,
      rows: rows,
      fixedExpenses: fixedExpenses,
      goals: goals,
    );
    final all = runway.all;
    final ym = todayIso().substring(0, 7);
    final isToday = lower.contains('hari ini');
    final isYest = lower.contains('kemarin');
    final isMonth = lower.contains('bulan ini');

    final periodRows = isToday
        ? rows.where((r) => r.txDate == todayIso()).toList()
        : isYest
            ? rows.where((r) => r.txDate == shiftDateIso(-1)).toList()
            : isMonth
                ? rows.where((r) => r.txDate.startsWith(ym)).toList()
                : rows;
    final periodLabel = isToday
        ? 'hari ini'
        : isYest
            ? 'kemarin'
            : isMonth
                ? 'bulan ini'
                : 'sejak awal';
    final pt = computeTotals(periodRows, goals: goals);

    if (RegExp(r'gajian|aman\s+belanja|harian').hasMatch(lower)) {
      return 'Menuju gajian terdekat ${runway.nextPaydayOwner} (${runway.days} hari lagi, tgl ${runway.nextPaydayDate}): dana bebas ${rp(runway.freeFunds)} (cadangan pengeluaran tetap ${rp(runway.reservedBills)}). Aman belanja sekitar ${rp(runway.perDay)}/hari.';
    }
    if (RegExp(r'budget|anggaran').hasMatch(lower)) {
      final budget = runway.autoMonthlyBudget;
      final mt = computeTotals(
        rows.where((r) => r.txDate.startsWith(ym)).toList(),
        goals: goals,
      );
      final sisa = budget - mt.spent;
      return 'Anggaran bulanan otomatis (total pemasukan): terpakai ${rp(mt.spent)} dari ${rp(budget)}. ${sisa >= 0 ? 'Sisa ${rp(sisa)}' : 'Melebihi ${rp(-sisa)}'}.';
    }
    if (lower.contains('saldo')) {
      final temp = pendingSyncCount > 0
          ? ' (sementara, $pendingSyncCount belum sinkron)'
          : '';
      return 'Saldo tersedia keluarga ${rp(all.sum)}$temp. Total tabungan Goals ${rp(all.saved)} · Total aset ${rp(all.totalAsset)}.';
    }
    if (RegExp(r'pemasukan|gaji|masuk|pendapatan').hasMatch(lower) &&
        RegExp(r'total|berapa|cek|lihat').hasMatch(lower)) {
      return 'Total pemasukan $periodLabel: ${rp(pt.inc)}.';
    }
    if (RegExp(r'tabung|target|goal|goals|nabung').hasMatch(lower) &&
        RegExp(r'total|berapa|cek|lihat|progres|sisa').hasMatch(lower)) {
      final detail = goals
          .map((g) =>
              '${g.title}: ${rp(all.goalSaved[g.id] ?? 0)}/${rp(g.targetAmount)}')
          .join(' · ');
      return 'Total tabungan Goals ${rp(all.saved)} ($detail).';
    }
    if (RegExp(r'berapa|total|habis|pengeluaran|belanja').hasMatch(lower)) {
      final sortedCats = pt.byCat.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final top = sortedCats.isNotEmpty
          ? ' (kategori terbesar: ${sortedCats.first.key} ${rp(sortedCats.first.value)})'
          : '';
      return 'Pengeluaran $periodLabel: ${rp(pt.spent)}$top.';
    }
    return 'Ketik transaksi seperti “Kopi 2 gelas 50rb”, simulasi keputusan seperti “Kalau beli AC 3jt aman?”, atau tanyakan “Aman belanja hari ini” & “Saldo kita”.';
  }

  static FamilyMeetingReport buildFamilyMeeting({
    required bool weekly,
    required FamilyProfile profile,
    required List<TxItem> rows,
    required List<FixedExpenseRule> fixedExpenses,
    required List<GoalItem> goals,
  }) {
    final ymNow = todayIso().substring(0, 7);
    final ymPrev = stepMonthYm(ymNow, -1);
    List<TxItem> curRows;
    List<TxItem> prevRows;
    String label;

    if (weekly) {
      final startCur = shiftDateIso(-6);
      final startPrev = shiftDateIso(-13);
      final endPrev = shiftDateIso(-7);
      curRows = rows
          .where((r) =>
              r.txDate.compareTo(startCur) >= 0 &&
              r.txDate.compareTo(todayIso()) <= 0)
          .toList();
      prevRows = rows
          .where((r) =>
              r.txDate.compareTo(startPrev) >= 0 &&
              r.txDate.compareTo(endPrev) <= 0)
          .toList();
      label = 'Mingguan (${fmtDateId(startCur)} – Hari ini)';
    } else {
      curRows = rows.where((r) => r.txDate.startsWith(ymNow)).toList();
      prevRows = rows.where((r) => r.txDate.startsWith(ymPrev)).toList();
      label = 'Bulanan · ${fmtMonthFull(ymNow)}';
    }

    final cur = computeTotals(curRows, goals: goals);
    final prev = computeTotals(prevRows, goals: goals);
    final all = computeTotals(rows, goals: goals);
    final savePct = cur.inc > 0 ? (cur.saved / cur.inc) * 100.0 : 0.0;

    final goalSummaries = goals.map((g) {
      final s = all.goalSaved[g.id] ?? 0;
      final p = ((s / (g.targetAmount > 0 ? g.targetAmount : 1)) * 100)
          .round()
          .clamp(0, 100);
      return '${g.title} ($p% · ${rp(s)}/${rp(g.targetAmount)})';
    }).toList();

    final rises = <({String cat, int diff, int val, int oldVal})>[];
    for (final e in cur.byCat.entries) {
      final oldVal = prev.byCat[e.key] ?? 0;
      if (e.value > oldVal && e.value - oldVal >= 50000) {
        rises.add(
            (cat: e.key, diff: e.value - oldVal, val: e.value, oldVal: oldVal));
      }
    }
    rises.sort((a, b) => b.diff.compareTo(a.diff));
    final riseText = rises.isNotEmpty
        ? rises
            .take(2)
            .map((x) =>
                '${x.cat} naik ${rp(x.diff)} (${rp(x.oldVal)} → ${rp(x.val)})')
            .join('; ')
        : 'Belum ada lonjakan kategori dibanding periode sebelumnya.';

    final activeFixed =
        fixedExpenses.where((r) => r.deletedAt == null).toList();
    final fixedSum = activeFixed.fold<int>(0, (s, r) => s + r.amount);
    final billText = activeFixed.isNotEmpty
        ? '${activeFixed.length} pengeluaran tetap sebesar ${rp(fixedSum)} (${activeFixed.map((r) => '${r.description} tgl ${r.dayOfMonth}').join(', ')})'
        : 'Belum ada jadwal pengeluaran tetap yang tercatat.';

    final leaks = cur.byCatCount.entries
        .where((e) => e.value >= 3 && e.key != 'Tagihan')
        .map((e) => (cat: e.key, cnt: e.value, total: cur.byCat[e.key] ?? 0))
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    final nonBillCats = cur.byCat.entries
        .where((e) => e.key != 'Tagihan')
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    var savePotText =
        'Catat beberapa transaksi dulu agar GoRich bisa mendeteksi potensi penghematan.';
    if (leaks.isNotEmpty) {
      final l = leaks.first;
      final est = ((l.total * 0.2) / 5000).round() * 5000;
      savePotText =
          'Terdeteksi transaksi berulang di kategori ${l.cat} (${l.cnt}× senilai ${rp(l.total)}). Menurunkan 20% dapat menghemat sekitar ${rp(est)} untuk Goals bersama.';
    } else if (nonBillCats.isNotEmpty) {
      final top = nonBillCats.first;
      final est = ((top.value * 0.15) / 5000).round() * 5000;
      savePotText =
          'Pos non-tagihan terbesar adalah ${top.key} (${rp(top.value)}). Efisiensi 15% berpotensi menambah tabungan ${rp(est)}.';
    }

    final baseInc = cur.inc > 0 ? cur.inc : profile.totalSalary;
    final targetBudget = baseInc > 0
        ? ((baseInc * 0.7) / 50000).round() * 50000
        : (fixedSum > ((cur.spent * 0.9) / 50000).round() * 50000
            ? fixedSum
            : ((cur.spent * 0.9) / 50000).round() * 50000);
    final budgetText = baseInc > 0
        ? 'Dari total pemasukan ${rp(baseInc)}, usulan batas pengeluaran ${rp(targetBudget)} (70%) agar tabungan konsisten ≥20% (${rp((baseInc * 0.2).round())}) dan ada cadangan 10%.'
        : 'Usulan batas pengeluaran periode berikut sekitar ${rp(targetBudget)}.';

    return FamilyMeetingReport(
      label: label,
      current: cur,
      savePct: savePct,
      goalSummaries: goalSummaries,
      riseText: riseText,
      billText: billText,
      savePotText: savePotText,
      budgetText: budgetText,
    );
  }
}
