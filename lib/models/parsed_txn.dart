enum Direction { incoming, outgoing }

class ParsedTxn {
  const ParsedTxn({
    required this.provider,
    required this.account,
    required this.direction,
    required this.amountCents,
    required this.occurredAt,
    this.feeCents = 0,
    this.balanceCents,
    this.reference,
    this.counterparty,
  });

  final String provider;
  final String account;
  final Direction direction;
  final int amountCents;
  final int feeCents;
  final int? balanceCents;
  final String? reference;
  final String? counterparty;
  final DateTime occurredAt;
}