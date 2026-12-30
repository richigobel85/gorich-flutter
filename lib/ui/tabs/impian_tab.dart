import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/formatters.dart';
import '../../core/models.dart';
import '../tx_widgets.dart';

class ImpianTab extends StatefulWidget {
  final GoRichStore store;
  const ImpianTab({super.key, required this.store});

  @override
  State<ImpianTab> createState() => _ImpianTabState();
}

class _ImpianTabState extends State<ImpianTab> {
  Future<void> _openGoalDialog([GoalItem? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final targetCtrl = TextEditingController(
        text: existing != null ? '${existing.targetAmount}' : '');
    final deadCtrl = TextEditingController(text: existing?.deadlineYm ?? '');
    String? warn;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title:
              Text(existing == null ? 'Goal bersama baru' : 'Edit goal bersama'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                    labelText: 'Nama goal', hintText: 'Mis. DP Rumah'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Target rupiah'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: deadCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tenggat (YYYY-MM, opsional)',
                  hintText: '2027-06',
                ),
              ),
              if (warn != null) ...[
                const SizedBox(height: 8),
                Text(warn!,
                    style: const TextStyle(
                        color: GoRichColors.negLight, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final t = titleCtrl.text.trim();
                final amt = int.tryParse(targetCtrl.text.trim()) ?? 0;
                if (t.isEmpty || amt <= 0) {
                  setState(() => warn = 'Isi nama dan nominal positif.');
                  return;
                }
                final dl = deadCtrl.text.trim();
                final item = GoalItem(
                  id: existing?.id ?? const Uuid().v4(),
                  title: t,
                  targetAmount: amt,
                  deadlineYm: dl.length == 7 ? dl : null,
                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                );
                await widget.store.saveGoal(item);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final all = store.allTotals;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Goals Bersama (${store.goals.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
                Text('Total terkumpul: ${rp(all.saved)}',
                    style: TextStyle(
                        fontSize: 12.5, color: Theme.of(context).hintColor)),
              ],
            ),
            FilledButton.icon(
              onPressed: () => _openGoalDialog(),
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Goal Baru'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...store.goals.map((g) {
          final saved = all.goalSaved[g.id] ?? 0;
          final pct =
              ((saved / (g.targetAmount > 0 ? g.targetAmount : 1)) * 100)
                  .round()
                  .clamp(0, 100);
          final rem = g.targetAmount > saved ? g.targetAmount - saved : 0;
          final reached = saved >= g.targetAmount;
          String est = '';
          if (g.deadlineYm != null && g.deadlineYm!.length == 7 && !reached) {
            final p = g.deadlineYm!.split('-');
            final dy = int.tryParse(p[0]) ?? DateTime.now().year;
            final dm = int.tryParse(p[1]) ?? DateTime.now().month;
            final now = DateTime.now();
            final monthsLeft =
                ((dy - now.year) * 12 + (dm - now.month)).clamp(1, 360);
            est =
                ' · Tenggat ${fmtMonthFull(g.deadlineYm!)} · ±${rp((rem / monthsLeft).ceil())}/bln';
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: HeroCard(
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
                            Text(
                              'GOALS KELUARGA${reached ? ' · 🏆 TERCAPAI' : ''}',
                              style: const TextStyle(
                                color: GoRichColors.gold,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                            Text(
                              g.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      MiniBadge(
                        '$pct%',
                        bg: reached ? GoRichColors.gold : Colors.white24,
                        fg: reached ? const Color(0xFF3A2800) : Colors.white,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${rp(saved)} dari ${rp(g.targetAmount)}',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 9,
                      value: (saved / (g.targetAmount > 0 ? g.targetAmount : 1))
                          .clamp(0.0, 1.0),
                      color: GoRichColors.gold,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${reached ? 'Goal tercapai!' : 'Kurang ${rp(rem)}'}$est',
                    style:
                        const TextStyle(color: Color(0xFFCBEDE2), fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: GoRichColors.emeraldDeep,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          onPressed: () => showTxEditorDialog(context, store,
                              presetType: 2, presetGoalId: g.id),
                          child: const Text('+ Nabung'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          onPressed: saved <= 0
                              ? null
                              : () => showTxEditorDialog(context, store,
                                  presetType: 3, presetGoalId: g.id),
                          child: const Text('Tarik'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: () => _openGoalDialog(g),
                        icon: const Icon(Icons.edit_outlined,
                            color: Colors.white, size: 19),
                      ),
                      if (store.goals.length > 1)
                        IconButton(
                          onPressed: () async {
                            final err = await store.deleteGoal(g.id);
                            if (err != null && context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(err)));
                            }
                          },
                          icon: const Icon(Icons.delete_outline,
                              color: Color(0xFFFFD2CC), size: 19),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
