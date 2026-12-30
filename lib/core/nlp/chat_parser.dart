import '../formatters.dart';
import '../models.dart';

class ParsedAmount {
  final int value;
  final int start;
  final int end;
  const ParsedAmount(this.value, this.start, this.end);
}

class ParsedDraft {
  final int txType;
  final int amount;
  final String description;
  final String txDate;
  final String category;
  final String scope;
  final String walletName;
  final String? goalId;

  const ParsedDraft({
    required this.txType,
    required this.amount,
    required this.description,
    required this.txDate,
    required this.category,
    required this.scope,
    required this.walletName,
    this.goalId,
  });
}

class ChatParser {
  static final _numRe = RegExp(
    r'(?:rp\.?\s*)?(?:(\d{1,3}(?:\.\d{3})+)(?:,(\d{1,2}))?|(\d+)(?:[.,](\d{1,2}))?(?=\s*(?:juta|jt|ribu|rb|k)\b)|(\d+)(?:,(\d{1,2}))?)(?:\s*(juta|jt|ribu|rb|k)\b)?',
    caseSensitive: false,
  );

  static final _qtyAfterRe = RegExp(
    r'^\s*(gelas|pcs|buah|biji|liter|ltr|kg|gram|gr|hari|bulan|bln|minggu|mgg|tahun|thn|orang|org|porsi|bungkus|bks|botol|btl|pack|pak|lusin|kali|x)\b',
    caseSensitive: false,
  );

