import 'package:flutter/material.dart';

import 'db/app_database.dart';
import 'txn_tile.dart';

typedef Row_ = Map<String, Object?>;

/// Stable merge sort, O(n log n).
List<Row_> mergeSort(List<Row_> list, int Function(Row_, Row_) compare) {
  if (list.length < 2) return list;
  final middle = list.length ~/ 2;
  final a = mergeSort(list.sublist(0, middle), compare);
  final b = mergeSort(list.sublist(middle), compare);
  var i = 0, j = 0;
  return [
    for (var k = 0; k < list.length; k++)
      j >= b.length || (i < a.length && compare(a[i], b[j]) <= 0)
          ? a[i++]
          : b[j++],
  ];
}

class TransactionsView extends StatefulWidget {
  const TransactionsView(this.txns, this.db, this.onChanged, {super.key});

  final List<Row_> txns;
  final AppDatabase db;
  final Future<void> Function() onChanged;

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  String query = '', order = 'Newest';

  int compare(Row_ a, Row_ b) {
    final key = order == 'Newest' || order == 'Oldest'
        ? 'occurred_at'
        : 'amount_cents';
    final up = order == 'Oldest' || order == 'Smallest';
    final result = (a[key] as int).compareTo(b[key] as int);
    return up ? result : -result;
  }

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase();
    // Linear search: text can match anywhere, so binary search won't work.
    final found = widget.txns.where((t) =>
        '${t['counterparty']} ${t['category']} ${t['provider']} '
                '${(t['amount_cents'] as int) / 100}'
            .toLowerCase()
            .contains(q));
    final rows = mergeSort(found.toList(), compare);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'Search'),
              onChanged: (v) => setState(() => query = v),
            ),
          ),
          const SizedBox(width: 12),
          DropdownButton<String>(
            value: order,
            items: [
              for (final o in ['Newest', 'Oldest', 'Largest', 'Smallest'])
                DropdownMenuItem(value: o, child: Text(o)),
            ],
            onChanged: (v) => setState(() => order = v!),
          ),
        ]),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: rows.length,
          itemBuilder: (context, i) =>
              TxnTile(rows[i], widget.db, widget.onChanged),
        ),
      ),
    ]);
  }
}