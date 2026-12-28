import '../models/parsed_txn.dart';
import 'sms_parser.dart';

final _received = RegExp(r'You have received ETB ?([\d,]+\.\d{2}) from '
    r'(.+?) ?\((\d{4}\*+\d{4})\).*? on (\d{2})/(\d{2})/(\d{4}) '
    r'(\d{2}):(\d{2}):(\d{2})\. Your transaction number is ([A-Z0-9]+)\.'
    r'.*?balance is ETB ?([\d,]+\.\d{2})');

ParseResult? parseTelebirrPerson(String text) {
  final m = _received.firstMatch(text);
  if (m == null) return null;
  int n(int group) => int.parse(m.group(group)!);
  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: Direction.incoming,
    amountCents: toCents(m.group(1)!),
    balanceCents: toCents(m.group(11)!),
    reference: m.group(10),
    counterparty: '${m.group(2)} (${m.group(3)})',
    occurredAt: DateTime(n(6), n(5), n(4), n(7), n(8), n(9)),
  ));
}