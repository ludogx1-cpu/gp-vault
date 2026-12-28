import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/widgets/gpaws_ad_button.dart';

void main() {
  test('the ad offer says exactly what the player gets', () {
    expect(gpawsAdLabel(5), 'Watch an ad for 5 GPAWS');
  });

  testWidgets('no ad is offered where rewarded ads are not supported', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GpawsAdButton())));
    await tester.pump();
    expect(find.byType(OutlinedButton), findsNothing);
  });
}
