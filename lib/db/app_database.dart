import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/parsed_txn.dart';

class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static Future<AppDatabase> open({
    String? path,
    DatabaseFactory? factory,
  }) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'expenses.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        singleInstance: dbPath != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _create,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _create(Database db, int version) async {
    const statements = [
      '''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY,
        provider TEXT NOT NULL,
        number TEXT NOT NULL,
        name TEXT,
        UNIQUE (provider, number)
      )''',
      '''
      CREATE TABLE raw_messages (
        id INTEGER PRIMARY KEY,
        sender TEXT NOT NULL,
        body TEXT NOT NULL,
        received_at INTEGER NOT NULL,
        dedupe_key TEXT NOT NULL UNIQUE,
        status TEXT NOT NULL DEFAULT 'pending'
          CHECK (status IN
            ('pending','parsed','needs_review','ignored','duplicate')),
        error TEXT
      )''',
      '''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL UNIQUE
      )''',
      '''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY,
        raw_message_id INTEGER NOT NULL UNIQUE REFERENCES raw_messages(id),
        account_id INTEGER NOT NULL REFERENCES accounts(id),
        direction TEXT NOT NULL CHECK (direction IN ('incoming','outgoing')),
        amount_cents INTEGER NOT NULL CHECK (amount_cents >= 0),
        fee_cents INTEGER NOT NULL DEFAULT 0 CHECK (fee_cents >= 0),
        balance_cents INTEGER,
        reference TEXT,
        counterparty TEXT,
        occurred_at INTEGER NOT NULL,
        category_id INTEGER REFERENCES categories(id),
        manual_transfer INTEGER NOT NULL DEFAULT 0,
        UNIQUE (account_id, reference, direction)
      )''',
      '''
      CREATE TABLE transfers (
        id INTEGER PRIMARY KEY,
        out_txn_id INTEGER NOT NULL
          REFERENCES transactions(id) ON DELETE CASCADE,
        in_txn_id INTEGER NOT NULL
          REFERENCES transactions(id) ON DELETE CASCADE,
        status TEXT NOT NULL
          CHECK (status IN ('suggested','confirmed','rejected')),
        UNIQUE (out_txn_id, in_txn_id)
      )''',
      '''
      CREATE UNIQUE INDEX active_out ON transfers(out_txn_id)
      WHERE status != 'rejected' ''',
      '''
      CREATE UNIQUE INDEX active_in ON transfers(in_txn_id)
      WHERE status != 'rejected' ''',
      'CREATE INDEX txn_time ON transactions(occurred_at)',
    ];
    for (final sql in statements) {
      await db.execute(sql);
    }
    for (final name in [
      'Food',
      'Transport',
      'Internet & Airtime',
      'Shopping',
      'Bills',
      'Income',
      'Other',
    ]) {
      await db.insert('categories', {'name': name});
    }
  }

  /// Returns the new row id, or null if this SMS is already stored.
  Future<int?> addRawMessage({
    required String sender,
    required String body,
    required DateTime receivedAt,
  }) {
    final cleanBody = body.replaceAll('\r\n', '\n').trim();
    final key = '${sender.trim().toUpperCase()}|$cleanBody';
    return db.transaction((txn) async {
      final existing = await txn.query('raw_messages',
          where: 'dedupe_key = ?', whereArgs: [key]);
      if (existing.isNotEmpty) return null;
      return txn.insert('raw_messages', {
        'sender': sender.trim(),
        'body': body,
        'received_at': receivedAt.millisecondsSinceEpoch,
        'dedupe_key': key,
      });
    }, exclusive: true);
  }

  Future<void> markStatus(int rawId, String status, [String? error]) async {
    await db.update('raw_messages', {'status': status, 'error': error},
        where: 'id = ?', whereArgs: [rawId]);
  }

  /// Safe to call again after a parser fix. Keeps the chosen category.
  /// Returns false if another message already recorded this transaction.
  Future<bool> saveParsed(int rawId, ParsedTxn t) {
    return db.transaction((txn) async {
      final accounts = await txn.query('accounts',
          where: 'provider = ? AND number = ?',
          whereArgs: [t.provider, t.account]);
      final accountId = accounts.isNotEmpty
          ? accounts.first['id'] as int
          : await txn.insert(
              'accounts', {'provider': t.provider, 'number': t.account});

      if (t.reference != null) {
        final same = await txn.query('transactions',
            where: 'account_id = ? AND reference = ? AND direction = ? '
                'AND raw_message_id != ?',
            whereArgs: [accountId, t.reference, t.direction.name, rawId]);
        if (same.isNotEmpty) {
          await txn.delete('transactions',
              where: 'raw_message_id = ?', whereArgs: [rawId]);
          await txn.update(
              'raw_messages', {'status': 'duplicate', 'error': null},
              where: 'id = ?', whereArgs: [rawId]);
          return false;
        }
      }

      final values = <String, Object?>{
        'account_id': accountId,
        'direction': t.direction.name,
        'amount_cents': t.amountCents,
        'fee_cents': t.feeCents,
        'balance_cents': t.balanceCents,
        'reference': t.reference,
        'counterparty': t.counterparty,
        'occurred_at': t.occurredAt.millisecondsSinceEpoch,
      };
      final updated = await txn.update('transactions', values,
          where: 'raw_message_id = ?', whereArgs: [rawId]);
      if (updated == 0) {
        await txn.insert('transactions', {...values, 'raw_message_id': rawId});
      }
      await txn.update('raw_messages', {'status': 'parsed', 'error': null},
          where: 'id = ?', whereArgs: [rawId]);
      return true;
    }, exclusive: true);
  }

  Future<List<Map<String, Object?>>> reviewQueue() => db.query('raw_messages',
      where: "status = 'needs_review'", orderBy: 'received_at DESC');

  Future<List<Map<String, Object?>>> accountBalances() => db.rawQuery('''
    SELECT a.id, a.provider, a.number, a.name,
      (SELECT t.balance_cents FROM transactions t
       WHERE t.account_id = a.id AND t.balance_cents IS NOT NULL
       ORDER BY t.occurred_at DESC, t.id DESC LIMIT 1) AS balance_cents
    FROM accounts a
    ORDER BY a.provider, a.number
  ''');

  Future<void> close() => db.close();
}