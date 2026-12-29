import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _money = r'ETB ?([\d,]+\.\d{2})';

final _paid = RegExp(
    'You have paid $_money for (?:goods purchased|fuel purchased|service fee) '
    r'(?:from|to) \d+ ?- ?(.+?)(?: for plate number \S+)? on '
    r'(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})',
    caseSensitive: false);
final _reference = RegExp(r'transaction number is ([A-Z0-9]+)');
final _balance = RegExp('balance is $_money');
final _fee = RegExp('service fee is $_money');
final _vat = RegExp('VAT on the service fee is $_money');

ParseResult? parseTelebirrMerchant(String text) {
  final m = _paid.firstMatch(text);
  if (m == null) return null;
  final reference = _reference.firstMatch(text)?.group(1);
  final balance = _balance.firstMatch(text)?.group(1);
  if (reference == null || balance == null) {
    return const NeedsReview('Missing balance or reference');
  }
  int cents(RegExp r) {
    final value = r.firstMatch(text)?.group(1);
    return value == null ? 0 : toCents(value);
  }

  int n(int group) => int.parse(m.group(group)!);
  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: Direction.outgoing,
    amountCents: toCents(m.group(1)!),
    feeCents: cents(_fee) + cents(_vat),
    balanceCents: toCents(balance),
    reference: reference,
    counterparty: m.group(2),
    occurredAt: DateTime(n(5), n(4), n(3), n(6), n(7), n(8)),
  ));
}