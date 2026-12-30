import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/formatters.dart';
import '../../core/models.dart';

class PengaturanTab extends StatefulWidget {
  final GoRichStore store;
  final VoidCallback onOpenSync;

  const PengaturanTab({
    super.key,
    required this.store,
    required this.onOpenSync,
  });

  @override
  State<PengaturanTab> createState() => _PengaturanTabState();
}

class _PengaturanTabState extends State<PengaturanTab> {
  late TextEditingController _n0;
  late TextEditingController _n1;
  late TextEditingController _payday;
  late TextEditingController _budget;
  final _walletCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  late String _budgetScope;

  @override
  void initState() {
    super.initState();
    final p = widget.store.profile;
    _n0 = TextEditingController(text: p.name0);
    _n1 = TextEditingController(text: p.name1);
    _payday = TextEditingController(text: '${p.payday}');
    _budget = TextEditingController(text: '${p.budget}');
    _budgetScope = p.budgetScope;
  }

  @override
  void dispose() {
    _n0.dispose();
    _n1.dispose();
    _payday.dispose();
    _budget.dispose();
    _walletCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _msg(String s) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _openRecurringDialog() async {
    var person = widget.store.activePerson;
    var txType = -1;
    final descCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final dayCtrl = TextEditingController(text: '5');
    var cat = kExpCategories.first;
    var wallet = widget.store.walletNames.first;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final cats = txType == 1 ? kIncCategories : kExpCategories;
          if (!cats.contains(cat)) cat = cats.first;
          return AlertDialog(
            title: const Text('Tambah transaksi rutin'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: person,
                          decoration:
                              const InputDecoration(labelText: 'Pencatat'),
                          items: [
                            DropdownMenuItem(
                                value: 0,
                                child: Text(widget.store.profile.name0)),
                            DropdownMenuItem(
                                value: 1,
                                child: Text(widget.store.profile.name1)),
                          ],
                          onChanged: (v) => setState(() => person = v ?? 0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: txType,
                          decoration: const InputDecoration(labelText: 'Jenis'),
                          items: const [
                            DropdownMenuItem(
                                value: -1, child: Text('Pengeluaran')),
                            DropdownMenuItem(
                                value: 1, child: Text('Pemasukan')),
                          ],
                          onChanged: (v) => setState(() => txType = v ?? -1),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Keterangan',
                        hintText: 'Listrik, WiFi, Cicilan, Gaji'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amtCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Nominal (Rp)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: dayCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Tgl (1-28)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: cat,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: cats
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => setState(() => cat = v ?? cats.first),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: wallet,
                    decoration: const InputDecoration(labelText: 'Dompet'),
                    items: widget.store.walletNames
                        .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                        .toList(),
                    onChanged: (v) => setState(
                        () => wallet = v ?? widget.store.walletNames.first),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Batal')),
              FilledButton(
                onPressed: () async {
                  final d = descCtrl.text.trim();
                  final n = int.tryParse(amtCtrl.text.trim()) ?? 0;
                  final day = (int.tryParse(dayCtrl.text.trim()) ?? 1)
                      .clamp(1, 28);
                  if (d.isEmpty || n <= 0) return;
                  await widget.store.addRecurring(RecurringRule(
                    id: const Uuid().v4(),
                    person: person,
                    txType: txType,
                    amount: n,
                    description: d,
                    category: cat,
                    scope: 'bersama',
                    walletName: wallet,
                    dayOfMonth: day,
                    updatedAt: DateTime.now().millisecondsSinceEpoch,
                  ));
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = store.profile;
    final all = store.allTotals;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        const Text('Profil, Gajian & Tampilan',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _n0,
                        decoration: const InputDecoration(labelText: 'Nama 1'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _n1,
                        decoration: const InputDecoration(labelText: 'Nama 2'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _payday,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Tgl gajian (1-31)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: store.toggleDarkMode,
                        icon: Icon(p.darkMode
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined),
                        label: Text(p.darkMode ? 'Mode Terang' : 'Mode Gelap'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      final a = _n0.text.trim();
                      final b = _n1.text.trim();
                      if (a.isEmpty ||
                          b.isEmpty ||
                          a.toLowerCase() == b.toLowerCase()) {
                        _msg('Isi dua nama yang berbeda');
                        return;
                      }
                      await store.updateProfilePrefs(
                        name0: a,
                        name1: b,
                        payday: int.tryParse(_payday.text.trim()) ?? 25,
                      );
                      _msg('Profil & tanggal gajian disimpan');
                    },
                    child: const Text('Simpan profil & gajian'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),
        const Text('Koneksi & Sinkronisasi Tanpa Server',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ruang ${p.roomId}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context).hintColor)),
                          Text(
                            store.pendingCount > 0
                                ? '🟡 ${store.pendingCount} transaksi lokal baru'
                                : '🟢 Tersinkron pukul ${fmtTimeHm(p.lastSyncAt)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: widget.onOpenSync,
                      child: const Text('Sinkronkan'),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: p.autoSync,
                  onChanged: (v) async {
                    await store.setAutoSync(v);
                    _msg(v
                        ? 'Auto-sync lokal aktif'
                        : 'Mode tunda sinkronisasi aktif');
                  },
                  title: const Text('Tandai otomatis tersinkron saat mencatat',
                      style: TextStyle(fontSize: 13.5)),
                ),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: QrImageView(
                      data: 'gorich://${p.roomId}',
                      size: 132,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    'QR Ruang Keluarga · ${p.roomId}',
                    style: TextStyle(
                        fontSize: 12, color: Theme.of(context).hintColor),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),
        const Text('Anggaran Bulanan',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _budget,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Batas rupiah'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _budgetScope,
                        decoration:
                            const InputDecoration(labelText: 'Cakupan'),
                        items: const [
                          DropdownMenuItem(
                              value: 'all', child: Text('Semua')),
                          DropdownMenuItem(
                              value: 'bersama', child: Text('Bersama')),
                        ],
                        onChanged: (v) =>
                            setState(() => _budgetScope = v ?? 'all'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      await store.updateBudget(
                          int.tryParse(_budget.text.trim()) ?? 0, _budgetScope);
                      _msg('Anggaran bulanan disimpan');
                    },
                    child: const Text('Simpan anggaran'),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Transaksi Rutin (${store.recurring.length})',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            FilledButton(
              onPressed: _openRecurringDialog,
              child: const Text('+ Tambah'),
            ),
          ],
        ),
        ...store.recurring.map(
          (r) => Card(
            child: ListTile(
              title: Text(r.description,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle:
                  Text('Tgl ${r.dayOfMonth} · ${rp(r.amount)} · ${r.category}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      await store.recordRecurring(r);
                      _msg('"${r.description}" dicatat');
                    },
                    child: const Text('Catat'),
                  ),
                  IconButton(
                    onPressed: () => store.deleteRecurring(r.id),
                    icon: const Icon(Icons.delete_outline,
                        color: GoRichColors.negLight),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),
        const Text('Dompet / Sumber Dana',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: store.walletNames
                      .map((w) => Chip(label: Text('$w · ${rp(all.walletBal[w] ?? 0)}')))
                      .toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _walletCtrl,
                        decoration: const InputDecoration(
                            hintText: 'Tambah dompet (mis. BCA, GoPay)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () async {
                        final w = _walletCtrl.text.trim();
                        if (w.isEmpty) return;
                        await store.addWallet(w);
                        _walletCtrl.clear();
                        _msg('Dompet "$w" ditambahkan');
                      },
                      child: const Text('Tambah'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),
        const Text('Keamanan & Backup Terenkripsi (AES-256)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Kata sandi / PIN backup (min 4 karakter)',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          final pw = _passCtrl.text.trim();
                          if (pw.length < 4) {
                            _msg('Isi kata sandi minimal 4 karakter');
                            return;
                          }
                          await store.shareEncryptedBackup(pw);
                        },
                        child: const Text('🔒 Backup'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final pw = _passCtrl.text.trim();
                          if (pw.length < 4) {
                            _msg('Masukkan kata sandi dulu');
                            return;
                          }
                          try {
                            final n = await store.restoreEncryptedBackup(pw);
                            if (n != null) {
                              _msg('$n data dipulihkan dari backup');
                            }
                          } catch (_) {
                            _msg('Kata sandi salah atau file rusak');
                          }
                        },
                        child: const Text('🔓 Pulihkan'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: store.shareCsvExport,
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('Export Laporan CSV (Excel)'),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await store.resetDemo();
                          _msg('Data contoh dimuat ulang');
                        },
                        child: const Text('Data contoh'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: GoRichColors.negLight),
                        onPressed: () async {
                          await store.clearAllTx();
                          _msg('Riwayat transaksi dikosongkan');
                        },
                        child: const Text('Kosongkan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
