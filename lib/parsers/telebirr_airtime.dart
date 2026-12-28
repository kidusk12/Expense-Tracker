import '../models/parsed_txn.dart';
import 'sms_parser.dart';

final _recharged = RegExp(r'You have recharged ETB ?([\d,]+\.\d{2}) airtime '
    r'for .+? on (\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})\. '
    r'Your transaction number is ([A-Z0-9]+)\.'
    r'.*?balance is ETB ?([\d,]+\.\d{2})');
final _gotAirtime =
    RegExp(r'You have received ETB ?[\d,.]+ airtime from');

ParseResult? parseTelebirrAirtime(String text) {
  if (_gotAirtime.hasMatch(text)) return const Ignored();
  final m = _recharged.firstMatch(text);
  if (m == null) return null;
  int n(int group) => int.parse(m.group(group)!);
  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: Direction.outgoing,
    amountCents: toCents(m.group(1)!),
    balanceCents: toCents(m.group(9)!),
    reference: m.group(8),
    counterparty: 'Airtime',
    occurredAt: DateTime(n(4), n(3), n(2), n(5), n(6), n(7)),
  ));
}