import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gp_faucet/widgets/pet/pet_chat_api.dart';
import 'package:gp_faucet/widgets/pet/pet_chat_button.dart';

PetChatAllowance _left(int free, {int left = 19, int gpaws = 0}) =>
    PetChatAllowance(freeLeft: free, left: left, extraCost: 2, gpaws: gpaws);

class _FakeApi extends PetChatApi {
  _FakeApi({this.available = true, this.messages = const [], this.allowance, this.onSend});

  final bool available;
  final List<PetChatMessage> messages;
  final PetChatAllowance? allowance;
  final PetChatReply Function(String text)? onSend;
  final List<String> sent = [];
  final List<String> reported = [];
  bool forgotten = false;

  @override
  Future<PetChatStatus> status() async =>
      PetChatStatus(available: available, messages: messages, allowance: allowance ?? _left(5));

  @override
  Future<PetChatReply> send(String text) async {
    sent.add(text);
    return onSend!(text);
  }

  @override
  Future<void> forget() async => forgotten = true;

  @override
  Future<void> report(String id) async => reported.add(id);
}

const _woof = PetChatMessage(id: 'r1', fromShiba: true, text: 'Woof! My bowl is empty.');

Future<void> _pump(WidgetTester tester, _FakeApi api) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: PetChatButton(petName: 'Biscuit', api: api))));
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, _FakeApi api) async {
  await _pump(tester, api);
  await tester.tap(find.text('Talk to Biscuit'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byTooltip('Send'));
  await tester.pumpAndSettle();
}

void main() {
  test('the allowance line says what the next message costs', () {
    expect(_left(1).label, '1 free message left today');
    expect(_left(0, gpaws: 5).label, 'Next message costs 2 GPAWS. You have 5.');
    expect(_left(0, gpaws: 1).canSend, isFalse);
    expect(_left(0, left: 0, gpaws: 50).canSend, isFalse);
  });

  testWidgets('no button while the chat is switched off', (tester) async {
    await _pump(tester, _FakeApi(available: false));
    expect(find.text('Talk to Biscuit'), findsNothing);
  });

  testWidgets('sends a message, shows the reply and what is left', (tester) async {
    final api = _FakeApi(onSend: (_) => PetChatReply(message: _woof, allowance: _left(4)));
    await _open(tester, api);
    expect(find.textContaining('written by AI'), findsOneWidget);
    await _type(tester, 'Miss me?');
    expect(api.sent, ['Miss me?']);
    expect(find.text('Miss me?'), findsOneWidget);
    expect(find.text('Woof! My bowl is empty.'), findsOneWidget);
    expect(find.text('4 free messages left today'), findsOneWidget);
  });

  testWidgets('keeps the words when a message fails', (tester) async {
    final api = _FakeApi(onSend: (_) => throw const PetChatException('Your Shiba got distracted.'));
    await _open(tester, api);
    await _type(tester, 'Hello?');
    expect(find.text('Your Shiba got distracted.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Hello?');
  });

  testWidgets('cannot send without free messages or enough GPAWS', (tester) async {
    await _open(tester, _FakeApi(allowance: _left(0, gpaws: 1)));
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  testWidgets('a reply can be reported once', (tester) async {
    final api = _FakeApi(messages: const [_woof]);
    await _open(tester, api);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Report'));
    await tester.pumpAndSettle();
    expect(api.reported, ['r1']);
    expect(find.text('Reported. Thank you.'), findsOneWidget);
  });

  testWidgets('forgetting asks first, then clears the chat', (tester) async {
    final api = _FakeApi(messages: const [_woof]);
    await _open(tester, api);
    await tester.tap(find.text('Forget our chat'));
    await tester.pumpAndSettle();
    expect(api.forgotten, isFalse);
    await tester.tap(find.widgetWithText(FilledButton, 'Forget'));
    await tester.pumpAndSettle();
    expect(api.forgotten, isTrue);
    expect(find.text('Woof! My bowl is empty.'), findsNothing);
  });

  testWidgets('the real-help reply has no report button', (tester) async {
    const help = PetChatMessage(id: 'support', fromShiba: true, text: 'Call Samaritans on 116 123.');
    await _open(tester, _FakeApi(onSend: (_) => const PetChatReply(message: help, support: true)));
    await _type(tester, 'something hard');
    expect(find.text('Call Samaritans on 116 123.'), findsOneWidget);
    expect(find.text('Report'), findsNothing);
    expect(find.text('5 free messages left today'), findsOneWidget);
  });
}
