import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/store.dart';
import '../app/theme.dart';
import '../core/formatters.dart';

Future<void> showJoinRoomDialog(BuildContext context, GoRichStore store) async {
  final codeCtrl = TextEditingController();
  var role = 1;
  var clearLocal = false;
  String? err;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Masukkan kode pasangan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                  'Bersihkan data contoh di HP ini agar tidak dobel',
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
                        'Terhubung ke ruang ${store.profile.roomId}! Auto-sync Wi-Fi aktif.'),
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
  var showFallback = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) => StatefulBuilder(
        builder: (ctx, setState) {
          final pend = store.pendingCount;
          final online = store.isPeerOnline;
          final joinCode = store.profile.joinCode;

          return Padding(
            padding: EdgeInsets.fromLTRB(
                18, 4, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Ringkas
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              online
                                  ? '🟢 Terhubung di Wi-Fi (Auto-Sync Aktif)'
                                  : (pend > 0
                                      ? '🟡 Menunggu sinkronisasi pasangan'
                                      : '🟢 Tersinkron pukul ${fmtTimeHm(store.profile.lastSyncAt)}'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15.5),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              pend > 0
                                  ? '$pend transaksi lokal baru (${rp(store.pendingExpenseTotal)}) · otomatis update saat 1 Wi-Fi.'
                                  : 'Selama kedua HP di Wi-Fi / Hotspot yang sama & GoRich terbuka, data otomatis selalu update.',
                              style: TextStyle(
                                  fontSize: 12, color: Theme.of(ctx).hintColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Tombol Utama: Sinkronkan Sekarang
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: store.syncingNow
                          ? null
                          : () async {
                              try {
                                final n = await store.syncNowOverWifi();
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(
                                            'Sinkronisasi Wi-Fi selesai ($n data terbaru)')),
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
                      icon: store.syncingNow
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.sync, size: 19),
                      label: Text(store.syncingNow
                          ? 'Menyinkronkan…'
                          : 'Sinkronkan Sekarang'),
                    ),
                  ),

                  const SizedBox(height: 16),
                  Center(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => showFallback = !showFallback),
                      child: Text(
                        showFallback
                            ? 'Sembunyikan kode dan opsi berbagi'
                            : 'Hubungkan HP dengan kode rahasia atau kirim file',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),

                  if (showFallback) ...[
                    const Text(
                        'Bagikan kode hanya kepada pasangan melalui saluran pribadi. Kode tetap berlaku selama ruang ini digunakan.'),
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            'Kode: $joinCode',
                            style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w700,
                                fontSize: 13),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Salin',
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: joinCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Kode disalin')));
                          },
                          icon: const Icon(Icons.copy, size: 17),
                        ),
                        TextButton(
                          onPressed: () => showJoinRoomDialog(context, store),
                          child: const Text('Input kode'),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: store.shareEncryptedDeltaFile,
                            icon: const Icon(Icons.send_outlined, size: 16),
                            label: const Text('Kirim WA',
                                style: TextStyle(fontSize: 12.5)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              try {
                                final n =
                                    await store.importEncryptedDeltaFile();
                                if (n != null && ctx.mounted) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content:
                                            Text('$n data pasangan digabung')),
                                  );
                                }
                              } catch (_) {
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                          'Gagal membuka paket. Pastikan kedua HP memakai ruang yang sama.'),
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.download_outlined, size: 16),
                            label: const Text('Gabung WA',
                                style: TextStyle(fontSize: 12.5)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (store.lanSync.hostIp != null &&
                        store.lanSync.hostPort != null)
                      Text(
                        'IP HP ini: ${store.lanSync.hostIp} · Port: ${store.lanSync.hostPort}',
                        style: TextStyle(
                            fontSize: 11.5, color: Theme.of(ctx).hintColor),
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: ipCtrl,
                            decoration: const InputDecoration(
                                isDense: true, hintText: 'IP Pasangan'),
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
                        OutlinedButton(
                          onPressed: () async {
                            final ip = ipCtrl.text.trim();
                            final port =
                                int.tryParse(portCtrl.text.trim()) ?? 0;
                            if (ip.isEmpty || port <= 0) return;
                            try {
                              final n = await store.syncOverLanManual(ip, port);
                              if (ctx.mounted) {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text(
                                          'Sinkronisasi manual sukses ($n data)')),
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
                          child: const Text('Sync'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