  static ParsedAmount? extractAmount(String input) {
    final lower = input.toLowerCase();
    final matches = _numRe.allMatches(lower).toList();
    if (matches.isEmpty) return null;

    final scored = <({RegExpMatch m, int val, int score, bool isQty})>[];
    for (final m in matches) {
      final full = m.group(0) ?? '';
      final hasRp = full.contains('rp');
      final hasThousand = m.group(1) != null;
      final unit = m.group(7) ?? '';
      final intPart = m.group(1) != null
          ? m.group(1)!.replaceAll('.', '')
          : (m.group(3) ?? m.group(5) ?? '');
      if (intPart.isEmpty) continue;
      final decPart = m.group(2) ?? m.group(4) ?? m.group(6) ?? '';
      final mult = unit.isEmpty
          ? 1.0
          : (unit.startsWith('j') ? 1000000.0 : 1000.0);
      final parsedDouble =
          double.tryParse(decPart.isEmpty ? intPart : '$intPart.$decPart');
      if (parsedDouble == null) continue;
      final val = (parsedDouble * mult).round();
      if (val <= 0 || val > 1000000000000) continue;

      final after = lower.substring(m.end);
      final isQty = !hasRp &&
          unit.isEmpty &&
          !hasThousand &&
          _qtyAfterRe.hasMatch(after);

      var score = 0;
      if (hasRp) score += 100;
      if (unit.isNotEmpty) score += 80;
      if (hasThousand) score += 70;
      if (isQty) score -= 90;
      if (val >= 1000) score += 20;
      if (m.start > lower.length * 0.4) score += 5;

      scored.add((m: m, val: val, score: score, isQty: isQty));
    }

    if (scored.isEmpty) return null;
    scored.sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : b.val.compareTo(a.val);
    });
    final best = scored.first;
    if (best.isQty && scored.length == 1) return null;
    return ParsedAmount(best.val, best.m.start, best.m.end);
  }

  static String detectCategory(String text, int t) {
    final s = text.toLowerCase();
    if (t == 0) return 'Transfer';
    if (t == 2 || t == 3) return 'Tabungan';
    if (t == 1) {
      if (RegExp(r'gaji|bulanan|payroll').hasMatch(s)) return 'Gaji';
      if (RegExp(r'bonus|thr|hadiah|komisi|cashback|dividen').hasMatch(s)) {
        return 'Bonus';
      }
      if (RegExp(r'freelance|proyek|project|klien|jualan|usaha|honor')
          .hasMatch(s)) {
        return 'Usaha/Freelance';
      }
      return 'Lainnya';
    }
    if (RegExp(
            r'makan|kopi|minum|bakso|nasi|ayam|mie|soto|cafe|kafe|resto|warteg|jajan|snack|sarapan|gofood|grabfood|shopeefood|boba|teh|roti|sate')
        .hasMatch(s)) {
      return 'Makan & Minum';
    }
    if (RegExp(
            r'belanja|pasar|supermarket|minimarket|indomaret|alfamart|sabun|dapur|beras|sayur|buah|baju|sepatu|shopee|tokopedia|lazada|blibli|galon|gas')
        .hasMatch(s)) {
      return 'Belanja';
    }
    if (RegExp(
            r'bensin|bbm|pertalite|pertamax|parkir|tol|ojol|gojek|grab|maxim|kereta|krl|mrt|lrt|bus|transjakarta|pesawat|servis|oli|cuci motor|cuci mobil|transport')
        .hasMatch(s)) {
      return 'Transport';
    }
    if (RegExp(
            r'listrik|pln|token|air|pdam|wifi|internet|indihome|pulsa|kuota|paket\s+(data|internet|\d+\s+hari)|kos|kontrakan|cicilan|kpr|bpjs|asuransi|pajak|iuran|ipl|netflix|spotify|tagihan')
        .hasMatch(s)) {
      return 'Tagihan';
    }
    if (RegExp(
            r'obat|apotek|dokter|klinik|rumah sakit|\brs\b|vitamin|lab|gigi|kesehatan|gym|olahraga')
        .hasMatch(s)) {
      return 'Kesehatan';
    }
    if (RegExp(
            r'nonton|bioskop|tiket masuk|liburan|hotel|wisata|game|rekreasi|konser|hobi|hiburan')
        .hasMatch(s)) {
      return 'Hiburan';
    }
    return 'Lainnya';
  }

  static String detectWallet(String text, List<String> wallets) {
    final s = text.toLowerCase();
    for (final w in wallets) {
      if (s.contains(w.toLowerCase())) return w;
    }
    if (RegExp(r'\b(cash|tunai)\b').hasMatch(s) && wallets.contains('Tunai')) {
      return 'Tunai';
    }
    if (RegExp(r'\b(gopay|ovo|dana|shopeepay|linkaja|qris|ewallet|e-wallet)\b')
            .hasMatch(s) &&
        wallets.contains('E-Wallet')) {
      return 'E-Wallet';
    }
    if (RegExp(r'\b(bca|bri|bni|mandiri|bsi|jago|seabank|rekening|atm|bank)\b')
            .hasMatch(s) &&
        wallets.contains('Bank')) {
      return 'Bank';
    }
    return wallets.isNotEmpty ? wallets.first : 'Bank';
  }

  static String? detectGoal(String text, List<GoalItem> goals) {
    if (goals.isEmpty) return null;
    final s = text.toLowerCase();
    for (final g in goals) {
      final words =
          g.title.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length >= 3);
      if (words.any(s.contains)) return g.id;
    }
    return goals.first.id;
  }

  static bool isSimulationQuery(String input) {
    return RegExp(
          r'\b(kalau|jika|simulasi|rencana|aman\s*(nggak|gak|tidak|\?)|bisa\s+beli|cicil|gimana\s+kalau)\b',
          caseSensitive: false,
        ).hasMatch(input) &&
        RegExp(r'\d').hasMatch(input);
  }

  static ParsedDraft? parse(
    String input, {
    required List<String> wallets,
    required List<GoalItem> goals,
  }) {
    final raw = input.trim();
    if (raw.isEmpty) return null;
    final lower = raw.toLowerCase();
    final best = extractAmount(raw);
    if (best == null) return null;

    var date = todayIso();
    RegExp? dateStrip;
    final daysAgo = RegExp(r'\b(\d+)\s+hari\s+lalu\b').firstMatch(lower);
    if (daysAgo != null) {
      final nDays = int.tryParse(daysAgo.group(1) ?? '') ?? 0;
      if (nDays > 0 && nDays <= 365) {
        date = shiftDateIso(-nDays);
        dateStrip = RegExp(r'\b\d+\s+hari\s+lalu\b', caseSensitive: false);
      }
    } else if (RegExp(r'\bkemarin\b').hasMatch(lower)) {
      date = shiftDateIso(-1);
      dateStrip = RegExp(r'\bkemarin\b', caseSensitive: false);
    } else if (RegExp(r'\bhari ini\b').hasMatch(lower)) {
      dateStrip = RegExp(r'\bhari ini\b', caseSensitive: false);
    }

    var t = -1;
    final isWithdraw = RegExp(
                r'\b(tarik|cair(kan)?|ambil)\b.*\b(tabung|nabung|target|impian|celengan)')
            .hasMatch(lower) ||
        RegExp(r'\b(tabung(an)?|target|impian)\b.*\b(tarik|cair)')
            .hasMatch(lower);
    final isSave =
        RegExp(r'\b(nabung|menabung|tabung(an)?|sisih(kan)?|celeng(an)?)\b')
            .hasMatch(lower);
    final isExpenseTrap = RegExp(
            r'\b(tiket\s+masuk|biaya\s+masuk|masuk\s+tol|parkir\s+masuk|uang\s+masuk\s+sekolah|kirim\s+paket|kirim\s+barang|kirim\s+dokumen|ongkir|jne|jnt|sicepat|anteraja|gosend|grabexpress)\b')
        .hasMatch(lower);
    final isIncomeTransfer =
        RegExp(r'\b(terima\s+transfer|transfer\s+masuk|ditransfer|dapat\s+transfer)\b')
            .hasMatch(lower);
    final isTransfer =
        RegExp(r'\b(transfer|tf|kirim(\s+uang|\s+saldo)?)\b').hasMatch(lower);
    final isIncome = RegExp(
            r'\b(gaji|pemasukan|pendapatan|bonus|thr|komisi|refund|cashback|dividen|freelance|honor|uang\s+masuk|terima\s+uang|dapat\s+uang)\b')
        .hasMatch(lower);

    if (isWithdraw) {
      t = 3;
    } else if (isSave) {
      t = 2;
    } else if (isIncomeTransfer) {
      t = 1;
    } else if (isExpenseTrap) {
      t = -1;
    } else if (isTransfer) {
      t = 0;
    } else if (isIncome) {
      t = 1;
    }

    var desc =
        '${raw.substring(0, best.start)} ${raw.substring(best.end)}'.trim();
    if (dateStrip != null) desc = desc.replaceAll(dateStrip, '').trim();
    desc = desc
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'^[-,:;]+|[-,:;]+$'), '')
        .trim();
    if (desc.isEmpty) desc = typeLabel(t);

    final scope = RegExp(r'\b(pribadi|sendiri)\b').hasMatch(lower)
        ? 'pribadi'
        : 'bersama';
    final cat = detectCategory(desc, t);
    final wallet = detectWallet(raw, wallets);
    final goalId = (t == 2 || t == 3) ? detectGoal(raw, goals) : null;

    return ParsedDraft(
      txType: t,
      amount: best.value,
      description: desc,
      txDate: date,
      category: cat,
      scope: scope,
      walletName: wallet,
      goalId: goalId,
    );
  }
}
