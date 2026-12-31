import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _money = r'ETB ?([\d,]+\.\d{2})';
const _time = r'(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})';

final _package = RegExp('You have paid $_money for package (.+?) '
    'purchase made for .*?on $_time');
final _transfer = RegExp('You have transferred $_money to (.+?) ?'
    r'\(([\d*]+)\) on '
    '$_time');
final _received = RegExp('You have received $_money '
    r'by transaction number ([A-Z0-9]+) on '
    r'(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2}) '
    r'from (.+?) to your telebirr Account');
final _reference = RegExp(r'transaction number is ([A-Z0-9]+)');
final _fee = RegExp(
    'service fee(?: ?\\(including \\d+% VAT\\))? is $_money');
final _vat = RegExp('VAT on the service fee is $_money');
final _balance = RegExp('balance is $_money');

ParseResult? parseTelebirrEnglish(String text) {
  final package = _package.firstMatch(text);
  final transfer = _transfer.firstMatch(text);
  final received = _received.firstMatch(text);
  final match = package ?? transfer ?? received;
  if (match == null) return null;

  final balance = _balance.firstMatch(text)?.group(1);
  final reference =
      received?.group(2) ?? _reference.firstMatch(text)?.group(1);
  if (balance == null || reference == null) {
    return const NeedsReview('Missing balance or reference');
  }

  var fee = 0;
  if (transfer != null) {
    final service = _fee.firstMatch(text)?.group(1);
    final vat = _vat.firstMatch(text)?.group(1);
    if (service == null) return const NeedsReview('Missing fee');
    fee = toCents(service) + (vat == null ? 0 : toCents(vat));
  }

  int n(int group) => int.parse(match.group(group)!);
  final DateTime time;
  if (package != null) {
    time = DateTime(n(5), n(4), n(3), n(6), n(7), n(8));
  } else if (transfer != null) {
    time = DateTime(n(6), n(5), n(4), n(7), n(8), n(9));
  } else {
    time = DateTime(n(3), n(4), n(5), n(6), n(7), n(8));
  }

  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: received != null ? Direction.incoming : Direction.outgoing,
    amountCents: toCents(match.group(1)!),
    feeCents: fee,
    balanceCents: toCents(balance),
    reference: reference,
    counterparty: received?.group(9) ?? match.group(2),
    occurredAt: time,
  ));
}