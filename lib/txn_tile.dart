import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'db/app_database.dart';
import 'main.dart' show money;

class TxnTile extends StatelessWidget {
  const TxnTile(this.t, this.db, this.onChanged, {super.key});

  final Map<String, Object?> t;
  final AppDatabase db;
  final Future<void> Function() onChanged;

  Future<void> done(
      BuildContext sheet, Future<void> Function() change) async {
    await change();
    if (sheet.mounted) Navigator.pop(sheet);
    await onChanged();
  }

  Future<void> setCategory(Object? id) async {
    await db.db.update('transactions', {'category_id': id},
        where: 'id = ?', whereArgs: [t['id']]);
  }

  Future<void> newCategory(String name) async {
    await db.db.insert('categories', {'name': name},
        conflictAlgorithm: ConflictAlgorithm.ignore);
    final row = await db.db
        .query('categories', where: 'name = ?', whereArgs: [name]);
    await setCategory(row.first['id']);
  }

  Future<void> setTransfer(String status) async {
    await db.db.update('transfers', {'status': status},
        where: 'id = ?', whereArgs: [t['transfer_id']]);
  }

  Future<void> toggleOwn() async {
    await db.db.update('transactions',
        {'manual_transfer': t['manual_transfer'] == 1 ? 0 : 1},
        where: 'id = ?', whereArgs: [t['id']]);
  }

  Future<void> edit(BuildContext context) async {
    final categories = await db.db.query('categories', orderBy: 'name');
    if (!context.mounted) return;
    final status = t['transfer_status'];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.viewInsetsOf(sheet).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${t['provider']} ${t['number']} · ref ${t['reference']}\n'
                '${DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int)}'),
                Wrap(spacing: 8, children: [
                  for (final c in categories)
                ChoiceChip(
                  label: Text('${c['name']}'),
                  selected: c['id'] == t['category_id'],
                  onSelected: (_) =>
                      done(sheet, () => setCategory(c['id'])),
                ),
            ]),
            TextField(
              decoration: const InputDecoration(
                  hintText: 'New category, then press Enter'),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) {
                  done(sheet, () => newCategory(v.trim()));
                }
              },
            ),
            if (status == 'suggested')
              TextButton(
                  onPressed: () =>
                      done(sheet, () => setTransfer('confirmed')),
                  child: const Text('Yes, it is a transfer')),
            if (status != null)
              TextButton(
                  onPressed: () =>
                      done(sheet, () => setTransfer('rejected')),
                  child: const Text('Not a transfer'))
            else
              TextButton(
                  onPressed: () => done(sheet, toggleOwn),
                  child: Text(t['manual_transfer'] == 1
                      ? 'Unmark my own money'
                      : 'Mark as my own money')),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final incoming = t['direction'] == 'incoming';
    final status = t['transfer_status'];
    final transfer = status == 'confirmed' || t['manual_transfer'] == 1;
    final label = transfer
        ? 'Transfer'
        : status == 'suggested'
            ? 'Transfer?'
            : '${t['category'] ?? 'Add category'}';
    final time =
        DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int);
    final fee = t['fee_cents'] as int;
    final color = transfer
        ? Theme.of(context).colorScheme.onSurface
        : incoming
            ? const Color(0xFF2BB58A)
            : const Color(0xFFE5484D);
    return ListTile(
      leading: CircleAvatar(
        child: Icon(
          transfer
              ? Icons.swap_horiz
              : incoming
                  ? Icons.south_west
                  : Icons.north_east,
          color: color,
        ),
      ),
      title: Text('${t['counterparty'] ?? t['provider']}',
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${time.day}/${time.month}/${time.year} · $label'
          '${fee > 0 ? '\nFee ${money(fee)}' : ''}'),
      trailing: Text('${incoming ? '+' : '-'}${money(t['amount_cents'])}',
          style: TextStyle(
              fontSize: 16, fontWeight: FontWeight.bold, color: color)),
      onTap: () => edit(context),
    );
  }
}