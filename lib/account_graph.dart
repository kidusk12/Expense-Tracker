import 'package:flutter/material.dart';

import 'main.dart' show money;
import 'summary.dart' show summarize;

class AccountGraph extends StatelessWidget {
  const AccountGraph(
      this.txns, this.from, this.to, this.limits, this.colorFor,
      {super.key});

  final List<Map<String, Object?>> txns;
  final DateTime from, to;
  final Map<String, int> limits;
  final Color Function(String) colorFor;

  @override
  Widget build(BuildContext context) {
    final accounts = <String, List<Map<String, Object?>>>{};
    for (final t in txns) {
      accounts
          .putIfAbsent('${t['provider']} ${t['number']}', () => [])
          .add(t);
    }
    final cards = <Widget>[];
    for (final a in accounts.entries) {
      final s = summarize(a.value, from, to);
      if (s.expenses == 0) continue;
      cards.add(Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.key, style: Theme.of(context).textTheme.titleMedium),
            for (final e in s.byCategory.entries) ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text(e.key)),
                Text(limits[e.key] == null
                    ? money(e.value)
                    : '${money(e.value)} / ${money(limits[e.key])}'),
              ]),
              const SizedBox(height: 4),
              LinearProgressIndicator(
                value: (e.value / (limits[e.key] ?? s.expenses))
                    .clamp(0.0, 1.0),
                color: colorFor(e.key),
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
              ),
            ],
          ]),
        ),
      ));
    }
    return Column(children: cards);
  }
}