import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/analytics/finance_engine.dart';
import '../../core/formatters.dart';

class AnalisisTab extends StatelessWidget {
  final GoRichStore store;
  const AnalisisTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mt = store.meetingReport;
    final ymNow = todayIso().substring(0, 7);

    final periodRows = store.reportMonth == 'all'
        ? store.rows
        : store.rows.where((r) => r.txDate.startsWith(store.reportMonth)).toList();
    final m = FinanceEngine.computeTotals(
      periodRows,
      wallets: store.walletNames,
      goals: store.goals,
    );
    final catEntries = m.byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final trendMonths = [-3, -2, -1, 0].map((d) => stepMonthYm(ymNow, d)).toList();
    final trendData = trendMonths.map((ym) {
      final t = FinanceEngine.computeTotals(
        store.rows.where((r) => r.txDate.startsWith(ym)).toList(),
        wallets: store.walletNames,
        goals: store.goals,
      );
      return (ym: ym, inc: t.inc, exp: t.spent);
    }).toList();
    var maxTrend = 1;
    for (final d in trendData) {
      if (d.inc > maxTrend) maxTrend = d.inc;
      if (d.exp > maxTrend) maxTrend = d.exp;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // Rapat Keuangan Keluarga Otomatis (NO-BLAME!)
        Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: GoRichColors.emeraldBright, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '📋 Rapat Keuangan Keluarga',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15.5),
                        ),
                        Text(
                          '${mt.label} · Fokus tujuan & kategori',
                          style: TextStyle(
                              fontSize: 12, color: Theme.of(context).hintColor),
                        ),
                      ],
                    ),
                  ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Minggu')),
                      ButtonSegment(value: false, label: Text('Bulan')),
                    ],
                    selected: {store.weeklyMeeting},
                    onSelectionChanged: (s) => store.setWeeklyMeeting(s.first),
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _MeetingRow('Pendapatan', rp(mt.current.inc),
                  dark ? GoRichColors.posDark : GoRichColors.posLight),
              _MeetingRow('Pengeluaran', rp(mt.current.spent),
                  dark ? GoRichColors.negDark : GoRichColors.negLight),
              _MeetingRow('Tabungan', rp(mt.current.saved),
                  dark ? const Color(0xFF4FD6C3) : const Color(0xFF0B7A6B)),
              _MeetingRow('Sisa dana', rp(mt.current.netCash), null),
              _MeetingRow(
                'Persentase tabungan',
                '${mt.savePct.toStringAsFixed(2).replaceAll('.', ',')}%',
                dark ? GoRichColors.gold : const Color(0xFF6B4B00),
              ),
              const SizedBox(height: 10),
              _EvalTile('🎯 Pencapaian target bersama',
                  mt.goalSummaries.join(' · ')),
              _EvalTile('📈 Pengeluaran yang meningkat', mt.riseText),
              _EvalTile('🗓️ Tagihan periode berikutnya', mt.billText),
              _EvalTile('💡 Potensi penghematan & kebocoran', mt.savePotText),
              _EvalTile('📐 Usulan anggaran selanjutnya', mt.budgetText),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        final text = 'Rapat Keuangan Keluarga (${mt.label})\n'
                            '• Pendapatan: ${rp(mt.current.inc)}\n'
                            '• Pengeluaran: ${rp(mt.current.spent)}\n'
                            '• Tabungan: ${rp(mt.current.saved)} (${mt.savePct.toStringAsFixed(2).replaceAll('.', ',')}%)\n'
                            '• Sisa dana: ${rp(mt.current.netCash)}\n\n'
                            'Evaluasi:\n'
                            '- Target: ${mt.goalSummaries.join(' | ')}\n'
                            '- Peningkatan: ${mt.riseText}\n'
                            '- Tagihan berikut: ${mt.billText}\n'
                            '- Penghematan: ${mt.savePotText}\n'
                            '- Usulan anggaran: ${mt.budgetText}';
                        Share.share(text);
                      },
                      child: const Text('Bagikan rapat'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        if (mt.suggestedAgreement != null) {
                          await store.addAgreement(mt.suggestedAgreement!);
                          store.setTab(3);
                        } else {
                          await store.updateBudget(
                              mt.suggestedBudget, store.profile.budgetScope);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(mt.suggestedAgreement != null
                                  ? 'Ditambahkan ke Kesepakatan di tab Impian'
                                  : 'Usulan anggaran diterapkan'),
                            ),
                          );
                        }
                      },
                      child: Text(mt.suggestedAgreement != null
                          ? '+ Kesepakatan'
                          : 'Pakai budget'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Tren 4 Bulan Terakhir
        const SizedBox(height: 16),
        const Text('Tren 4 bulan terakhir',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                SizedBox(
                  height: 112,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: trendData.map((d) {
                      final hInc = ((d.inc / maxTrend) * 80).clamp(3.0, 80.0);
                      final hExp = ((d.exp / maxTrend) * 80).clamp(3.0, 80.0);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Container(
                                width: 14,
                                height: hInc,
                                decoration: BoxDecoration(
                                  color: GoRichColors.emeraldBright,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 14,
                                height: hExp,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD96B57),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(fmtMonthShort(d.ym),
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: Theme.of(context).hintColor)),
                        ],
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                        width: 10, height: 10, color: GoRichColors.emeraldBright),
                    const SizedBox(width: 4),
                    const Text('Pemasukan', style: TextStyle(fontSize: 12)),
                    const SizedBox(width: 14),
                    Container(
                        width: 10, height: 10, color: const Color(0xFFD96B57)),
                    const SizedBox(width: 4),
                    const Text('Pengeluaran', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Rincian Kategori
        const SizedBox(height: 14),
        const Text('Rincian kategori',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => store.shiftReportMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Column(
                  children: [
                    Text(fmtMonthFull(store.reportMonth),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    InkWell(
                      onTap: store.toggleAllPeriod,
                      child: Text(
                        store.reportMonth == 'all'
                            ? 'Kembali ke bulan ini'
                            : 'Lihat semua periode',
                        style: const TextStyle(
                            fontSize: 12, color: GoRichColors.emeraldBright),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: (store.reportMonth == 'all' ||
                          store.reportMonth.compareTo(ymNow) >= 0)
                      ? null
                      : () => store.shiftReportMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
        ),
        if (catEntries.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Center(
                child: Text(
                  'Belum ada pengeluaran di ${fmtMonthFull(store.reportMonth)}.',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ),
            ),
          )
        else ...[
          ...catEntries.map((e) {
            final pct = m.spent > 0 ? ((e.value / m.spent) * 100).round() : 0;
            final cnt = m.byCatCount[e.key] ?? 0;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${e.key} ($pct% · $cnt×)'),
                        Text(rp(e.value),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: (e.value / (m.spent > 0 ? m.spent : 1))
                          .clamp(0.0, 1.0),
                      color: GoRichColors.emeraldBright,
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 6),
          Text(
            'Evaluasi difokuskan pada tujuan dan kategori pengeluaran agar diskusi keluarga tetap nyaman tanpa saling menyalahkan.',
            style:
                TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
          ),
        ],
      ],
    );
  }
}

class _MeetingRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _MeetingRow(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value,
              style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _EvalTile extends StatelessWidget {
  final String title;
  final String body;
  const _EvalTile(this.title, this.body);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF17342C) : const Color(0xFFEEF3EE),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: dark ? const Color(0xFF20B58A) : GoRichColors.emerald,
            ),
          ),
          const SizedBox(height: 2),
          Text(body, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
