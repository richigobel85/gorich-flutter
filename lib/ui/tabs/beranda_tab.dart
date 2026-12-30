import 'package:flutter/material.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/analytics/finance_engine.dart';
import '../../core/formatters.dart';
import '../../core/models.dart';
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
      wallets: store.walletNames,
      goals: store.goals,
    );
    final budgetUsed = store.profile.budgetScope == 'bersama'
        ? mNow.bersamaSpent
        : mNow.spent;
    final budgetPct = store.profile.budget > 0
        ? ((budgetUsed / store.profile.budget) * 100).round()
        : 0;
    final pendingRec =
        FinanceEngine.pendingRecurringThisMonth(store.recurring, store.rows);

    final filtered = store.rows.reversed.where((r) {
      if (store.searchQuery.isNotEmpty) {
        final hay =
            '${r.description} ${r.category} ${r.walletName} ${store.profile.nameOf(r.person)}'
                .toLowerCase();
        if (!hay.contains(store.searchQuery.toLowerCase())) return false;
      }
      if (store.filterType != 'all' && '${r.txType}' != store.filterType) {
        return false;
      }
      if (store.filterScope != 'all' &&
          (r.txType != -1 || r.scope != store.filterScope)) {
        return false;
      }
      if (store.filterCat != 'all' && r.category != store.filterCat) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        // 1. Kartu Menunggu Sinkronisasi Pasangan (persis konsep user)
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
                          'Gajian tgl ${store.profile.payday} · Dana bebas ${rp(runway.freeFunds)}'
                          '${runway.reservedBills > 0 ? ' (cadangan tagihan ${rp(runway.reservedBills)})' : ''}',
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
                  _HeroMetric(
                      'Tabungan Impian', rp(all.saved), GoRichColors.gold),
                  _HeroMetric('Total Aset', rp(all.totalAsset), Colors.white),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 3. Tombol Besar Aksi Cepat
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () =>
                    showTxEditorDialog(context, store, presetType: -1),
                icon: const Icon(Icons.add, size: 19),
                label: const Text('Catat Cepat'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => store.setTab(1),
                icon: const Icon(Icons.assessment_outlined, size: 18),
                label: const Text('Rapat Keuangan'),
                style: FilledButton.styleFrom(
                  backgroundColor: GoRichColors.goldBtn,
                  foregroundColor: const Color(0xFF2B1D00),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 4. Ringkasan Dompet
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: store.walletNames.map((w) {
            final v = all.walletBal[w] ?? 0;
            return SizedBox(
              width: (MediaQuery.of(context).size.width - 36) / 2,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w,
                          style: TextStyle(
                              fontSize: 12, color: Theme.of(context).hintColor)),
                      const SizedBox(height: 2),
                      Text(
                        rp(v),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: v < 0
                              ? (dark
                                  ? GoRichColors.negDark
                                  : GoRichColors.negLight)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),

        // 5. Progres Anggaran Bulanan
        if (store.profile.budget > 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Anggaran ${fmtMonthFull(ymNow)}',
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
                      value: (budgetUsed / store.profile.budget).clamp(0.0, 1.0),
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
                      Text(
                          'Terpakai ${rp(budgetUsed)} / ${rp(store.profile.budget)}',
                          style: TextStyle(
                              fontSize: 12, color: Theme.of(context).hintColor)),
                      Text(
                        budgetUsed > store.profile.budget
                            ? 'Lebih ${rp(budgetUsed - store.profile.budget)}'
                            : 'Sisa ${rp(store.profile.budget - budgetUsed)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: budgetUsed > store.profile.budget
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

        // 6. Pengingat Rutin Bulan Ini
        if (pendingRec.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text('Pengingat rutin bulan ini',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          ...pendingRec.map(
            (r) => Card(
              child: ListTile(
                title: Text(r.description,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    'Tgl ${r.dayOfMonth} · ${rp(r.amount)} (${typeLabel(r.txType)})'),
                trailing: FilledButton(
                  onPressed: () async {
                    await store.recordRecurring(r);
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

        // 7. Pencarian & Filter Riwayat
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Riwayat (${filtered.length})',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            if (store.searchQuery.isNotEmpty ||
                store.filterType != 'all' ||
                store.filterScope != 'all' ||
                store.filterCat != 'all')
              TextButton(
                onPressed: store.resetFilter,
                child: const Text('Reset filter'),
              ),
          ],
        ),
        TextField(
          decoration: const InputDecoration(
            hintText: 'Cari keterangan, kategori, dompet…',
            prefixIcon: Icon(Icons.search, size: 19),
          ),
          onChanged: (v) => store.updateFilter(q: v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: store.filterType,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Semua jenis')),
                  DropdownMenuItem(value: '-1', child: Text('Pengeluaran')),
                  DropdownMenuItem(value: '1', child: Text('Pemasukan')),
                  DropdownMenuItem(value: '0', child: Text('Transfer')),
                  DropdownMenuItem(value: '2', child: Text('Tabungan')),
                  DropdownMenuItem(value: '3', child: Text('Tarik')),
                ],
                onChanged: (v) => store.updateFilter(t: v ?? 'all'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: store.filterScope,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(
                      value: 'all', child: Text('Bersama & Pribadi')),
                  DropdownMenuItem(value: 'bersama', child: Text('Bersama')),
                  DropdownMenuItem(value: 'pribadi', child: Text('Pribadi')),
                ],
                onChanged: (v) => store.updateFilter(scope: v ?? 'all'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (filtered.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  store.rows.isEmpty
                      ? 'Belum ada catatan transaksi.'
                      : 'Tidak ada transaksi yang cocok dengan filter.',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ),
            ),
          )
        else
          ...filtered.take(40).map(
                (r) => TxCard(
                  tx: r,
                  store: store,
                  onEdit: () =>
                      showTxEditorDialog(context, store, existing: r),
                  onDelete: () => _confirmDelete(context, r),
                ),
              ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, TxItem r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus catatan?'),
        content: Text('Hapus "${r.description}" (${rp(r.amount)})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: GoRichColors.negLight),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) await store.deleteTransaction(r.id);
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
