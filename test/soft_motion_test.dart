import 'package:capstone_porj/widgets/hearts.dart';
import 'package:capstone_porj/widgets/soft/couple_stage.dart';
import 'package:capstone_porj/widgets/soft/middle_point_stage.dart';
import 'package:capstone_porj/widgets/soft/soft_shapes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/screen_fixture.dart';

void main() {
  test('걸음은 제자리에서 시작해 만난 자리에서 끝나고 중간에 튀지 않는다', () {
    expect(Walk.at(0).progress, 0);
    expect(Walk.at(Walk.together).progress, closeTo(1, 0.001));
    expect(Walk.at(Walk.together).hop, closeTo(0, 0.001));
    var before = Walk.at(0);
    for (var frame = 1; frame <= 120; frame++) {
      final now = Walk.at(frame / 60);
      expect((now.progress - before.progress).abs(), lessThan(0.05));
      expect((now.hop - before.hop).abs(), lessThan(3));
      expect((now.lean - before.lean).abs(), lessThan(0.03));
      expect((now.squash - before.squash).abs(), lessThan(0.05));
      before = now;
    }
  });

  testWidgets('여러 번 눌러도 두 사람이 만난 뒤 통화를 한 번만 시작한다', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      app(
        Center(child: CoupleStage(onCall: () => calls++)),
        tab: true,
        animate: true,
      ),
    );
    await tester.tap(find.byType(CoupleStage));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byType(CoupleStage));
    await tester.pump(const Duration(milliseconds: 900));
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, 1);

    // 통화 화면에서 돌아오면 다시 시작할 수 있다
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(CoupleStage));
    await tester.pump(Walk.duration);
    expect(calls, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('사람을 누르면 뛰기만 하고 통화를 시작하지 않는다', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      app(
        Center(child: CoupleStage(onCall: () => calls++)),
        tab: true,
        animate: true,
      ),
    );
    final stage = tester.getRect(find.byType(CoupleStage));
    await tester.tapAt(stage.centerLeft + const Offset(50, 0));
    await tester.tapAt(stage.centerRight - const Offset(50, 0));
    for (var time = 0; time < 2000; time += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('애니메이션을 줄이도록 설정하면 기다리지 않고 멈춘 그림만 그린다', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      app(Center(child: CoupleStage(onCall: () => calls++)), tab: true),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.tap(find.byType(CoupleStage));
    await tester.pump();
    expect(calls, 1);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('하트와 핀을 만져도 움직임이 멈추거나 깨지지 않는다', (tester) async {
    Widget screen({required int score, required bool searching}) => app(
      ListView(
        children: [
          HeartGauge(score: score),
          MiddlePointStage(searching: searching, partnerName: '노을'),
        ],
      ),
      tab: true,
      animate: true,
    );
    Future<void> play(int milliseconds) async {
      for (var time = 0; time < milliseconds; time += 16) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(screen(score: 62, searching: false));
    await play(400);
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byType(HeartGauge));
      await play(48);
    }
    await tester.drag(find.byType(HeartGauge), const Offset(160, 0));
    await tester.tap(find.byType(MiddlePointStage));
    await play(400);
    await tester.pumpWidget(screen(score: 0, searching: true));
    await play(MiddlePointStage.arrival.inMilliseconds + 400);
    await tester.pumpWidget(screen(score: 100, searching: false));
    await play(1600);
  });
}
