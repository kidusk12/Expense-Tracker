import 'package:expense_tracker/db/app_database.dart';
import 'package:expense_tracker/models/parsed_txn.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late AppDatabase db;

  setUp(() async {
    db = await AppDatabase.open(
        path: inMemoryDatabasePath, factory: databaseFactoryFfi);
  });
  tearDown(() => db.close());

  Future<int?> add(String body) => db.addRawMessage(
      sender: 'TEST', body: body, receivedAt: DateTime(2026, 1, 1));

  ParsedTxn txn(String ref, int balance, int day) => ParsedTxn(
        provider: 'TEST',
        account: '1234',
        direction: Direction.outgoing,
        amountCents: 1000,
        balanceCents: balance,
        reference: ref,
        occurredAt: DateTime(2026, 1, day),
      );

  test('same SMS is stored once', () async {
    expect(await add('hello'), isNotNull);
    expect(await add('hello\r\n'), isNull);
  });

  test('same reference is counted once', () async {
    final a = (await add('a'))!;
    final b = (await add('b'))!;
    expect(await db.saveParsed(a, txn('R1', 500, 1)), isTrue);
    expect(await db.saveParsed(b, txn('R1', 500, 1)), isFalse);
    expect(await db.db.query('transactions'), hasLength(1));
  });

  test('re-parse updates the row and keeps the category', () async {
    final a = (await add('a'))!;
    await db.saveParsed(a, txn('R1', 500, 1));
    await db.db.update('transactions', {'category_id': 2});
    await db.saveParsed(a, txn('R1', 700, 1));
    final row = (await db.db.query('transactions')).single;
    expect(row['category_id'], 2);
    expect(row['balance_cents'], 700);
  });

  test('balance comes from the newest transaction', () async {
    await db.saveParsed((await add('new'))!, txn('R2', 200, 5));
    await db.saveParsed((await add('old'))!, txn('R1', 900, 1));
    expect((await db.accountBalances()).single['balance_cents'], 200);
  });
}