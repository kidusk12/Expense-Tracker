import 'package:expense_tracker/parsers/cbe_parser.dart';
import 'package:expense_tracker/parsers/sms_parser.dart';
import 'package:expense_tracker/parsers/telebirr_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final time = DateTime(2026, 1, 1);

  test('CBE debit, old wording', () {
    final t = (CbeParser().parse(
            'Dear Test your Account 1*********1111 has been debited with '
            'ETB100.00. Service charge of  ETB 10.00 with a total of '
            'ETB 110.00. Your Current Balance is ETB 500.00.',
            time) as Parsed)
        .txn;
    expect(t.amountCents, 10000);
    expect(t.feeCents, 1000);
  });

  test('CBE credit with reference', () {
    final t = (CbeParser().parse(
            'Dear Mr your Account 1*********1111 has been Credited with '
            'ETB 200.00 from Test Person, on 15/01/2026 at 10:20:30 with '
            'Ref No FTTEST0001 Your Current Balance is ETB 700.00.',
            time) as Parsed)
        .txn;
    expect(t.reference, 'FTTEST0001');
    expect(t.balanceCents, 70000);
  });

  test('Telebirr money from a person', () {
    final t = (TelebirrParser().parse(
            'Dear Test\nYou have received ETB 50.00 from Test '
            'Person(2519****0000) 000000 on 15/01/2026 10:20:30. Your '
            'transaction number is TEST000003. Your current E-Money Account '
            'balance is ETB 90.00.',
            time) as Parsed)
        .txn;
    expect(t.amountCents, 5000);
    expect(t.balanceCents, 9000);
  });
}