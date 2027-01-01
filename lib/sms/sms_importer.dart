import 'dart:ui' show DartPluginRegistrant;
import 'package:another_telephony/telephony.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';
import '../db/app_database.dart';
import '../parsers/cbe_parser.dart';
import '../parsers/sms_parser.dart';
import '../parsers/telebirr_parser.dart';
import '../parsers/dashen_parser.dart';
import '../parsers/mpesa_parser.dart';


@pragma('vm:entry-point')
Future<void> onBackgroundSms(SmsMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final importer = await SmsImporter.open();
  await importer.handle(message, await importer.senders());
}

class SmsImporter {
  SmsImporter(this.db);

  final AppDatabase db;
  static final _parsers = <String, SmsParser>{
    'CBE': CbeParser(),
    'Telebirr': TelebirrParser(),
    'Dashen': DashenParser(),
    'M-Pesa': MpesaParser(),
  };

  static Future<SmsImporter> open() async {
    final db = await AppDatabase.open();
    await db.db.execute(
    'CREATE TABLE IF NOT EXISTS meta (parser_version INTEGER)');
    return SmsImporter(db);
  }

  Future<Map<String, String>> senders() async => const {
      'CBE': 'CBE',
      '127': 'Telebirr',
      'MPESA': 'M-Pesa',
      'DASHENBANK': 'Dashen',
    };

  Future<void> addSender(String address, String format) async {
    await db.db.insert(
        'senders', {'address': address.trim().toUpperCase(), 'format': format},
        conflictAlgorithm: ConflictAlgorithm.replace);
    await db.db.delete('meta');    
  }

  Future<void> handle(SmsMessage m, Map<String, String> chosen) async {
    final sender = m.address?.trim() ?? '';
    final body = m.body ?? '';
    final format = chosen[sender.toUpperCase()];
    if (format == null || body.isEmpty) return;
    final time = m.date == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(m.date!);
    final id = await db.addRawMessage(
        sender: sender, body: body, receivedAt: time);
    if (id != null) await _process(id, format, body, time);
  }

  Future<void> _process(
      int id, String format, String body, DateTime time) async {
    try {
      final isCode = RegExp(r'verification code|\bOTP\b', caseSensitive: false)
          .hasMatch(body);
      final result = isCode
        ? const Ignored()
        : _parsers[format]?.parse(body, time) ??
            const NeedsReview('No parser for this sender yet');
      switch (result) {
        case Parsed(:final txn):
          await db.saveParsed(id, txn);
        case Ignored():
          await db.markStatus(id, 'ignored');
        case NeedsReview(:final reason):
          await db.markStatus(id, 'needs_review', reason);
      }
    } catch (e) {
      await db.markStatus(id, 'needs_review', '$e');
    }
  }

   Future<void> sync() async {
    final chosen = await senders();
    if (chosen.isEmpty) return;
    const version = 11;
    final meta = await db.db.query('meta');
    final outdated =
        meta.isEmpty || meta.first['parser_version'] != version;
    final last = (await db.db.rawQuery(
            'SELECT MAX(received_at) AS t FROM raw_messages'))
        .first['t'] as int?;
    final since = outdated || last == null ? 0 : last - 172800000;
    final messages = await Telephony.instance.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
      sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.ASC)],
    );
    for (final m in messages) {
      if ((m.date ?? since) < since) continue;
      await handle(m, chosen);
    }
    final waiting = await db.db.query('raw_messages',
        where: outdated
            ? "status IN ('pending','needs_review')"
            : "status = 'pending'");
    for (final r in waiting) {
      final format = chosen[(r['sender'] as String).toUpperCase()];
      if (format == null) continue;
      await _process(r['id'] as int, format, r['body'] as String,
          DateTime.fromMillisecondsSinceEpoch(r['received_at'] as int));
    }
    if (outdated) {
      await db.db.delete('meta');
      await db.db.insert('meta', {'parser_version': version});
    }
        await db.db.rawDelete('''
      DELETE FROM transactions WHERE id IN (
        SELECT b.id FROM transactions a
        JOIN transactions b
          ON b.occurred_at BETWEEN a.occurred_at - 300000
                               AND a.occurred_at + 300000
        WHERE b.id > a.id
          AND b.account_id = a.account_id
          AND b.direction = a.direction
          AND b.amount_cents = a.amount_cents
          AND b.balance_cents = a.balance_cents
      )
    ''');
  }
}