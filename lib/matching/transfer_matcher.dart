import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';

typedef TransferMatch = ({int out, int into, bool sure});

const _names = {
  'CBE': r'commercial bank|ንግድ ባንክ|\(CBE\)',
  'Telebirr': r'telebirr|ቴሌብር',
  'M-Pesa': r'pesa',
  'Dashen': r'dashen',
};

bool _proof(Map<String, Object?> o, Map<String, Object?> i) {
  bool names(Object? text, Object? provider) =>
      RegExp(_names[provider] ?? r'(?!)', caseSensitive: false)
          .hasMatch('$text');
  if (o['provider'] == i['provider']) {
    return '${i['counterparty']}'.contains('(${o['number']})');
  }
  return names(i['counterparty'], o['provider']) ||
      names(o['counterparty'], i['provider']);
}

List<TransferMatch> findTransfers(List<Map<String, Object?>> rows,
    {Set<String> rejected = const {}}) {
  final incoming = <int, List<Map<String, Object?>>>{};
  for (final r in rows.where((r) => r['direction'] == 'incoming')) {
    incoming.putIfAbsent(r['amount_cents'] as int, () => []).add(r);
  }
  final pairs = <({int out, int into, int gap, bool proof})>[];
  for (final o in rows.where((r) => r['direction'] == 'outgoing')) {
    for (final i in incoming[o['amount_cents']] ?? const []) {
      final gap =
          ((o['occurred_at'] as int) - (i['occurred_at'] as int)).abs();
      if (gap > 600000 ||
          o['account_id'] == i['account_id'] ||
          rejected.contains('${o['id']}-${i['id']}')) {
        continue;
      }
      pairs.add((
        out: o['id'] as int,
        into: i['id'] as int,
        gap: gap,
        proof: _proof(o, i),
      ));
    }
  }
  pairs.sort((a, b) =>
      a.proof == b.proof ? a.gap.compareTo(b.gap) : (a.proof ? -1 : 1));
  final used = <int>{};
  final result = <TransferMatch>[];
  for (final p in pairs) {
    if (used.contains(p.out) || used.contains(p.into)) continue;
    used.addAll([p.out, p.into]);
    final only = pairs.where((x) => x.out == p.out).length == 1 &&
        pairs.where((x) => x.into == p.into).length == 1;
    result.add((out: p.out, into: p.into, sure: p.proof && only));
  }
  return result;
}

Future<void> matchTransfers(AppDatabase db) async {
  await db.db.delete('transfers', where: "status = 'suggested'");
  final rows = await db.db.rawQuery('''
    SELECT t.*, a.provider, a.number FROM transactions t
    JOIN accounts a ON a.id = t.account_id
      WHERE t.manual_transfer = 0 AND a.number NOT IN ('2669', '7888') AND t.id NOT IN (
      SELECT out_txn_id FROM transfers WHERE status = 'confirmed'
      UNION SELECT in_txn_id FROM transfers WHERE status = 'confirmed')
  ''');
  final old = await db.db.query('transfers', where: "status = 'rejected'");
  final batch = db.db.batch();
  for (final m in findTransfers(rows, rejected: {
    for (final r in old) '${r['out_txn_id']}-${r['in_txn_id']}'
  })) {
    batch.insert(
        'transfers',
        {
          'out_txn_id': m.out,
          'in_txn_id': m.into,
          'status': m.sure ? 'confirmed' : 'suggested',
        },
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }
  await batch.commit(noResult: true);
}