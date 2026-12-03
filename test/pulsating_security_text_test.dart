import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/widgets/app_footer.dart';

const _label = '256-Bit SSL Encryption • Secured by Cloudflare';

void main() {
  Widget onScreen({required bool reduceMotion}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(800, 600), disableAnimations: reduceMotion),
          child: const Scaffold(body: Center(child: PulsatingSecurityText())),
        ),
      );

  testWidgets('pulses while on screen', (tester) async {
    await tester.pumpWidget(onScreen(reduceMotion: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_label), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('stays still when the device asks for reduced motion', (tester) async {
    await tester.pumpWidget(onScreen(reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_label), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('pauses when scrolled out of view and resumes when scrolled back', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          controller: controller,
          child: const Column(children: [
            SizedBox(height: 3000),
            PulsatingSecurityText(),
            SizedBox(height: 100),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    // Far below the fold: nothing should be redrawing.
    expect(tester.binding.hasScheduledFrame, isFalse);

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_label), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue);

    controller.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
