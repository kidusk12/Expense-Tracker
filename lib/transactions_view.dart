import 'package:flutter/material.dart';

import 'db/app_database.dart';
import 'summary.dart' show isTransfer;
import 'txn_tile.dart';

typedef Txn = Map<String, Object?>;

/// Stable merge sort, O(n log n).
List<Txn> mergeSort(List<Txn> list, int Function(Txn, Txn) compare) {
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

  final List<Txn> txns;
  final AppDatabase db;
  final Future<void> Function() onChanged;

  @override
  State<TransactionsView> createState() => _TransactionsViewState();
}

class _TransactionsViewState extends State<TransactionsView> {
  static const all = 'All accounts';
  String query = '', order = 'Newest', account = all, type = 'All';

  String name(Txn t) => '${t['provider']} ${t['number']}';

  String kind(Txn t) => isTransfer(t)
      ? 'Transfer'
      : t['direction'] == 'incoming'
          ? 'Income'
          : 'Expense';

  int compare(Txn a, Txn b) {
    final key = order == 'Newest' || order == 'Oldest'
        ? 'occurred_at'
        : 'amount_cents';
    final result = (a[key] as int).compareTo(b[key] as int);
    return order == 'Oldest' || order == 'Smallest' ? result : -result;
  }

  Widget pick(
          String value, List<String> options, void Function(String) set) =>
      DropdownButton<String>(
        value: value,
        items: [
          for (final o in options)
            DropdownMenuItem(value: o, child: Text(o)),
        ],
        onChanged: (v) => setState(() => set(v!)),
      );

  @override
  Widget build(BuildContext context) {
    final q = query.toLowerCase();
    final found = widget.txns.where((t) =>
        (account == all || name(t) == account) &&
        (type == 'All' || kind(t) == type) &&
        '${t['counterparty']} ${t['category']} ${name(t)} '
                '${(t['amount_cents'] as int) / 100}'
            .toLowerCase()
            .contains(q));
    final rows = mergeSort(found.toList(), compare);
    final accounts = {all, account, for (final t in widget.txns) name(t)};
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(children: [
          TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: 'Search'),
            onChanged: (v) => setState(() => query = v),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final s in ['All', 'Income', 'Expense', 'Transfer'])
                ButtonSegment(
                    value: s, label: FittedBox(child: Text(s))),
            ],
            selected: {type},
            onSelectionChanged: (v) => setState(() => type = v.first),
          ),
          Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                pick(account, accounts.toList(), (v) => account = v),
                pick(order, ['Newest', 'Oldest', 'Largest', 'Smallest'],
                    (v) => order = v),
              ]),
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