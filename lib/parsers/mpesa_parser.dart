import '../models/parsed_txn.dart';
import 'sms_parser.dart';

class MpesaParser implements SmsParser {
  static const _money = r'(\d[\d,]*(?:\.\d{1,2})?)';
  static final _bought = RegExp('የ ?$_money ብር .*?ጥቅል .*ላይ ?ገዝተዋል');
  static final _received =
      RegExp('$_money ብር ከ ?(.+?) በ ?\\d{1,2}/.*?ላይ ተቀብለዋል');
  static final _reference = RegExp(r'መለያ ቁጥር ([A-Z0-9]+)');
  static final _fee = RegExp('የአገልግሎት ክፍያ $_money ብር');
  static final _balance = RegExp('ቀሪ [ሂሒ]ሳብ $_money ብር');

  @override
  ParseResult parse(String body, DateTime receivedAt) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.contains('ተመላሽ ገንዘብ')) return const Ignored();
    if (text.contains('ማስተናገድ አልቻለም')) return const Ignored();
    if (text.contains('ሽልማት አካውንት')) return const Ignored();
    final bought = _bought.firstMatch(text);
    final match = bought ?? _received.firstMatch(text);
    if (match == null) {
      return RegExp('ብር|ETB').hasMatch(text)
          ? const NeedsReview('Unknown M-Pesa format')
          : const Ignored();
    }
    final balance = _balance.firstMatch(text)?.group(1);
    if (balance == null) return const NeedsReview('Missing balance');
    final fee = _fee.firstMatch(text)?.group(1);
    return Parsed(ParsedTxn(
      provider: 'M-Pesa',
      account: 'wallet',
      direction: bought != null ? Direction.outgoing : Direction.incoming,
      amountCents: toCents(match.group(1)!),
      feeCents: fee == null ? 0 : toCents(fee),
      balanceCents: toCents(balance),
      reference: _reference.firstMatch(text)?.group(1),
      counterparty: bought != null ? 'Safaricom package' : match.group(2),
      occurredAt: receivedAt,
    ));
  }
}