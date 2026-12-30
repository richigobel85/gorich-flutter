import 'package:intl/intl.dart';

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const _monthsFull = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

final _idFmt = NumberFormat('#,##0', 'en_US');

String rp(int n, {bool signed = false}) {
  final sign = n < 0 ? '-' : (signed && n > 0 ? '+' : '');
  final formatted = _idFmt.format(n.abs()).replaceAll(',', '.');
  return '${sign}Rp$formatted';
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String todayIso() => isoDate(DateTime.now());

String shiftDateIso(int days) =>
    isoDate(DateTime.now().add(Duration(days: days)));

String addMonthsYm(int months) {
  final now = DateTime.now();
  final d = DateTime(now.year, now.month + months, 1);
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
}

String stepMonthYm(String ym, int delta) {
  final parts = ym.split('-');
  final d = DateTime(int.parse(parts[0]), int.parse(parts[1]) + delta, 1);
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
}

String fmtDateId(String iso) {
  if (iso.length < 10) return iso;
  if (iso == todayIso()) return 'Hari ini';
  if (iso == shiftDateIso(-1)) return 'Kemarin';
  final p = iso.split('-');
  final y = int.parse(p[0]);
  final m = int.parse(p[1]);
  final d = int.parse(p[2]);
  return '$d ${_monthsShort[m - 1]} $y';
}

String fmtMonthFull(String ym) {
  if (ym == 'all' || ym.length < 7) return 'Semua Periode';
  final p = ym.split('-');
  return '${_monthsFull[int.parse(p[1]) - 1]} ${p[0]}';
}

String fmtMonthShort(String ym) {
  if (ym.length < 7) return ym;
  return _monthsShort[int.parse(ym.split('-')[1]) - 1];
}

String fmtTimeHm(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';
}

int daysUntilPayday(int payday, [DateTime? ref]) {
  final now = ref ?? DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final lastDayThis = DateTime(now.year, now.month + 1, 0).day;
  var target = DateTime(now.year, now.month, payday.clamp(1, lastDayThis));
  if (!target.isAfter(today)) {
    final lastDayNext = DateTime(now.year, now.month + 2, 0).day;
    target = DateTime(now.year, now.month + 1, payday.clamp(1, lastDayNext));
  }
  final diff = target.difference(today).inDays;
  return diff < 1 ? 1 : diff;
}
