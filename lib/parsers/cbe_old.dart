import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _money = r'ETB ?([\d,]+\.\d{2})';

final _sent = RegExp('You have transfered $_money to (.+?) '
    r'on (\d{2})/(\d{2})/(\d{4}) at (\d{2}):(\d{2}):(\d{2}) '
    r'from your account \d\*+(\d{4})');
final _total = RegExp('total of $_money');
final _balance =
    RegExp('current balance is $_money', caseSensitive: false);
final _reference = RegExp(r'apps\.cbe\.com\.et:\d+/(?:\?id=)?(\S+)');

ParseResult? parseCbeOld(String text) {
  final sent = _sent.firstMatch(text);
  if (sent == null) return null;
  final total = _total.firstMatch(text)?.group(1);
  final balance = _balance.firstMatch(text)?.group(1);
  if (total == null || balance == null) {
    return const NeedsReview('Missing total or balance');
  }
  final amount = toCents(sent.group(1)!);
  final fee = toCents(total) - amount;
  if (fee < 0) return const NeedsReview('Total is less than amount');
  int n(int group) => int.parse(sent.group(group)!);
  return Parsed(ParsedTxn(
    provider: 'CBE',
    account: sent.group(9)!,
    direction: Direction.outgoing,
    amountCents: amount,
    feeCents: fee,
    balanceCents: toCents(balance),
    reference: _reference.firstMatch(text)?.group(1),
    counterparty: sent.group(2),
    occurredAt: DateTime(n(5), n(4), n(3), n(6), n(7), n(8)),
  ));
}