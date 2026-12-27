import 'package:expense_tracker/models/parsed_txn.dart';
import 'package:expense_tracker/parsers/sms_parser.dart';
import 'package:expense_tracker/parsers/telebirr_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = TelebirrParser();
  final time = DateTime(2026, 1, 1);

  test('money received from a bank', () {
    const sms = '''
ውድ Test
በግብይት ቁጥር TEST000001 በ2026-01-15 10:20:30, 1,500.00 ብር ከ Commercial Bank of Ethiopia ወደ ቴሌብር አካውንትዎ 251900000000 - Test User ተላልፏል፡፡ አሁን ያሎት ቀሪ ሂሳብ 2,000.50 ብር ነው፡፡''';
    final t = (parser.parse(sms, time) as Parsed).txn;
    expect(t.direction, Direction.incoming);
    expect(t.amountCents, 150000);
    expect(t.balanceCents, 200050);
    expect(t.reference, 'TEST000001');
    expect(t.counterparty, 'Commercial Bank of Ethiopia');
    expect(t.occurredAt, DateTime(2026, 1, 15, 10, 20, 30));
  });

  test('money sent', () {
    const sms = '''
ውድTest
ወደ Abebe Kebede(2519****0000) 200.00 ብር በ 16/01/2026 11:22:33 ልከዋል። የሂሳብ እንቅስቃሴ ቁጥርዎ TEST000002 ነዉ። የአገልግሎት ክፍያው 1.74 ብር ፤ የአገልግሎት ክፍያው 15% VAT 0.26 ብር ነዉ። አሁን ያለዎት ቀሪ ሂሳብ 1,798.50 ብር ነው።''';
    final t = (parser.parse(sms, time) as Parsed).txn;
    expect(t.direction, Direction.outgoing);
    expect(t.amountCents, 20000);
    expect(t.feeCents, 200);
    expect(t.balanceCents, 179850);
    expect(t.reference, 'TEST000002');
    expect(t.occurredAt, DateTime(2026, 1, 16, 11, 22, 33));
  });

  test('OTP is ignored', () {
    expect(parser.parse('Your OTP is 000000', time), isA<Ignored>());
  });

  test('unknown money message needs review', () {
    expect(parser.parse('10.00 ብር', time), isA<NeedsReview>());
  }) ;
}