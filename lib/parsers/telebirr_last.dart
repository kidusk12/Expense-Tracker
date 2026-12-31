import '../models/parsed_txn.dart';
import 'sms_parser.dart';

const _n = r'([\d,]+\.\d{2})';
const _date = r'(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2})';

final _skip = RegExp('outstanding credit balance is|using Ethiotel Credit');
final _fromPerson = RegExp('ከ (.+?) ?\\([\\d*]+\\) ?$_n ብር በ ?$_date ተቀብለዋል');
final _bill = RegExp('You have paid ETB ?$_n for .+? to \\d+ ?- ?(.+?)'
    '(?: with serial number \\d+)? on $_date');
final _package = RegExp(
    'You have paid ETB ?$_n for package purchase made for .+? on $_date');
final _fund = RegExp('You have paid ETB ?$_n for Ethiopian Disaster Risk');
final _repaid = RegExp('paid a credit amount of ETB ?$_n on '
    r'(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2})');
final _ref = RegExp(r'(?:transaction number is|ቁጥርዎ) +([A-Z0-9]+)');
final _balance = RegExp('(?:balance is ETB|ቀሪ ሂሳብ) *$_n');
final _fee = RegExp('service fee is ETB ?$_n');
final _vat = RegExp('VAT on the service fee is ETB ?$_n');

ParseResult? parseTelebirrLast(String text, DateTime receivedAt) {
  if (_skip.hasMatch(text)) return const Ignored();

  final person = _fromPerson.firstMatch(text);
  final bill = _bill.firstMatch(text);
  final package = _package.firstMatch(text);
  final fund = _fund.firstMatch(text);
  final repaid = _repaid.firstMatch(text);
  final m = person ?? bill ?? package ?? fund ?? repaid;
  if (m == null) return null;

  final balance = _balance.firstMatch(text)?.group(1);
  if (balance == null && repaid == null) {
    return const NeedsReview('Missing balance');
  }

  int n(int i) => int.parse(m.group(i)!);
  DateTime dayFirst(int i) =>
      DateTime(n(i + 2), n(i + 1), n(i), n(i + 3), n(i + 4), n(i + 5));
  int cents(RegExp r) {
    final value = r.firstMatch(text)?.group(1);
    return value == null ? 0 : toCents(value);
  }

  final time = person != null || bill != null
      ? dayFirst(3)
      : package != null
          ? dayFirst(2)
          : repaid != null
              ? DateTime(n(2), n(3), n(4), n(5), n(6), n(7))
              : receivedAt;

  return Parsed(ParsedTxn(
    provider: 'Telebirr',
    account: 'wallet',
    direction: person != null ? Direction.incoming : Direction.outgoing,
    amountCents: toCents(m.group(person != null ? 2 : 1)!),
    feeCents: cents(_fee) + cents(_vat),
    balanceCents: balance == null ? null : toCents(balance),
    reference: _ref.firstMatch(text)?.group(1),
    counterparty: person?.group(1) ??
        bill?.group(2) ??
        (package != null
            ? 'Package'
            : fund != null
                ? 'Disaster fund'
                : 'Credit repayment'),
    occurredAt: time,
  ));
}