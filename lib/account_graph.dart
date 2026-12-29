import 'package:flutter/material.dart';

import 'main.dart' show money;
import 'summary.dart' show isTransfer;

class AccountGraph extends StatelessWidget {
  const AccountGraph(this.txns, this.from, this.to, {super.key});

  final List<Map<String, Object?>> txns;
  final DateTime from, to;

  @override
  Widget build(BuildContext context) {
    final totals = <String, List<int>>{};
    for (final t in txns) {
      final time =
          DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int);
      if (time.isBefore(from) || !time.isBefore(to)) continue;
      final v = totals.putIfAbsent(
          '${t['provider']} ${t['number']}', () => [0, 0, 0]);
      final amount = t['amount_cents'] as int;
      v[1] += t['fee_cents'] as int;
      if (isTransfer(t)) {
        v[2] += amount;
      } else {
        v[t['direction'] == 'incoming' ? 0 : 1] += amount;
      }
    }
    var max = 1;
    for (final v in totals.values) {
      for (final n in v) {
        if (n > max) max = n;
      }
    }
    const names = ['Income', 'Expenses', 'Transfers'];
    const colors = [Color(0xFF2BB58A), Color(0xFFE56B6F), Color(0xFF5B8DEF)];
    return Column(children: [
      for (final e in totals.entries)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.key,
                      style: Theme.of(context).textTheme.titleMedium),
                  for (var i = 0; i < 3; i++) ...[
                    const SizedBox(height: 8),
                    Text('${names[i]}  ETB ${money(e.value[i])}'),
                    LinearProgressIndicator(
                        value: e.value[i] / max,
                        color: colors[i],
                        minHeight: 8),
                  ],
                ]),
          ),
        ),
    ]);
  }
}