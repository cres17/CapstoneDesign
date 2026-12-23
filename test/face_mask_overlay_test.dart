import 'dart:ui' as ui;

import 'package:capstone_porj/services/webrtc_face_detection.dart';
import 'package:capstone_porj/widgets/face_mask_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// 이미지 디코딩은 엔진에서 끝나므로 가짜 시계 밖에서 기다린다
Future<ui.Image> testImage(WidgetTester tester, int width, int height) async =>
    (await tester.runAsync(
      () => createTestImage(width: width, height: height, cache: false),
    ))!;

void main() {
  Future<FaceMaskPainter?> pumpOverlay(
    WidgetTester tester,
    DetectedFrame? frame, {
    bool withMask = true,
  }) async {
    final mask = await testImage(tester, 10, 10);
    addTearDown(mask.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.expand(
          child: FaceMaskOverlay(
            frame: frame,
            maskImage: withMask ? mask : null,
            maskAssetPath: 'assets/images/missing.png',
          ),
        ),
      ),
    );
    await tester.pump();
    final painted = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is FaceMaskPainter,
    );
    if (painted.evaluate().isEmpty) return null;
    return tester.widget<CustomPaint>(painted).painter as FaceMaskPainter;
  }

  testWidgets('확인한 장면이 없거나 마스크를 못 읽으면 영상을 덮는다', (tester) async {
    expect(await pumpOverlay(tester, null), isNull);
    expect(find.text('상대 얼굴을 가리고 있어요'), findsOneWidget);

    final image = await testImage(tester, 100, 200);
    addTearDown(image.dispose);
    final frame = DetectedFrame(image: image, faces: const [Rect.zero]);
    await tester.pumpWidget(const SizedBox());
    expect(await pumpOverlay(tester, frame, withMask: false), isNull);
    expect(find.text('상대 얼굴을 가리고 있어요'), findsOneWidget);
  });

  testWidgets('얼굴을 찾지 못한 장면은 흐리게, 찾은 장면은 마스크로 그린다', (tester) async {
    final image = await testImage(tester, 100, 200);
    addTearDown(image.dispose);
    final hidden = await pumpOverlay(
      tester,
      DetectedFrame(image: image, faces: const []),
    );
    expect(hidden!.isBlurred, isTrue);

    final masked = await pumpOverlay(
      tester,
      DetectedFrame(
        image: image,
        faces: const [Rect.fromLTWH(20, 40, 30, 50)],
      ),
    );
    expect(masked!.isBlurred, isFalse);
    expect(tester.takeException(), isNull);
  });

  test('마스크는 얼굴 중심을 유지하며 화면 크기에 맞춰 조금 넓게 씌운다', () {
    final rect = FaceMaskPainter.maskRect(
      const Rect.fromLTWH(20, 40, 30, 50),
      const Size(100, 200),
      const Size(200, 800),
    );
    expect(rect.center, const Offset(70, 260));
    expect(rect.width, closeTo(72, 0.001));
    expect(rect.height, closeTo(240, 0.001));
  });
}
