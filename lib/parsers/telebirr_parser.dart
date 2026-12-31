import '../models/parsed_txn.dart';
import 'sms_parser.dart';
import 'telebirr_airtime.dart';
import 'telebirr_english.dart';
import 'telebirr_person.dart';
import 'telebirr_bank.dart';
import 'telebirr_merchant.dart';
import 'telebirr_more.dart';
import 'telebirr_last.dart';
import 'telebirr_extra.dart';

class TelebirrParser implements SmsParser {
  static const _money = r'([\d,]+\.\d{2}) ብር';

  static final _received = RegExp(r'በግብይት ቁጥር ([A-Z0-9]+) በ\s*'
      r'(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2}), '
      '$_money '
      r'ከ\s*(.+?) ወደ ቴሌብር አካውንትዎ .+? ተላልፏል');
  static final _sent = RegExp(r'ወደ (.+?)\s*\((\d{4}\*+\d{4})\) '
      '$_money '
      r'በ\s*(\d{2})/(\d{2})/(\d{4}) (\d{2}):(\d{2}):(\d{2}) ልከዋል');
  static final _sentReference =
      RegExp(r'የሂሳብ እንቅስቃሴ ቁጥርዎ ([A-Z0-9]+)');
  static final _serviceFee = RegExp('የአገልግሎት ክፍያው $_money');
  static final _vat = RegExp('VAT $_money');
  static final _balance = RegExp('ቀሪ ሂሳብ $_money');
  static final _otp = RegExp(r'\bOTP\b|one.time', caseSensitive: false);
  static final _moneyHint =
      RegExp(r'ብር|ቀሪ ሂሳብ|ETB|Birr', caseSensitive: false);

  @override
  ParseResult parse(String body, DateTime receivedAt) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final english = parseTelebirrEnglish(text) ??
    parseTelebirrPerson(text) ??
    parseTelebirrAirtime(text) ??
    parseTelebirrBank(text) ??
    parseTelebirrMerchant(text)
    ?? parseTelebirrMore(text, receivedAt)
    ?? parseTelebirrLast(text, receivedAt)
    ?? parseTelebirrExtra(text, receivedAt);
    if (english != null) return english;
    final balance = _balance.firstMatch(text);

    final received = _received.firstMatch(text);
    if (received != null) {
      if (balance == null) {
        return const NeedsReview('Credit is missing balance');
      }
      int n(int group) => int.parse(received.group(group)!);
      return Parsed(ParsedTxn(
        provider: 'Telebirr',
        account: 'wallet',
        direction: Direction.incoming,
        amountCents: toCents(received.group(8)!),
        balanceCents: toCents(balance.group(1)!),
        reference: received.group(1),
        counterparty: received.group(9),
        occurredAt: DateTime(n(2), n(3), n(4), n(5), n(6), n(7)),
      ));
    }

    final sent = _sent.firstMatch(text);
    if (sent != null) {
      final reference = _sentReference.firstMatch(text);
      final fee = _serviceFee.firstMatch(text);
      final vat = _vat.firstMatch(text);
      if (balance == null ||
          reference == null ||
          fee == null ||
          vat == null) {
        return const NeedsReview('Debit is missing a field');
      }
      int n(int group) => int.parse(sent.group(group)!);
      return Parsed(ParsedTxn(
        provider: 'Telebirr',
        account: 'wallet',
        direction: Direction.outgoing,
        amountCents: toCents(sent.group(3)!),
        feeCents: toCents(fee.group(1)!) + toCents(vat.group(1)!),
        balanceCents: toCents(balance.group(1)!),
        reference: reference.group(1),
        counterparty: '${sent.group(1)} (${sent.group(2)})',
        occurredAt: DateTime(n(6), n(5), n(4), n(7), n(8), n(9)),
      ));
    }

    if (_otp.hasMatch(text)) return const Ignored();
    if (_moneyHint.hasMatch(text)) {
      return const NeedsReview('Unknown Telebirr message format');
    }
    return const Ignored();
  }
}