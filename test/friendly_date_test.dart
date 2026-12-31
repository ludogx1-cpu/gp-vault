import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/src/friendly_date.dart';

void main() {
  test('writes dates day first, with the month in words', () {
    expect(friendlyDate(DateTime(2026, 12, 28)), '28 December 2026');
    expect(friendlyDate(DateTime(2027, 1, 4)), '4 January 2027');
  });
}
