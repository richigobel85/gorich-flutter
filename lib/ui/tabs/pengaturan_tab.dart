import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/formatters.dart';
import '../../core/models.dart';
import '../sync_sheet.dart';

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
  late TextEditingController _pd0;
  late TextEditingController _pd1;
  late TextEditingController _sal0;
  late TextEditingController _sal1;
  final _passCtrl = TextEditingController();
  late bool _autoSync;

  @override
  void initState() {
    super.initState();
    final p = widget.store.profile;
    _n0 = TextEditingController(text: p.name0);
    _n1 = TextEditingController(text: p.name1);
    _pd0 = TextEditingController(text: '${p.payday0}');
    _pd1 = TextEditingController(text: '${p.payday1}');
    _sal0 = TextEditingController(text: '${p.salary0}');
    _sal1 = TextEditingController(text: '${p.salary1}');
    _autoSync = p.autoSync;
  }

  @override
  void dispose() {
    _n0.dispose();
    _n1.dispose();
    _pd0.dispose();
    _pd1.dispose();
    _sal0.dispose();
    _sal1.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  void _msg(String s) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }

  Future<void> _openFixedExpenseDialog() async {
    var person = widget.store.activePerson;
    final descCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final dayCtrl = TextEditingController(text: '5');
    var cat = 'Tagihan';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah pengeluaran tetap'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: person,
                  decoration: const InputDecoration(labelText: 'Penanggung'),
                  items: [
                    DropdownMenuItem(
                        value: 0, child: Text(widget.store.profile.name0)),
                    DropdownMenuItem(
                        value: 1, child: Text(widget.store.profile.name1)),
                  ],
                  onChanged: (v) => setState(() => person = v ?? 0),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Keterangan',
                      hintText: 'Listrik, WiFi, Cicilan, BPJS'),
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
                  items: kExpCategories
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => cat = v ?? 'Tagihan'),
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
                final day =
                    (int.tryParse(dayCtrl.text.trim()) ?? 1).clamp(1, 28);
                if (d.isEmpty || n <= 0) return;
                await widget.store.addFixedExpense(FixedExpenseRule(
                  id: const Uuid().v4(),
                  person: person,
                  amount: n,
                  description: d,
                  category: cat,
                  scope: 'bersama',
                  dayOfMonth: day,
                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAllSettings() async {
    final a = _n0.text.trim();
    final b = _n1.text.trim();
    if (a.isEmpty || b.isEmpty || a.toLowerCase() == b.toLowerCase()) {
      _msg('Isi dua nama profil yang berbeda');
      return;
    }
    await widget.store.saveSettings(
      name0: a,
      name1: b,
      payday0: int.tryParse(_pd0.text.trim()) ?? 25,
      payday1: int.tryParse(_pd1.text.trim()) ?? 25,
      salary0: int.tryParse(_sal0.text.trim()) ?? 0,
      salary1: int.tryParse(_sal1.text.trim()) ?? 0,
      autoSync: _autoSync,
    );
    _msg('Pengaturan disimpan');
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = store.profile;
    final autoBudget = store.runway.autoMonthlyBudget;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        // 1. Profil & Jadwal Gajian Ayah / Ibu + Anggaran Otomatis
        const Text('Profil & Gajian Pasangan',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ayah
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _n0,
                        decoration: const InputDecoration(labelText: 'Profil 1'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _pd0,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Tgl Gaji'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sal0,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Nominal Gaji ${_n0.text.isEmpty ? 'Ayah' : _n0.text} (Rp)',
                  ),
                ),
                const Divider(height: 22),
                // Ibu
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _n1,
                        decoration: const InputDecoration(labelText: 'Profil 2'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _pd1,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Tgl Gaji'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sal1,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Nominal Gaji ${_n1.text.isEmpty ? 'Ibu' : _n1.text} (Rp)',
                  ),
                ),
                const SizedBox(height: 12),
                // Info Anggaran Otomatis dari Total Pemasukan
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF17342C)
                        : const Color(0xFFEEF3EE),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Anggaran bulanan (otomatis dari total pemasukan)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        rp(autoBudget),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: GoRichColors.emeraldBright),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _autoSync,
                  onChanged: (v) => setState(() => _autoSync = v),
                  title: const Text('Tandai otomatis tersinkron saat mencatat',
                      style: TextStyle(fontSize: 13)),
                ),
                const SizedBox(height: 4),
                // SATU-SATUNYA TOMBOL SIMPAN DI PENGATURAN
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saveAllSettings,
                    child: const Text('Simpan Pengaturan'),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 2. Pengeluaran Tetap (sebelumnya Transaksi Rutin)
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Pengeluaran Tetap (${store.fixedExpenses.length})',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            OutlinedButton.icon(
              onPressed: _openFixedExpenseDialog,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Tambah'),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        if (store.fixedExpenses.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Belum ada pengeluaran tetap (listrik, internet, cicilan).',
                style: TextStyle(
                    fontSize: 12.5, color: Theme.of(context).hintColor),
              ),
            ),
          )
        else
          ...store.fixedExpenses.map(
            (r) => Card(
              child: ListTile(
                dense: true,
                title: Text(r.description,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle:
                    Text('Tgl ${r.dayOfMonth} · ${rp(r.amount)} · ${r.category}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () async {
                        await store.recordFixedExpense(r);
                        _msg('"${r.description}" dicatat');
                      },
                      child: const Text('Catat'),
                    ),
                    IconButton(
                      onPressed: () => store.deleteFixedExpense(r.id),
                      icon: const Icon(Icons.delete_outline,
                          size: 19, color: GoRichColors.negLight),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // 3. Koneksi & Sinkronisasi Tanpa Server
        const SizedBox(height: 12),
        const Text('Koneksi & Sinkronisasi',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: QrImageView(
                    data: p.joinCode,
                    size: 72,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Kode Gabung: ${p.joinCode}',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'monospace')),
                      Text(
                        store.pendingCount > 0
                            ? '🟡 ${store.pendingCount} catatan lokal baru'
                            : '🟢 Tersinkron ${fmtTimeHm(p.lastSyncAt)}',
                        style: TextStyle(
                            fontSize: 12, color: Theme.of(context).hintColor),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          OutlinedButton(
                            onPressed: widget.onOpenSync,
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Sinkronkan'),
                          ),
                          OutlinedButton(
                            onPressed: () => showJoinRoomDialog(context, store),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Gabung'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 4. Keamanan & Backup Terenkripsi (Ringkas & Sederhana)
        const SizedBox(height: 12),
        const Text('Keamanan & Backup',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'PIN / sandi backup AES-256 (min 4 karakter)',
                    prefixIcon: Icon(Icons.lock_outline, size: 18),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        onPressed: () async {
                          final pw = _passCtrl.text.trim();
                          if (pw.length < 4) {
                            _msg('Isi PIN minimal 4 karakter');
                            return;
                          }
                          await store.shareEncryptedBackup(pw);
                        },
                        child: const Text('Backup',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        onPressed: () async {
                          final pw = _passCtrl.text.trim();
                          if (pw.length < 4) {
                            _msg('Masukkan PIN dulu');
                            return;
                          }
                          try {
                            final n = await store.restoreEncryptedBackup(pw);
                            if (n != null) _msg('$n data dipulihkan');
                          } catch (_) {
                            _msg('PIN salah atau file rusak');
                          }
                        },
                        child: const Text('Pulihkan',
                            style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        onPressed: store.shareCsvExport,
                        child:
                            const Text('CSV', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () async {
                        await store.resetDemo();
                        _msg('Data contoh dimuat');
                      },
                      child: const Text('Muat data contoh',
                          style: TextStyle(fontSize: 12)),
                    ),
                    TextButton(
                      onPressed: () async {
                        await store.clearAllTx();
                        _msg('Riwayat dikosongkan');
                      },
                      child: const Text('Kosongkan data',
                          style: TextStyle(
                              fontSize: 12, color: GoRichColors.negLight)),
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
