import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _n = r'([\d,]+\.\d{2})';
final _skip = RegExp('Incentive Account Balance|lucky draw|'
    'credit request with|is reversed to your account');
final _credited =
    RegExp('telebirr account.{0,20}? has been credited with ETB ?$_n');
final _paid = RegExp('$_n ብር ከፍለዋል');
final _date = RegExp(r'(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})');
final _ref = RegExp(r'(?:transaction number is|ቁጥርዎ) +([A-Z0-9]+)');
final _balance = RegExp('(?:balance is ETB ?|ቀሪ ?ሂሳብ )$_n');

ParseResult? parseTelebirrMore(String text, DateTime receivedAt) {
  if (_skip.hasMatch(text)) return const Ignored();
  final credit = _credited.firstMatch(text);
  final match = credit ?? _paid.firstMatch(text);
  if (match == null) return null;
  final balance = _balance.firstMatch(text)?.group(1);
  if (balance == null) return const NeedsReview('Missing balance');
  final d = _date.firstMatch(text);
  int n(int i) => int.parse(d!.group(i)!);
  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: credit != null ? Direction.incoming : Direction.outgoing,
    amountCents: toCents(match.group(1)!),
    balanceCents: toCents(balance),
    reference: _ref.firstMatch(text)?.group(1),
    occurredAt: d == null
        ? receivedAt
        : DateTime(n(3), n(2), n(1), n(4), n(5), n(6)),
  ));
}