import 'package:flutter/material.dart';
import '../../app/store.dart';
import '../../app/theme.dart';
import '../../core/formatters.dart';
import '../../core/models.dart';
import '../tx_widgets.dart';

class ChatTab extends StatefulWidget {
  final GoRichStore store;
  const ChatTab({super.key, required this.store});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  static const _chips = [
    'Kalau beli AC 3jt aman?',
    'Kalau cicil 1jt per bulan?',
    'Aman belanja hari ini',
    'Saldo kita',
    'Kopi 2 gelas 45rb',
    'Belanja 150rb',
    'Nabung 250rb',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _ctrl.clear();
    final draft = await widget.store.handleChatInput(trimmed);
    if (draft != null && mounted) {
      await showTxEditorDialog(context, widget.store, draft: draft);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final dark = Theme.of(context).brightness == Brightness.dark;

    // Combine transactions and chat notes chronologically
    final timeline = <({bool isTx, String date, int ts, Object data})>[
      ...store.rows.map(
          (r) => (isTx: true, date: r.txDate, ts: r.createdAt, data: r as Object)),
      ...store.chatNotes.map(
          (c) => (isTx: false, date: c.txDate, ts: c.createdAt, data: c as Object)),
    ]..sort((a, b) {
        final dc = a.date.compareTo(b.date);
        return dc != 0 ? dc : a.ts.compareTo(b.ts);
      });

    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            children: [
              // Welcome bubble
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF142F28)
                      : const Color(0xFFEEF5F2),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GoRich · Asisten Lokal',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: dark
                            ? const Color(0xFF20B58A)
                            : GoRichColors.emerald,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Halo, ${store.profile.nameOf(store.activePerson)}! Catat transaksi seperti “Kopi 2 gelas 50rb”, atau uji keputusan seperti “Kalau beli AC 3jt aman?” dan “Kalau cicil 1jt per bulan?”.',
                    ),
                    if (store.chatNotes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: store.clearChatNotes,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        child: const Text('Bersihkan simulasi & tanya-jawab'),
                      ),
                    ],
                  ],
                ),
              ),
              ...timeline.map((item) {
                if (item.isTx) {
                  final tx = item.data as TxItem;
                  return TxCard(
                    tx: tx,
                    store: store,
                    isChat: true,
                    onEdit: () =>
                        showTxEditorDialog(context, store, existing: tx),
                    onDelete: () => store.deleteTransaction(tx.id),
                  );
                }
                final note = item.data as ChatNote;
                final mine = note.person == store.activePerson;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment:
                          mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: mine
                              ? (dark
                                  ? const Color(0xFF163D31)
                                  : const Color(0xFFDDF3DF))
                              : Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              store.profile.nameOf(note.person),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: dark
                                    ? const Color(0xFF20B58A)
                                    : GoRichColors.emerald,
                              ),
                            ),
                            Text(note.question),
                          ],
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.9),
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: note.isSimulation
                              ? (dark
                                  ? const Color(0xFF2A2514)
                                  : const Color(0xFFFFF8E3))
                              : (dark
                                  ? const Color(0xFF142F28)
                                  : const Color(0xFFEEF5F2)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: note.isSimulation
                                ? (dark
                                    ? const Color(0xFF5C4A1B)
                                    : const Color(0xFFF0D58C))
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              note.isSimulation
                                  ? 'GoRich · Simulasi Keputusan'
                                  : 'GoRich',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: dark
                                    ? const Color(0xFF20B58A)
                                    : GoRichColors.emerald,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(note.answer),
                            const SizedBox(height: 3),
                            Text(
                              fmtDateId(note.txDate),
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: Theme.of(context).hintColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),

        // Quick Chips
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: _chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) => ActionChip(
              label: Text(_chips[i], style: const TextStyle(fontSize: 12)),
              onPressed: () => _send(_chips[i]),
            ),
          ),
        ),

        // Input Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(
            children: [
              IconButton.filledTonal(
                onPressed: () =>
                    showTxEditorDialog(context, store, presetType: -1),
                icon: const Icon(Icons.add),
                tooltip: 'Catat manual',
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _send,
                  decoration: const InputDecoration(
                    hintText: 'Catat transaksi atau simulasi keputusan…',
                  ),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: () => _send(_ctrl.text),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(13),
                  minimumSize: const Size(46, 46),
                ),
                child: const Icon(Icons.send_rounded, size: 19),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
