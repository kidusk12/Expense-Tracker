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
    final status = t['transfer_status'];
    final label = t['manual_transfer'] == 1
        ? 'Own money'
        : status == 'confirmed'
            ? 'Transfer'
            : status == 'suggested'
                ? 'Transfer?'
                : '${t['category'] ?? 'Add category'}';
    final time =
        DateTime.fromMillisecondsSinceEpoch(t['occurred_at'] as int);
    return ListTile(
      title: Text('${t['direction'] == 'incoming' ? '+' : '-'}'
          '${money(t['amount_cents'])}'),
      subtitle: Text('${t['provider']} ${t['number']} · '
          'fee ${money(t['fee_cents'])}\n'
          '${time.toString().substring(0, 16)}'),
      isThreeLine: true,
      trailing: Text(label),
      onTap: () => edit(context),
    );
  }
}