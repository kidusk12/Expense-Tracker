// ignore_for_file: avoid_print
import 'dart:io';

import 'package:expense_tracker/parsers/cbe_parser.dart';
import 'package:expense_tracker/parsers/dashen_parser.dart';
import 'package:expense_tracker/parsers/mpesa_parser.dart';
import 'package:expense_tracker/parsers/sms_parser.dart';
import 'package:expense_tracker/parsers/telebirr_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('try my messages', () {
    final file = File('sms_samples.txt');
    if (!file.existsSync()) return;
    final parsers = <String, SmsParser>{
      'CBE': CbeParser(),
      'Telebirr': TelebirrParser(),
      'M-Pesa': MpesaParser(),
      'Dashen': DashenParser(),
    };
    final blocks = file
        .readAsStringSync()
        .split(RegExp(r'^---\s*$', multiLine: true));
    for (var i = 0; i < blocks.length; i++) {
      final lines = blocks[i].trim().split('\n');
      final parser = parsers[lines.first.trim()];
      if (parser == null) {
        print('${i + 1}: unknown bank name');
        continue;
      }
      final r = parser.parse(lines.skip(1).join('\n'), DateTime.now());
      print('${i + 1}: ${switch (r) {
        Parsed(:final txn) => '${txn.direction.name} '
            'amount ${txn.amountCents / 100}, fee ${txn.feeCents / 100}, '
            'balance ${(txn.balanceCents ?? 0) / 100}',
        Ignored() => 'ignored',
        NeedsReview(:final reason) => 'NEEDS REVIEW: $reason',
      }}');
    }
  });
}