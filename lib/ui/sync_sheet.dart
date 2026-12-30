import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app/store.dart';
import '../app/theme.dart';
import '../core/formatters.dart';
import '../core/sync/lan_sync.dart';

Future<void> showJoinRoomDialog(
    BuildContext context, GoRichStore store) async {
  final codeCtrl = TextEditingController();
  var role = 1;
  var clearLocal = true;
  String? err;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Masukkan Kode dari WA'),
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

Future<void> _showConfirmFoundInvite(
  BuildContext context,
  GoRichStore store,
  DiscoveredInvite invite,
) async {
  var role = 1; // Default Ibu untuk HP ke-2
  var clearLocal = true;
  var connecting = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('HP Pasangan Ditemukan!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ruang ${invite.name0} & ${invite.name1} (${invite.roomId})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: role,
              decoration: const InputDecoration(labelText: 'HP ini milik'),
              items: [
                DropdownMenuItem(value: 0, child: Text(invite.name0)),
                DropdownMenuItem(value: 1, child: Text(invite.name1)),
              ],
              onChanged: (v) => setState(() => role = v ?? 1),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: clearLocal,
              onChanged: (v) => setState(() => clearLocal = v ?? true),
              title: const Text(
                'Ganti data contoh di HP ini dengan data pasangan',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: connecting ? null : () => Navigator.pop(ctx),
              child: const Text('Batal')),
          FilledButton(
            onPressed: connecting
                ? null
                : () async {
                    setState(() => connecting = true);
                    try {
                      final n = await store.acceptDiscoveredInvite(
                        invite: invite,
                        role: role,
                        clearLocalData: clearLocal,
                      );
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Terhubung & tersinkron ($n data)! Auto-sync Wi-Fi aktif.'),
                          ),
                        );
                      }
                    } catch (e) {
                      setState(() => connecting = false);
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
            child: Text(connecting ? 'Menghubungkan…' : 'Hubungkan & Sinkron'),
          ),
        ],
      ),
    ),
  );
}

Future<void> showSyncSheet(BuildContext context, GoRichStore store) async {
  final ipCtrl = TextEditingController();
  final portCtrl = TextEditingController();
  var searchingInvite = false;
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
          final inviting = store.isInviting;
          final joinCode = store.profile.joinCode;
          final dark = Theme.of(ctx).brightness == Brightness.dark;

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
                                  fontSize: 12,
                                  color: Theme.of(ctx).hintColor),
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
                  // Hubungkan 2 HP (1 Klik Tanpa Ketik!)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF17342C)
                          : const Color(0xFFEEF3EE),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Hubungkan 2 HP Pertama Kali (Cukup 1×)',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Di Wi-Fi / Hotspot yang sama: tekan Undang di HP 1, lalu tekan Cari di HP 2. Tanpa ketik kode.',
                          style: TextStyle(
                              fontSize: 11.5, color: Theme.of(ctx).hintColor),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: store.toggleOneClickInvite,
                                icon: Icon(
                                  inviting
                                      ? Icons.stop_circle_outlined
                                      : Icons.wifi_tethering,
                                  size: 17,
                                ),
                                label: Text(
                                  inviting ? 'Batal Undang' : 'Undang (HP 1)',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: searchingInvite
                                    ? null
                                    : () async {
                                        setState(() => searchingInvite = true);
                                        final inv =
                                            await store.findPartnerInvite();
                                        setState(() => searchingInvite = false);
                                        if (inv == null) {
                                          if (ctx.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                    'HP 1 belum ditemukan. Pastikan HP 1 sudah klik "Undang (HP 1)" di Wi-Fi yang sama.'),
                                              ),
                                            );
                                          }
                                          return;
                                        }
                                        if (ctx.mounted) {
                                          Navigator.pop(ctx);
                                          await _showConfirmFoundInvite(
                                              context, store, inv);
                                        }
                                      },
                                icon: searchingInvite
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white),
                                      )
                                    : const Icon(Icons.link, size: 17),
                                label: Text(
                                  searchingInvite
                                      ? 'Mencari…'
                                      : 'Cari (HP 2)',
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (inviting)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              '📡 Menunggu HP pasangan menekan "Cari (HP 2)" di Wi-Fi yang sama…',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: GoRichColors.emeraldBright),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Opsi Cadangan (Beda Wi-Fi / WhatsApp / Kode Manual)
                  Center(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => showFallback = !showFallback),
                      child: Text(
                        showFallback
                            ? 'Sembunyikan opsi jarak jauh / manual'
                            : 'Beda Wi-Fi atau sedang jauh? Pakai WA / Manual',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),

                  if (showFallback) ...[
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
                            final port = int.tryParse(portCtrl.text.trim()) ?? 0;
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
