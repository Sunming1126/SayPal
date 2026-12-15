import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saypal/features/chat/widgets/chat_composer.dart';

final _mic = find.byKey(const ValueKey('voice-mic-button'));
final _header = find.byKey(const ValueKey('recording-limit'));

class _Composer {
  _Composer(this.tester);

  final WidgetTester tester;
  final input = TextEditingController();
  final actions = <String>[];
  late StateSetter rebuild;
  bool ready = true;
  bool recording = false;
  String? header;

  Future<void> open({bool tapToRecord = true}) async {
    addTearDown(input.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return ChatComposer(
                  input: input,
                  maxTextLength: 1500,
                  tapToRecord: tapToRecord,
                  cancelBySlidingUp: true,
                  recording: recording,
                  ready: ready,
                  voiceHeader: header == null
                      ? null
                      : Text(header!, key: const ValueKey('recording-limit')),
                  onMicStart: () => record('start'),
                  onMicRelease: () => record('send'),
                  onMicCancel: () => record('cancel'),
                  onSendText: (_) {},
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  void record(String event) {
    actions.add(event);
    rebuild(() => recording = event == 'start');
  }

  Future<TestGesture> hold() async {
    final pointer = await tester.startGesture(tester.getCenter(_mic));
    await tester.pump(kLongPressTimeout);
    await tester.pump();
    return pointer;
  }
}

void main() {
  testWidgets(
    'voice header is centered above a stable mic and hidden for text',
    (tester) async {
      final page = _Composer(tester);
      await page.open();
      final center = tester.getCenter(find.byIcon(Icons.mic_rounded));
      page.rebuild(() => page.header = '本题限时 2:00');
      await tester.pump();
      expect(tester.getCenter(find.byIcon(Icons.mic_rounded)), center);
      expect(tester.getCenter(_header).dx, closeTo(center.dx, .1));
      expect(tester.getTopLeft(_mic).dy - tester.getBottomLeft(_header).dy, 4);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('chat-voice-composer')),
          matching: _header,
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('voice-switch-text-button')));
      await tester.pump();
      expect(_header, findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(_header, findsNothing);
      await tester.tap(find.byKey(const ValueKey('voice-switch-mic-button')));
      await tester.pumpAndSettle();
      expect(_header, findsOneWidget);
      expect(tester.getCenter(find.byIcon(Icons.mic_rounded)), center);
    },
  );

  testWidgets('Part 2 accepts two taps or one hold without duplicate events', (
    tester,
  ) async {
    final page = _Composer(tester);
    await page.open();
    expect(find.text('点击开始陈述'), findsOneWidget);
    await tester.tap(_mic);
    await tester.pump();
    expect(page.actions, ['start']);
    expect(find.text('点击结束陈述'), findsOneWidget);
    await tester.tap(_mic);
    await tester.pump();
    expect(page.actions, ['start', 'send']);

    final finger = await page.hold();
    expect(find.text('松手发送'), findsOneWidget);
    expect(page.actions, ['start', 'send', 'start']);
    page.rebuild(() => page.header = '剩余 1:59');
    await tester.pump();
    expect(find.text('松手发送'), findsOneWidget);
    await finger.up();
    await tester.pump();
    expect(page.actions, ['start', 'send', 'start', 'send']);
    expect(find.text('点击开始陈述'), findsOneWidget);
  });

  testWidgets('a held long turn cancels on slide or pointer interruption', (
    tester,
  ) async {
    final page = _Composer(tester);
    await page.open();
    final finger = await page.hold();
    await finger.moveBy(const Offset(0, -65));
    await tester.pump();
    await finger.up();
    await tester.pump();
    expect(page.actions, ['start', 'cancel']);
    final interrupted = await page.hold();
    await interrupted.cancel();
    await tester.pump();
    expect(page.actions, ['start', 'cancel', 'start', 'cancel']);
  });

  testWidgets('release after automatic submission cannot send another turn', (
    tester,
  ) async {
    final page = _Composer(tester);
    await page.open();
    final finger = await page.hold();
    page.rebuild(() {
      page.ready = false;
      page.recording = false;
    });
    await tester.pump();
    expect(find.text('松手发送'), findsNothing);
    page.rebuild(() => page.ready = true);
    await tester.pump();
    await finger.up();
    await tester.pump();
    expect(page.actions, ['start']);
    await tester.tap(_mic);
    await tester.pump();
    expect(page.actions, ['start', 'start']);
  });

  testWidgets(
    'a tap to stop cannot start a new turn if the recording just expired',
    (tester) async {
      final page = _Composer(tester);
      await page.open();
      await tester.tap(_mic);
      await tester.pump();
      final finger = await tester.startGesture(tester.getCenter(_mic));
      page.rebuild(() => page.recording = false);
      await tester.pump();
      await finger.up();
      await tester.pump();
      expect(page.actions, ['start']);
    },
  );

  testWidgets(
    'normal voice mode remains hold-only and disabled taps are ignored',
    (tester) async {
      final page = _Composer(tester);
      await page.open(tapToRecord: false);
      expect(find.text('按住说英语'), findsOneWidget);
      expect(_header, findsNothing);
      await tester.tap(_mic);
      expect(page.actions, isEmpty);
      final finger = await page.hold();
      expect(find.text('松手发送'), findsOneWidget);
      await finger.up();
      await tester.pump();
      expect(page.actions, ['start', 'send']);
      page.rebuild(() => page.ready = false);
      await tester.pump();
      await tester.longPress(_mic);
      expect(page.actions, ['start', 'send']);
    },
  );
}
