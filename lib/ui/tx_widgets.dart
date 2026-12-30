import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../app/store.dart';
import '../app/theme.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../core/nlp/chat_parser.dart';

Color txTypeColor(int t, bool dark) => switch (t) {
      -1 => dark ? GoRichColors.negDark : GoRichColors.negLight,
      1 => dark ? GoRichColors.posDark : GoRichColors.posLight,
      0 => dark ? GoRichColors.trfDark : GoRichColors.trfLight,
      2 => dark ? const Color(0xFF4FD6C3) : const Color(0xFF0B7A6B),
      _ => dark ? const Color(0xFFF6C065) : const Color(0xFFA86200),
    };

class HeroCard extends StatelessWidget {
  final Widget child;
  const HeroCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [GoRichColors.emeraldDeep, Color(0xFF08775B)],
        ),
      ),
      child: child,
    );
  }
}

class MiniBadge extends StatelessWidget {
  final String text;
  final Color? bg;
  final Color? fg;
  const MiniBadge(this.text, {super.key, this.bg, this.fg});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg ?? (dark ? const Color(0xFF17342C) : const Color(0xFFEEF3EE)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class TxCard extends StatelessWidget {
  final TxItem tx;
  final GoRichStore store;
  final bool isChat;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const TxCard({
    super.key,
    required this.tx,
    required this.store,
    this.isChat = false,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mine = tx.person == store.activePerson;
    final goalMatches = (tx.txType == 2 || tx.txType == 3)
        ? store.goals.where((g) => g.id == tx.goalId)
        : const Iterable<GoalItem>.empty();
    final goal = goalMatches.isEmpty ? null : goalMatches.first;
    final whoTitle =
        '${store.profile.nameOf(tx.person)}${tx.txType == 0 ? ' → ${store.profile.nameOf(1 - tx.person)}' : ''}${goal != null ? ' · ${goal.title}' : ''}';
    final canEdit = !isChat || mine;

    final cardColor = isChat && mine
        ? (dark ? const Color(0xFF163D31) : const Color(0xFFDDF3DF))
        : Theme.of(context).cardTheme.color;

    return Align(
      alignment: isChat
          ? (mine ? Alignment.centerRight : Alignment.centerLeft)
          : Alignment.center,
      child: Container(
        constraints: isChat
            ? BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88)
            : null,
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: isChat
              ? BorderRadius.only(
                  topLeft: Radius.circular(mine ? 18 : 4),
                  topRight: Radius.circular(mine ? 4 : 18),
                  bottomLeft: const Radius.circular(18),
                  bottomRight: const Radius.circular(18),
                )
              : BorderRadius.circular(18),
          border: Border.all(
            color: dark ? const Color(0xFF204037) : const Color(0xFFDFE7E1),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        whoTitle,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: dark
                              ? const Color(0xFF20B58A)
                              : GoRichColors.emeraldBright,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(tx.description,
                          style: const TextStyle(fontSize: 14.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${typePrefix(tx.txType)}${rp(tx.amount)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: txTypeColor(tx.txType, dark),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MiniBadge(typeLabel(tx.txType)),
                if (tx.txType == -1 || tx.txType == 1) MiniBadge(tx.category),
                if (tx.txType == -1)
                  MiniBadge(tx.scope == 'pribadi' ? 'Pribadi' : 'Bersama'),
                MiniBadge(tx.walletName),
                if (tx.isUnsynced)
                  MiniBadge(
                    '🟡 Lokal',
                    bg: dark
                        ? const Color(0xFF2B2411)
                        : const Color(0xFFFFF8E1),
                    fg: dark
                        ? const Color(0xFFF7D98B)
                        : const Color(0xFF664800),
                  ),
                Text(
                  fmtDateId(tx.txDate),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ],
            ),
            if (canEdit) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    child: const Text('Edit'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    onPressed: onDelete,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    child: const Text('Hapus'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showTxEditorDialog(
  BuildContext context,
  GoRichStore store, {
  TxItem? existing,
  ParsedDraft? draft,
  int? presetType,
  String? presetGoalId,
}) async {
  var person = existing?.person ?? store.activePerson;
  var txType = existing?.txType ?? draft?.txType ?? presetType ?? -1;
  var descCtrl = TextEditingController(
    text: existing?.description ??
        draft?.description ??
        (presetType == 2
            ? 'Nabung impian'
            : presetType == 3
                ? 'Tarik tabungan'
                : ''),
  );
  var amtCtrl = TextEditingController(
    text: existing != null
        ? '${existing.amount}'
        : (draft != null ? '${draft.amount}' : ''),
  );
  var txDate = existing?.txDate ?? draft?.txDate ?? todayIso();
  var scope = existing?.scope ?? draft?.scope ?? 'bersama';
  var wallet = existing?.walletName ??
      draft?.walletName ??
      (store.walletNames.isNotEmpty ? store.walletNames.first : 'Bank');
  var goalId = existing?.goalId ??
      draft?.goalId ??
      presetGoalId ??
      (store.goals.isNotEmpty ? store.goals.first.id : null);
  var cat = existing?.category ??
      draft?.category ??
      (txType == 1 ? 'Gaji' : 'Lainnya');
  String? warn;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final cats = txType == 1 ? kIncCategories : kExpCategories;
        if (!cats.contains(cat) && (txType == -1 || txType == 1)) {
          cat = ChatParser.detectCategory(descCtrl.text, txType);
        }
        final amtVal = int.tryParse(amtCtrl.text.trim()) ?? 0;

        return AlertDialog(
          title: Text(
              existing == null ? 'Konfirmasi catatan' : 'Edit catatan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                              value: 0, child: Text(store.profile.name0)),
                          DropdownMenuItem(
                              value: 1, child: Text(store.profile.name1)),
                        ],
                        onChanged: (v) => setState(() => person = v ?? 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: txType,
                        decoration: const InputDecoration(labelText: 'Jenis'),
                        items: [
                          const DropdownMenuItem(
                              value: -1, child: Text('Pengeluaran')),
                          const DropdownMenuItem(
                              value: 1, child: Text('Pemasukan')),
                          DropdownMenuItem(
                              value: 0,
                              child: Text(
                                  'Transfer → ${store.profile.nameOf(1 - person)}')),
                          const DropdownMenuItem(
                              value: 2, child: Text('Tabungan')),
                          const DropdownMenuItem(
                              value: 3, child: Text('Tarik Tabungan')),
                        ],
                        onChanged: (v) => setState(() => txType = v ?? -1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Keterangan'),
                  maxLength: 100,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: amtCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'Nominal (Rp)',
                          helperText: amtVal > 0 ? rp(amtVal) : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                DateTime.tryParse(txDate) ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setState(() => txDate = isoDate(picked));
                          }
                        },
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(fmtDateId(txDate)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (txType == -1 || txType == 1)
                  DropdownButtonFormField<String>(
                    value: cats.contains(cat) ? cat : cats.last,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: cats
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => setState(() => cat = v ?? cats.last),
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: store.walletNames.contains(wallet)
                      ? wallet
                      : store.walletNames.first,
                  decoration:
                      const InputDecoration(labelText: 'Dompet / Sumber'),
                  items: store.walletNames
                      .map((w) => DropdownMenuItem(value: w, child: Text(w)))
                      .toList(),
                  onChanged: (v) =>
                      setState(() => wallet = v ?? store.walletNames.first),
                ),
                if (txType == -1) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: scope,
                    decoration:
                        const InputDecoration(labelText: 'Kepemilikan'),
                    items: const [
                      DropdownMenuItem(
                          value: 'bersama', child: Text('Bersama')),
                      DropdownMenuItem(
                          value: 'pribadi', child: Text('Pribadi')),
                    ],
                    onChanged: (v) => setState(() => scope = v ?? 'bersama'),
                  ),
                ],
                if (txType == 2 || txType == 3) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value:
                        store.goals.any((g) => g.id == goalId) ? goalId : null,
                    decoration:
                        const InputDecoration(labelText: 'Target Impian'),
                    items: store.goals
                        .map((g) => DropdownMenuItem(
                              value: g.id,
                              child: Text(
                                  '${g.title} (${rp(store.allTotals.goalSaved[g.id] ?? 0)})'),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => goalId = v),
                  ),
                ],
                if (warn != null) ...[
                  const SizedBox(height: 8),
                  Text(warn!,
                      style: const TextStyle(
                          color: GoRichColors.negLight,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final d = descCtrl.text.trim();
                final n = int.tryParse(amtCtrl.text.trim()) ?? 0;
                if (d.isEmpty || n <= 0) {
                  setState(() => warn = 'Isi keterangan dan nominal positif.');
                  return;
                }
                if (txType == 3 && goalId != null) {
                  var avail = store.allTotals.goalSaved[goalId] ?? 0;
                  if (existing != null && existing.goalId == goalId) {
                    if (existing.txType == 3) avail += existing.amount;
                    if (existing.txType == 2) avail -= existing.amount;
                  }
                  if (n > avail) {
                    setState(() => warn =
                        'Saldo impian hanya ${rp(avail < 0 ? 0 : avail)}. Tidak cukup ditarik.');
                    return;
                  }
                }
                final now = DateTime.now().millisecondsSinceEpoch;
                final item = TxItem(
                  id: existing?.id ?? const Uuid().v4(),
                  deviceId: existing?.deviceId ?? store.profile.deviceId,
                  person: person,
                  txType: txType,
                  amount: n,
                  description: d,
                  txDate: txDate,
                  category: (txType == -1 || txType == 1)
                      ? cat
                      : (txType == 0 ? 'Transfer' : 'Tabungan'),
                  scope: txType == -1 ? scope : 'bersama',
                  walletName: wallet,
                  goalId: (txType == 2 || txType == 3) ? goalId : null,
                  recId: existing?.recId,
                  createdAt: existing?.createdAt ?? now,
                  updatedAt: now,
                );
                await store.saveTransaction(item);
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
