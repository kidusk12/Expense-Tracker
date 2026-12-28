import '../models/parsed_txn.dart';
import 'sms_parser.dart';

final _toBank = RegExp(r'You have transferred ETB ?([\d,]+\.\d{2}) '
    r'successfully from your telebirr account \d+ to (.+?) account number '
    r'(\d+) on (\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})\. '
    r'Your telebirr transaction number is ([A-Z0-9]+).*?'
    r'service fee is ETB ?([\d,]+\.\d{2}) and.*?'
    r'VAT on the service fee is ETB ?([\d,]+\.\d{2})\..*?'
    r'balance is ETB ?([\d,]+\.\d{2})');

ParseResult? parseTelebirrBank(String text) {
  final m = _toBank.firstMatch(text);
  if (m == null) return null;
  int n(int group) => int.parse(m.group(group)!);
  final number = m.group(3)!;
  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: Direction.outgoing,
    amountCents: toCents(m.group(1)!),
    feeCents: toCents(m.group(11)!) + toCents(m.group(12)!),
    balanceCents: toCents(m.group(13)!),
    reference: m.group(10),
    counterparty: '${m.group(2)} (${number.substring(number.length - 4)})',
    occurredAt: DateTime(n(6), n(5), n(4), n(7), n(8), n(9)),
  ));
}