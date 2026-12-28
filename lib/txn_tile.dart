import 'package:flutter/material.dart';

import 'db/app_database.dart';
import 'main.dart' show money;

class TxnTile extends StatelessWidget {
  const TxnTile(this.t, this.db, this.onChanged, {super.key});

  final Map<String, Object?> t;
  final AppDatabase db;
  final Future<void> Function() onChanged;

  Future<void> ask(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Transfer between your accounts?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes')),
        ],
      ),
    );
    if (yes == null) return;
    await db.db.update(
        'transfers', {'status': yes ? 'confirmed' : 'rejected'},
        where: 'id = ?', whereArgs: [t['transfer_id']]);
    await onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final status = t['transfer_status'];
    final label = t['manual_transfer'] == 1
        ? 'Own money (marked)'
        : status == 'confirmed'
            ? 'Transfer'
            : status == 'suggested'
                ? 'Transfer? Tap to confirm'
                : '';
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
      onTap: status == 'suggested' ? () => ask(context) : null,
      onLongPress: () async {
        await db.db.update('transactions',
            {'manual_transfer': t['manual_transfer'] == 1 ? 0 : 1},
            where: 'id = ?', whereArgs: [t['id']]);
        await onChanged();
      },
    );
  }
}