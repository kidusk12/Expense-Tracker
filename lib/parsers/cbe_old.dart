import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _amount = r'ETB ?(?<amount>[\d,]+\.\d{2})';
const _account = r'\d\*+(?<account>\d{4})';
const _date = r'(?<d>\d{2})/(?<mo>\d{2})/(?<y>\d{4}) at '
    r'(?<h>\d{2}):(?<mi>\d{2}):(?<s>\d{2})';

final _sent = RegExp('You have transfered $_amount to (?<name>.+?) '
    'on $_date from your account $_account');
final _transferred = RegExp('You have successfully transferred $_amount '
    'from account $_account to account '
    r'\d\*+\d{4} \((?<name>.+?)\)');
final _debited = RegExp(
    'your Account $_account has been debited with $_amount',
    caseSensitive: false);
final _credited = RegExp(
    'your Account $_account has been credited with $_amount '
    'from (?<name>.+?), on $_date with Ref No (?<ref>[A-Z0-9]+)',
    caseSensitive: false);
final _total = RegExp(r'total of ETB ?([\d,]+\.\d{2})');
final _balance = RegExp(r'current balance is ETB ?([\d,]+\.\d{2})',
    caseSensitive: false);
final _link = RegExp(r'(?:apps\.cbe\.com\.et:\d+/(?:\?id=)?|'
    r'mbreciept\.cbe\.com\.et/)(\S+)');

ParseResult? parseCbeOld(String text, DateTime receivedAt) {
  final credit = _credited.firstMatch(text);
  final match = credit ??
      _sent.firstMatch(text) ??
      _transferred.firstMatch(text) ??
      _debited.firstMatch(text);
  if (match == null) return null;

  final balance = _balance.firstMatch(text)?.group(1);
  if (balance == null) return const NeedsReview('Missing balance');

  final amount = toCents(match.namedGroup('amount')!);
  var fee = 0;
  if (credit == null) {
    final total = _total.firstMatch(text)?.group(1);
    if (total == null) return const NeedsReview('Missing total');
    fee = toCents(total) - amount;
    if (fee < 0) return const NeedsReview('Total is less than amount');
  }

  var time = receivedAt;
  if (match.groupNames.contains('d')) {
    int n(String name) => int.parse(match.namedGroup(name)!);
    time = DateTime(n('y'), n('mo'), n('d'), n('h'), n('mi'), n('s'));
  }

  return Parsed(ParsedTxn(
    provider: 'CBE',
    account: match.namedGroup('account')!,
    direction: credit != null ? Direction.incoming : Direction.outgoing,
    amountCents: amount,
    feeCents: fee,
    balanceCents: toCents(balance),
    reference: credit?.namedGroup('ref') ?? _link.firstMatch(text)?.group(1),
    counterparty: match.groupNames.contains('name')
        ? match.namedGroup('name')
        : null,
    occurredAt: time,
  ));
}