import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/widgets/gpaws_ad_button.dart';
import 'package:gp_faucet/widgets/pet/pet_tabs_widget.dart';

void main() {
  test('the ad offer says exactly what the player gets', () {
    expect(gpawsAdLabel(5), 'Watch an ad for 5 GPAWS');
  });

  testWidgets('no ad is offered where rewarded ads are not supported', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: GpawsAdButton())));
    await tester.pump();
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('GPAWS balls are sold for GPAWS and promise no DOGE', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final bought = <String, int>{};
    var paidBalls = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PetTabsWidget(
          data: const PetTabsData(
            stage: 'baby',
            isDark: false,
            ownedAccessories: [],
            equippedAccessories: [],
            ownedTricks: [],
            ownedConsumables: {},
            ownedBalls: ['white'],
            equippedBall: 'white',
          ),
          callbacks: PetTabsCallbacks(
            onEquipAccessory: (_, _) {},
            onBuyAccessory: (_, _) {},
            onUseConsumable: (_) {},
            onBuyConsumable: (_, _) {},
            onEquipBall: (_) {},
            onBuyBall: (_, _) => paidBalls++,
            onBuyGpawsBall: (color, gpaws) => bought[color] = gpaws,
            onPerformTrick: (_) {},
            onBuyTrick: (_, _) {},
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Balls'));
    await tester.pumpAndSettle();

    for (final (name, color, price) in [('Golden Ball', 'gold', 25), ('Pink Ball', 'pink', 50), ('Mint Ball', 'mint', 100)]) {
      await tester.dragUntilVisible(find.text(name), find.byType(ListView), const Offset(0, -40));
      await tester.pumpAndSettle();
      final tile = find.ancestor(of: find.text(name), matching: find.byType(ListTile));
      expect(find.descendant(of: tile, matching: find.text('$price GPAWS\nJust for fun | 1 XP')), findsOneWidget);
      await tester.tap(find.descendant(of: tile, matching: find.text('Buy')));
      expect(bought[color], price);
    }
    expect(paidBalls, 0);
  });
}
