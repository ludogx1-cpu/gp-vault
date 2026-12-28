import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/screens/ads/deposit_dialog.dart';

void main() {
  test('builds the payment page link for the signed-in user', () {
    expect(adDepositUrl('user1', ' 2.50 ').toString(),
        'https://goldenpaw.dog/pay/ad-balance.html#amount=2.50&uid=user1');
  });

  test('rejects amounts that are not a positive USDT amount', () {
    for (final amount in ['', '0', '0.00', '-5', 'abc', '5&uid=other', '1e9', '1,5']) {
      expect(adDepositUrl('user1', amount), isNull, reason: amount);
    }
  });

  test('needs a signed-in user', () {
    expect(adDepositUrl(null, '5'), isNull);
  });
}
