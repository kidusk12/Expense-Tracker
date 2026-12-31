import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _n = r'([\d,]+\.\d{2})';

final _skip = RegExp('credit balance of|KYC upgrade|activated|'
    'registration is successful|has been rejected|changed your telebirr PIN|'
    'insufficient balance|PIN or password|was unsuccessful|to draw|'
    'bonus account balance');

// (pattern, amount group, name group)
final _outgoing = <(RegExp, int, int?)>[
  (RegExp('ወደ (.+?) ?\\([\\d*]+\\) ?$_n ብር በ .+?ልከዋል'), 2, 1),
  (RegExp('ለ (.+?) አካውንት ቁጥር +\\d+ +$_n ብር በቀን'), 2, 1),
  (RegExp('\\d+ ?- ?(.+?) ጋር ላደረጉት የነዳጅ ግብይት $_n ብር'), 2, 1),
  (RegExp('የ ?$_n ብር +አየር ሰዓት'), 1, null),
  (RegExp('paid +for traffic penalty +ETB ?$_n to \\d+ ?- ?(.+?);'), 1, 2),
  (
    RegExp('You have paid ETB ?$_n for +(.+?)'
        r'(?: with payment code \S+)? on \d{2}/'),
    1,
    2
  ),
];

final _date = RegExp(r'(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})');
final _ref = RegExp(r'(?:transaction number is|ቁጥርዎ) +([A-Z0-9]+)');
final _balance = RegExp('(?:balance is +ETB(?: ETB)?|ቀሪ ?ሂሳብ) *$_n');
final _fees = [
  RegExp('service fee(?: ?\\(including \\d+% VAT\\))? is +ETB ?$_n'),
  RegExp('VAT on the service fee is ETB ?$_n'),
  RegExp('የአገልግሎት ክፍያው $_n ብር'),
  RegExp('VAT $_n ብር'),
];

ParseResult? parseTelebirrExtra(String text, DateTime receivedAt) {
    final mela =
      RegExp('You have repaid $_n ETB, for your telebirr mela')
          .firstMatch(text);
  if (mela != null) {
    return Parsed(ParsedTxn(
      provider: 'Telebirr',
      account: 'wallet',
      direction: Direction.outgoing,
      amountCents: toCents(mela.group(1)!),
      counterparty: 'Mela repayment',
      occurredAt: receivedAt,
    ));
  }
  for (final (pattern, amount, name) in _outgoing) {
    final m = pattern.firstMatch(text);
    if (m == null) continue;
    final balance = _balance.firstMatch(text)?.group(1);
    if (balance == null) return const NeedsReview('Missing balance');
    var fee = 0;
    for (final r in _fees) {
      final value = r.firstMatch(text)?.group(1);
      if (value != null) fee += toCents(value);
    }
    final d = _date.firstMatch(text);
    int n(int i) => int.parse(d!.group(i)!);
    return Parsed(ParsedTxn(
      provider: 'Telebirr',
      account: 'wallet',
      direction: Direction.outgoing,
      amountCents: toCents(m.group(amount)!),
      feeCents: fee,
      balanceCents: toCents(balance),
      reference: _ref.firstMatch(text)?.group(1),
      counterparty: name == null ? 'Airtime' : m.group(name),
      occurredAt: d == null
          ? receivedAt
          : DateTime(n(3), n(2), n(1), n(4), n(5), n(6)),
    ));
  }
  if (_skip.hasMatch(text)) return const Ignored();
  return null;
}