import 'package:expense_tracker/parsers/dashen_parser.dart';
import 'package:expense_tracker/parsers/mpesa_parser.dart';
import 'package:expense_tracker/parsers/sms_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final time = DateTime(2026, 1, 1);

  test('Dashen debit', () {
    final t = (DashenParser().parse(
            "Dear Customer, your account '1111******111' is debited with "
            'ETB 1,000.00 on 15/01/2026 at 10:20:30 PM. Your current '
            'balance is ETB 50.00.',
            time) as Parsed)
        .txn;
    expect(t.amountCents, 100000);
    expect(t.balanceCents, 5000);
  });

  test('M-Pesa package', () {
    final t = (MpesaParser().parse(
            'ውድ Test፣ የ20.00 ብር የሳፋሪኮም ጥቅል ለ 251700000000 በ15/01/26 በ1:20 AM '
            'ላይ ገዝተዋል። የገንዘብ ዝውውር መለያ ቁጥር TEST000001 ነው። የአገልግሎት ክፍያ '
            '0.00 ብር ነው። አሁን ያለዎት የM-PESA ቀሪ ሒሳብ 80.00 ብር ነው።',
            time) as Parsed)
        .txn;
    expect(t.amountCents, 2000);
    expect(t.balanceCents, 8000);
  });
}