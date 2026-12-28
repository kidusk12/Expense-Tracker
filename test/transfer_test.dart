import 'package:expense_tracker/matching/transfer_matcher.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> row(int id, String direction, String provider,
        {String from = '', int time = 0}) =>
    {
      'id': id,
      'account_id': provider == 'CBE' ? 1 : 2,
      'provider': provider,
      'number': '1111',
      'direction': direction,
      'amount_cents': 80000,
      'occurred_at': time,
      'counterparty': from,
    };

void main() {
  final out = row(1, 'outgoing', 'CBE');
  final into = row(2, 'incoming', 'Telebirr',
      from: 'Commercial Bank of Ethiopia');

  test('bank to wallet is sure', () {
    expect(findTransfers([out, into]).single.sure, isTrue);
  });

  test('without proof it asks', () {
    final r = findTransfers([out, row(2, 'incoming', 'Telebirr')]);
    expect(r.single.sure, isFalse);
  });

  test('far apart is not a transfer', () {
    final late = row(2, 'incoming', 'Telebirr', time: 3600000);
    expect(findTransfers([out, late]), isEmpty);
  });
}