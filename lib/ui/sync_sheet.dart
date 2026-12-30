import 'package:flutter/material.dart';
import '../app/store.dart';
import '../core/formatters.dart';

Future<void> showSyncSheet(BuildContext context, GoRichStore store) async {
  final ipCtrl = TextEditingController();
  final portCtrl = TextEditingController();

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final pend = store.pendingCount;
        final host = store.lanHostInfo;

        return Padding(
          padding: EdgeInsets.fromLTRB(
              18, 4, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pend > 0
                      ? '🟡 Menunggu sinkronisasi pasangan'
                      : '🟢 Data keluarga tersinkron',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16.5),
                ),
                const SizedBox(height: 8),
                Text(
                    'Sinkronisasi terakhir pukul ${fmtTimeHm(store.profile.lastSyncAt)}'),
                Text('Transaksi lokal baru sebanyak $pend'),
                Text(
                    'Total pengeluaran lokal baru ${rp(store.pendingExpenseTotal)}'),
                if (pend > 0)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Saldo keluarga masih bersifat sementara.',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                const SizedBox(height: 14),

                // Jalur 1: Sinkronisasi Wi-Fi Lokal (LAN P2P)
                const Text('1. Sinkronisasi Wi-Fi Lokal (Tanpa Server)',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await store.toggleLanHost();
                      setState(() {});
                    },
                    icon: Icon(
                        host != null ? Icons.stop_circle_outlined : Icons.wifi),
                    label: Text(host != null
                        ? 'Hentikan Penerima (${host.ip}:${host.port})'
                        : 'Jadikan HP Ini Penerima Wi-Fi Lokal'),
                  ),
                ),
                if (host != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Masukkan alamat ini di HP pasangan (Wi-Fi yang sama):\nIP: ${host.ip}  ·  Port: ${host.port}',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: ipCtrl,
                        decoration:
                            const InputDecoration(hintText: 'IP HP Pasangan'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: portCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Port'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    FilledButton(
                      onPressed: () async {
                        final ip = ipCtrl.text.trim();
                        final port = int.tryParse(portCtrl.text.trim()) ?? 0;
                        if (ip.isEmpty || port <= 0) return;
                        try {
                          final n = await store.syncOverLan(ip, port);
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text(
                                      'Sinkronisasi Wi-Fi sukses ($n data digabung)')),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Gagal: $e')));
                          }
                        }
                      },
                      child: const Text('Hubung'),
                    ),
                  ],
                ),

                const SizedBox(height: 14),
                // Jalur 2: Paket terenkripsi via WhatsApp
                const Text('2. Paket Delta Terenkripsi via WhatsApp (Jarak Jauh)',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: store.shareEncryptedDeltaFile,
                        icon: const Icon(Icons.share, size: 17),
                        label: const Text('Kirim Paket'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final n = await store.importEncryptedDeltaFile();
                            if (n != null && ctx.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(
                                        '$n data pasangan berhasil digabung')),
                              );
                            }
                          } catch (_) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Paket tidak cocok dengan kunci ruang ini')),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.download, size: 17),
                        label: const Text('Gabung Paket'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                // Simulasi / Tandai sinkron lokal
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () async {
                      final n = await store.markSyncedNow();
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(n > 0
                                  ? '$n catatan ditandai tersinkron'
                                  : 'Semua catatan sudah tersinkron')),
                        );
                      }
                    },
                    child: const Text('Tandai selesai sinkron (mode 1 HP)'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
