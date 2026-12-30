import 'package:flutter/material.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/analytics/finance_engine.dart';
import '../../core/formatters.dart';
import '../tx_widgets.dart';

class BerandaTab extends StatelessWidget {
  final GoRichStore store;
  final VoidCallback onOpenSync;

  const BerandaTab({
    super.key,
    required this.store,
    required this.onOpenSync,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final runway = store.runway;
    final all = runway.all;
    final ymNow = todayIso().substring(0, 7);
    final mNow = FinanceEngine.computeTotals(
      store.rows.where((r) => r.txDate.startsWith(ymNow)).toList(),
      goals: store.goals,
    );
    final autoBudget = runway.autoMonthlyBudget;
    final budgetUsed = mNow.spent;
    final budgetPct =
        autoBudget > 0 ? ((budgetUsed / autoBudget) * 100).round() : 0;
    final pendingFixed =
        FinanceEngine.pendingFixedThisMonth(store.fixedExpenses, store.rows);
    final pendingSalaries = store.pendingSalariesThisMonth();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // 1. Kartu Menunggu Sinkronisasi Pasangan
        if (store.pendingCount > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF2B2411) : const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color:
                    dark ? const Color(0xFF5C4A1B) : const Color(0xFFF0D58C),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🟡 Menunggu sinkronisasi pasangan',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: dark
                        ? const Color(0xFFF7D98B)
                        : const Color(0xFF664800),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                    'Sinkronisasi terakhir pukul ${fmtTimeHm(store.profile.lastSyncAt)}'),
                Text('Transaksi lokal baru sebanyak ${store.pendingCount}'),
                Text(
                    'Total pengeluaran lokal baru ${rp(store.pendingExpenseTotal)}'),
                const SizedBox(height: 6),
                Text(
                  'Saldo keluarga masih bersifat sementara.',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: dark
                        ? const Color(0xFFF7D98B)
                        : const Color(0xFF664800),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onOpenSync,
                    child: const Text('Sinkronkan sekarang'),
                  ),
                ),
              ],
            ),
          ),

        // 2. Hero Card: Dana Tersedia Sampai Gajian
        HeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DANA TERSEDIA SAMPAI GAJIAN (${runway.days} HARI)',
                          style: const TextStyle(
                            color: GoRichColors.gold,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 4),
                        RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: rp(runway.perDay),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.8,
                                ),
                              ),
                              const TextSpan(
                                text: '/hari',
                                style: TextStyle(
                                  color: Color(0xFFCBEDE2),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Gajian terdekat ${runway.nextPaydayOwner} tgl ${runway.nextPaydayDate} · Dana bebas ${rp(runway.freeFunds)}'
                          '${runway.reservedBills > 0 ? ' (cadangan pengeluaran tetap ${rp(runway.reservedBills)})' : ''}',
                          style: const TextStyle(
                            color: Color(0xFFCBEDE2),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (store.pendingCount > 0)
                    const MiniBadge(
                      'Sementara',
                      bg: Color(0x40F6D387),
                      fg: GoRichColors.gold,
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(color: Color(0x38FFFFFF), height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _HeroMetric('Saldo Keluarga', rp(all.sum), Colors.white),
                  _HeroMetric('Tabungan Goals', rp(all.saved), GoRichColors.gold),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _showAssetInfo(context, all),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Total Aset',
                                  style: TextStyle(
                                      color: Color(0xFFCBEDE2),
                                      fontSize: 11.5)),
                              SizedBox(width: 3),
                              Icon(Icons.info_outline,
                                  size: 13, color: GoRichColors.gold),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rp(all.totalAsset),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 3. Tombol Besar: Pengeluaran & Pemasukan (Ayah/Ibu)
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () =>
                    showTxEditorDialog(context, store, presetType: -1),
                icon: const Icon(Icons.remove_circle_outline, size: 18),
                label: const Text('Pengeluaran'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: () =>
                    showTxEditorDialog(context, store, presetType: 1),
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Pemasukan'),
                style: FilledButton.styleFrom(
                  backgroundColor: GoRichColors.goldBtn,
                  foregroundColor: const Color(0xFF2B1D00),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 4. Anggaran Bulanan Otomatis (dari Total Pemasukan)
        if (autoBudget > 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Anggaran ${fmtMonthFull(ymNow)} (Otomatis)',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        '$budgetPct%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: budgetPct >= 100
                              ? (dark
                                  ? GoRichColors.negDark
                                  : GoRichColors.negLight)
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 9,
                      value: (budgetUsed / autoBudget).clamp(0.0, 1.0),
                      color: budgetPct >= 100
                          ? GoRichColors.negLight
                          : (budgetPct >= 80
                              ? Colors.orange
                              : GoRichColors.emeraldBright),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Terpakai ${rp(budgetUsed)} / ${rp(autoBudget)}',
                          style: TextStyle(
                              fontSize: 12, color: Theme.of(context).hintColor)),
                      Text(
                        budgetUsed > autoBudget
                            ? 'Lebih ${rp(budgetUsed - autoBudget)}'
                            : 'Sisa ${rp(autoBudget - budgetUsed)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: budgetUsed > autoBudget
                              ? (dark
                                  ? GoRichColors.negDark
                                  : GoRichColors.negLight)
                              : Theme.of(context).hintColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

        // 5. Pengingat Catat Gaji Bulan Ini (Ayah / Ibu)
        if (pendingSalaries.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Catat gaji bulan ini',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          ...pendingSalaries.map(
            (s) => Card(
              child: ListTile(
                title: Text('Gaji bulanan ${s.name}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Jadwal tgl ${s.day} · ${rp(s.amount)}'),
                trailing: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: GoRichColors.goldBtn,
                    foregroundColor: const Color(0xFF2B1D00),
                  ),
                  onPressed: () async {
                    await store.recordMonthlySalary(s.person);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content:
                                Text('Gaji bulanan ${s.name} dicatat!')),
                      );
                    }
                  },
                  child: const Text('Catat'),
                ),
              ),
            ),
          ),
        ],

        // 6. Pengeluaran Tetap Bulan Ini
        if (pendingFixed.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Pengeluaran tetap bulan ini',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          ...pendingFixed.map(
            (r) => Card(
              child: ListTile(
                title: Text(r.description,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Tgl ${r.dayOfMonth} · ${rp(r.amount)}'),
                trailing: FilledButton(
                  onPressed: () async {
                    await store.recordFixedExpense(r);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content:
                                Text('"${r.description}" dicatat bulan ini')),
                      );
                    }
                  },
                  child: const Text('Catat'),
                ),
              ),
            ),
          ),
        ],

        // 7. Shortcut ringkas ke Chat (tempat semua riwayat berada)
        const SizedBox(height: 10),
        Card(
          child: ListTile(
            leading: const Icon(Icons.chat_bubble_outline,
                color: GoRichColors.emeraldBright),
            title: Text('Lihat ${store.rows.length} riwayat di Chat',
                style:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text(
                'Catat transaksi, edit, hapus, & simulasi keputusan',
                style: TextStyle(fontSize: 12)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => store.setTab(2),
          ),
        ),
      ],
    );
  }

  void _showAssetInfo(BuildContext context, FinanceTotals all) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cara Hitung Total Aset'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Total Aset = Saldo Keluarga + Tabungan Goals',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text('• Saldo Keluarga: ${rp(all.sum)}'),
            Text('• Tabungan Goals: ${rp(all.saved)}'),
            Text('• Total Aset: ${rp(all.totalAsset)}'),
            const SizedBox(height: 10),
            const Text(
              'Setara dengan total seluruh Pemasukan dikurangi Pengeluaran sejak awal pencatatan.\n\n'
              'Nabung ke Goals, tarik tabungan, atau transfer antar pasangan hanya memindahkan pos uang (Total Aset tetap). Nominal gaji di Pengaturan akan menambah Total Aset setelah dicatat sebagai Pemasukan.',
              style: TextStyle(fontSize: 12.5),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _HeroMetric(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Color(0xFFCBEDE2), fontSize: 11.5)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w700, fontSize: 13.5)),
      ],
    );
  }
}
