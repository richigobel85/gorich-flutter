import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../app/store.dart';
import '../app/theme.dart';
import '../core/formatters.dart';

Future<void> showJoinRoomDialog(
    BuildContext context, GoRichStore store) async {
  final codeCtrl = TextEditingController();
  var role = 1; // default Ibu untuk HP kedua
  var clearLocal = true;
  String? err;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Gabung Ruang Pasangan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan Kode Gabung dari HP pertama agar kedua HP memakai kunci enkripsi yang sama.',
                style: TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Kode Gabung',
                  hintText: 'GR-482910-4829',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: role,
                decoration: const InputDecoration(labelText: 'HP ini milik'),
                items: [
                  DropdownMenuItem(value: 0, child: Text(store.profile.name0)),
                  DropdownMenuItem(value: 1, child: Text(store.profile.name1)),
                ],
                onChanged: (v) => setState(() => role = v ?? 1),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: clearLocal,
                onChanged: (v) => setState(() => clearLocal = v ?? true),
                title: const Text(
                  'Bersihkan data contoh di HP ini agar tidak dobel saat sinkron',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              if (err != null)
                Text(err!,
                    style: const TextStyle(
                        color: GoRichColors.negLight, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final res = await store.joinPartnerRoom(
                rawCode: codeCtrl.text,
                role: role,
                clearLocalData: clearLocal,
              );
              if (res != null) {
                setState(() => err = res);
                return;
              }
              if (ctx.mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'Terhubung ke ruang ${store.profile.roomId}! Sekarang silakan sinkronkan.'),
                  ),
                );
              }
            },
            child: const Text('Gabung'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showSyncSheet(BuildContext context, GoRichStore store) async {
  final ipCtrl = TextEditingController();
  final portCtrl = TextEditingController();
  var searching = false;
  var showManualIp = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final pend = store.pendingCount;
        final host = store.lanHostInfo;
        final joinCode = store.profile.joinCode;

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
                const SizedBox(height: 6),
                Text(
                    'Terakhir sinkron pukul ${fmtTimeHm(store.profile.lastSyncAt)} · $pend transaksi lokal baru (${rp(store.pendingExpenseTotal)})',
                    style: TextStyle(
                        fontSize: 12.5, color: Theme.of(ctx).hintColor)),
                const SizedBox(height: 14),

                // LANGKAH 1: PAIRING KODE RUANG (WAJIB SAMA DI 2 HP)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).brightness == Brightness.dark
                        ? const Color(0xFF17342C)
                        : const Color(0xFFEEF3EE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Langkah 1 · Pastikan Kode Ruang Sama (cukup 1×)',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              joinCode,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Salin kode',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: joinCode));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Kode Gabung disalin')),
                              );
                            },
                            icon: const Icon(Icons.copy, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Bagikan kode ke WA',
                            onPressed: () {
                              Share.share(
                                  'Kode Gabung GoRich kita: $joinCode\nBuka GoRich → Sinkronkan → Gabung Ruang Pasangan.');
                            },
                            icon: const Icon(Icons.share, size: 18),
                          ),
                        ],
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact),
                          onPressed: () async {
                            await showJoinRoomDialog(context, store);
                            setState(() {});
                          },
                          icon: const Icon(Icons.link, size: 16),
                          label: const Text('Gabung Ruang Pasangan (HP ke-2)'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
                // LANGKAH 2A: WI-FI / HOTSPOT OTOMATIS
                const Text(
                  'Langkah 2 · Sinkronisasi Wi-Fi / Hotspot (1 Jaringan)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await store.toggleLanHost();
                          setState(() {});
                        },
                        icon: Icon(
                          host != null
                              ? Icons.stop_circle_outlined
                              : Icons.wifi_tethering,
                          size: 17,
                        ),
                        label: Text(
                          host != null ? 'Hentikan' : 'Tunggu (HP 1)',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: searching
                            ? null
                            : () async {
                                setState(() => searching = true);
                                try {
                                  final n =
                                      await store.autoDiscoverAndSyncLan();
                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              'Sinkronisasi Wi-Fi berhasil! ($n data digabung)')),
                                    );
                                  }
                                } catch (e) {
                                  setState(() {
                                    searching = false;
                                    showManualIp = true;
                                  });
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(e
                                              .toString()
                                              .replaceFirst('Exception: ', ''))),
                                    );
                                  }
                                }
                              },
                        icon: searching
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.sync, size: 17),
                        label: Text(
                          searching ? 'Mencari…' : 'Cari & Sinkron (HP 2)',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ],
                ),
                if (host != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '📡 HP ini siap menerima koneksi!\nAlamat cadangan: IP ${host.ip} · Port ${host.port}',
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: GoRichColors.emeraldBright),
                    ),
                  ),

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        setState(() => showManualIp = !showManualIp),
                    child: Text(
                      showManualIp
                          ? 'Sembunyikan IP manual'
                          : 'Masukkan IP & Port manual',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),

                if (showManualIp)
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: ipCtrl,
                          decoration: const InputDecoration(
                              isDense: true, hintText: '192.168.x.x'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: portCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              isDense: true, hintText: 'Port'),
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
                                        'Sinkronisasi manual sukses ($n data digabung)')),
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                    content: Text(e
                                        .toString()
                                        .replaceFirst('Exception: ', ''))),
                              );
                            }
                          }
                        },
                        child: const Text('Hubung'),
                      ),
                    ],
                  ),

                const SizedBox(height: 10),
                // LANGKAH 2B: WHATSAPP (JARAK JAUH / BEDA WI-FI)
                const Text(
                  'Atau Sinkronisasi via WhatsApp (Jika Beda Wi-Fi / Jauh)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: store.shareEncryptedDeltaFile,
                        icon: const Icon(Icons.send_outlined, size: 17),
                        label: const Text('Kirim ke WA'),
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
                                        '$n data pasangan berhasil digabung!')),
                              );
                            }
                          } catch (_) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'Gagal membuka paket. Pastikan kedua HP memakai Kode Gabung yang sama.'),
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.download_outlined, size: 17),
                        label: const Text('Gabung Paket'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
