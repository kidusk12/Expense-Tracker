import 'package:flutter/material.dart';

import 'main.dart' show money;

typedef Summary = ({int income, int expenses, Map<String, int> byCategory});

bool isTransfer(Map<String, Object?> t) =>
    t['transfer_status'] == 'confirmed' || t['manual_transfer'] == 1;

Summary summarize(List<Map<String, Object?>> rows, DateTime month) {
  var income = 0, expenses = 0;
  final byCategory = <String, int>{};
  void spend(String name, int cents) {
    if (cents == 0) return;
    expenses += cents;
    byCategory[name] = (byCategory[name] ?? 0) + cents;
  }

  for (final t in rows) {
    final time =
        DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int);
    if (time.year != month.year || time.month != month.month) continue;
    spend('Fees', t['fee_cents'] as int);
    if (isTransfer(t)) continue;
    final amount = t['amount_cents'] as int;
    if (t['direction'] == 'incoming') {
      income += amount;
    } else {
      spend('${t['category'] ?? 'Uncategorized'}', amount);
    }
  }
  return (income: income, expenses: expenses, byCategory: byCategory);
}

class SummaryView extends StatefulWidget {
  const SummaryView(this.txns, {super.key});

  final List<Map<String, Object?>> txns;

  @override
  State<SummaryView> createState() => _SummaryViewState();
}

class _SummaryViewState extends State<SummaryView> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  void move(int by) =>
      setState(() => month = DateTime(month.year, month.month + by));

  Widget line(String name, int cents) => ListTile(
        title: Text(name),
        trailing: Text('${cents < 0 ? '-' : ''}ETB ${money(cents.abs())}'),
      );

  @override
  Widget build(BuildContext context) {
    final s = summarize(widget.txns, month);
    final categories = s.byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(
            onPressed: () => move(-1), icon: const Icon(Icons.chevron_left)),
        Text('${month.year}-${month.month.toString().padLeft(2, '0')}',
            style: Theme.of(context).textTheme.titleLarge),
        IconButton(
            onPressed: () => move(1), icon: const Icon(Icons.chevron_right)),
      ]),
      line('Income', s.income),
      line('Expenses', s.expenses),
      line('Net', s.income - s.expenses),
      const Divider(),
      for (final c in categories) ...[
        line(c.key, c.value),
        LinearProgressIndicator(value: c.value / s.expenses),
      ],
    ]);
  }
}