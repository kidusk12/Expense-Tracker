import 'dart:math';

import 'package:flutter/material.dart';

import 'main.dart' show money;
import 'account_graph.dart';

typedef Summary = ({int income, int expenses, Map<String, int> byCategory});

bool isTransfer(Map<String, Object?> t) =>
    t['transfer_status'] == 'confirmed' || t['manual_transfer'] == 1;

Summary summarize(
    List<Map<String, Object?>> rows, DateTime from, DateTime to) {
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
    if (time.isBefore(from) || !time.isBefore(to)) continue;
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

const _colors = [
  Color(0xFF2BB58A),
  Color(0xFFF2A93B),
  Color(0xFF5B8DEF),
  Color(0xFFE56B6F),
  Color(0xFF9B7EDE),
  Color(0xFF4CC3D9),
];

class SummaryView extends StatefulWidget {
  const SummaryView(this.txns, {super.key});

  final List<Map<String, Object?>> txns;

  @override
  State<SummaryView> createState() => _SummaryViewState();
}

class _SummaryViewState extends State<SummaryView> {
  bool weekly = true;
  int back = 0;

  (DateTime, DateTime) get range {
    final n = DateTime.now();
    if (!weekly) {
      return (
        DateTime(n.year, n.month - back),
        DateTime(n.year, n.month - back + 1)
      );
    }
    final monday = n.day - (n.weekday - 1) - back * 7;
    return (
      DateTime(n.year, n.month, monday),
      DateTime(n.year, n.month, monday + 7)
    );
  }

  @override
  Widget build(BuildContext context) {
    final (from, to) = range;
    final s = summarize(widget.txns, from, to);
    final list = s.byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final c = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final last = DateTime(to.year, to.month, to.day - 1);
    final net = s.income - s.expenses;
    return ListView(padding: const EdgeInsets.all(12), children: [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: true, label: Text('Week')),
          ButtonSegment(value: false, label: Text('Month')),
        ],
        selected: {weekly},
        onSelectionChanged: (v) => setState(() {
          weekly = v.first;
          back = 0;
        }),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(
            onPressed: () => setState(() => back++),
            icon: const Icon(Icons.chevron_left)),
        Text(weekly
            ? '${from.day}/${from.month} – ${last.day}/${last.month}'
            : '${from.month}/${from.year}'),
        IconButton(
            onPressed: back == 0 ? null : () => setState(() => back--),
            icon: const Icon(Icons.chevron_right)),
      ]),
      Card(
        color: c.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Spent'),
            Text('ETB ${money(s.expenses)}', style: text.displaySmall),
            const SizedBox(height: 12),
            Text('Income  ETB ${money(s.income)}'),
            Text('Net  ${net < 0 ? '-' : '+'}ETB ${money(net.abs())}'),
          ]),
        ),
      ),
      if (s.expenses > 0)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: CustomPaint(
              size: const Size.square(180),
              painter: _Donut([for (final e in list) e.value / s.expenses]),
            ),
          ),
        ),
      for (var i = 0; i < list.length; i++)
        ListTile(
          leading: CircleAvatar(
              radius: 8, backgroundColor: _colors[i % _colors.length]),
          title: Text(list[i].key),
          trailing: Text('ETB ${money(list[i].value)}'),
        ),
        AccountGraph(widget.txns, from, to),
    ]);
  }
}

class _Donut extends CustomPainter {
  _Donut(this.parts);

  final List<double> parts;

  @override
  void paint(Canvas canvas, Size size) {
    var start = -pi / 2;
    for (var i = 0; i < parts.length; i++) {
      final sweep = parts[i] * 2 * pi;
      canvas.drawArc(
          Offset.zero & size,
          start,
          sweep,
          false,
          Paint()
            ..color = _colors[i % _colors.length]
            ..style = PaintingStyle.stroke
            ..strokeWidth = 30);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_Donut old) => true;
}