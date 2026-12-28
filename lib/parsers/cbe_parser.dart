import '../models/parsed_txn.dart';
import 'sms_parser.dart';
import 'cbe_old.dart';

class CbeParser implements SmsParser {
  static const _money = r'ETB ?(\d[\d,]*(?:\.\d{1,2})?)';

  static final _debit = RegExp(
    'A debit transaction of $_money\\.? has occurred on your account '
    r'\d\*+(\d{4})\.');
  static final _credit = RegExp('You have received $_money from account '
      r'\d\*+(\d{4}) \((.+?)\) to your account \d\*+(\d{4})\.');
  static final _total = RegExp('with total of $_money');
  static final _balance = RegExp('Your current balance is $_money');
  static final _reference =
      RegExp(r'mbreciept\.cbe\.com\.et/([A-Za-z0-9_-]+)');
  static final _otp = RegExp(r'\bOTP\b|one.time', caseSensitive: false);
  static final _moneyHint =
      RegExp(r'ETB|Birr|balance', caseSensitive: false);

  @override
  ParseResult parse(String body, DateTime receivedAt) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final old = parseCbeOld(text, receivedAt);
    if (old != null) return old;
    final balance = _balance.firstMatch(text);
    final reference = _reference.firstMatch(text)?.group(1);

    ParsedTxn build(Direction direction, String account, int amount,
            {int fee = 0, String? counterparty}) =>
        ParsedTxn(
          provider: 'CBE',
          account: account,
          direction: direction,
          amountCents: amount,
          feeCents: fee,
          balanceCents: toCents(balance!.group(1)!),
          reference: reference,
          counterparty: counterparty,
          occurredAt: receivedAt,
        );

    final debit = _debit.firstMatch(text);
    if (debit != null) {
      final total = _total.firstMatch(text);
      if (total == null || balance == null) {
        return const NeedsReview('Debit is missing total or balance');
      }
      final amount = toCents(debit.group(1)!);
      final fee = toCents(total.group(1)!) - amount;
      if (fee < 0) return const NeedsReview('Total is less than amount');
      return Parsed(
          build(Direction.outgoing, debit.group(2)!, amount, fee: fee));
    }

    final credit = _credit.firstMatch(text);
    if (credit != null) {
      if (balance == null) {
        return const NeedsReview('Credit is missing balance');
      }
      return Parsed(build(
        Direction.incoming,
        credit.group(4)!,
        toCents(credit.group(1)!),
        counterparty: '${credit.group(3)} (${credit.group(2)})',
      ));
    }

    if (_otp.hasMatch(text)) return const Ignored();
    if (_moneyHint.hasMatch(text)) {
      return const NeedsReview('Unknown CBE message format');
    }
    return const Ignored();
  }
}