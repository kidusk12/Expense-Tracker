import '../models/parsed_txn.dart';
import 'sms_parser.dart';

class DashenParser implements SmsParser {
   static final _txn = RegExp(
      r"your account '\d+\*+(\d+)' (?:is|has been) "
      r'(debited|credited) with ETB ?([\d,]+\.\d{2})(?: from (.+?))? on '
      r'.+?current balance ?is ETB ?([\d,]+\.\d{2})',
      caseSensitive: false);
      
  @override
  ParseResult parse(String body, DateTime receivedAt) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final m = _txn.firstMatch(text);
    if (m == null) {
      return text.contains('ETB')
          ? const NeedsReview('Unknown Dashen format')
          : const Ignored();
    }
    return Parsed(ParsedTxn(
      provider: 'Dashen',
      account: m.group(1)!,
      direction:
          m.group(2) == 'credited' ? Direction.incoming : Direction.outgoing,
      amountCents: toCents(m.group(3)!),
      balanceCents: toCents(m.group(5)!),
      counterparty: m.group(4),
      occurredAt: receivedAt,
    ));
  }
}