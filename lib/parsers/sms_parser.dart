import '../models/parsed_txn.dart';

sealed class ParseResult {
  const ParseResult();
}

class Parsed extends ParseResult {
  const Parsed(this.txn);
  final ParsedTxn txn;
}

class Ignored extends ParseResult {
  const Ignored();
}

class NeedsReview extends ParseResult {
  const NeedsReview(this.reason);
  final String reason;
}

abstract class SmsParser {
  ParseResult parse(String body, DateTime receivedAt);
}

int toCents(String amount) {
  final parts = amount.replaceAll(',', '').split('.');
  final cents = parts.length > 1 ? parts[1].padRight(2, '0') : '0';
  return int.parse(parts[0]) * 100 + int.parse(cents);
}