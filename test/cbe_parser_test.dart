import 'package:expense_tracker/models/parsed_txn.dart';
import 'package:expense_tracker/parsers/cbe_parser.dart';
import 'package:expense_tracker/parsers/sms_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final parser = CbeParser();
  final time = DateTime(2026, 1, 1);

  test('money sent', () {
    const sms =
        'Dear Test User A debit transaction of ETB 500.00 has occurred on '
        'your account 1****1111. Service charge of ETB 10.00 and VAT(15%) of '
        'ETB 1.50 and Disaster Recovery(5%) of 0.50 with total of ETB 512.00. '
        'Your current balance is ETB 1,234.56. Thanks for Banking with CBE. '
        'https://mbreciept.cbe.com.et/v2-TESTdebit001';
    final t = (parser.parse(sms, time) as Parsed).txn;
    expect(t.direction, Direction.outgoing);
    expect(t.account, '1111');
    expect(t.amountCents, 50000);
    expect(t.feeCents, 1200);
    expect(t.balanceCents, 123456);
    expect(t.reference, 'v2-TESTdebit001');
  });

  test('money received', () {
    const sms =
        'Dear Test User You have received ETB 2,500.00 from account 1**2222 '
        '(Abebe Kebede) to your account 1**1111. Your current balance is '
        'ETB 3,734.56. Thanks for Banking with CBE. '
        'https://mbreciept.cbe.com.et/v2-TESTcredit001';
    final t = (parser.parse(sms, time) as Parsed).txn;
    expect(t.direction, Direction.incoming);
    expect(t.account, '1111');
    expect(t.amountCents, 250000);
    expect(t.feeCents, 0);
    expect(t.counterparty, 'Abebe Kebede (2222)');
    expect(t.reference, 'v2-TESTcredit001');
  });

  test('OTP is ignored', () {
    expect(parser.parse('Your OTP is 000000', time), isA<Ignored>());
  });

  test('unknown money message needs review', () {
    expect(parser.parse('ETB 10.00 was moved', time), isA<NeedsReview>());
  });
}