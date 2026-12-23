import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/app_log.dart';

/// 상대 영상의 한 장면과 그 장면에서 찾은 얼굴 위치(이미지 픽셀 기준).
///
/// 얼굴 위치와 이미지를 함께 전달해 서로 다른 장면이 섞이지 않게 한다.
class DetectedFrame {
  const DetectedFrame({required this.image, required this.faces});

  final ui.Image image;
  final List<Rect> faces;
}

/// [RepaintBoundary]로 그려진 상대 영상을 일정 간격으로 캡처해 얼굴을 찾는다.
class WebRTCFaceDetection {
  WebRTCFaceDetection()
    : _detector = FaceDetector(
        options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate),
      );

  final FaceDetector _detector;
  final _frames = StreamController<DetectedFrame>.broadcast();
  Timer? _timer;
  File? _capture;
  bool _detecting = false;

  /// 받은 쪽이 이미지를 다 쓴 뒤 `dispose`한다.
  Stream<DetectedFrame> get frames => _frames.stream;

  void start(
    GlobalKey boundaryKey, {
    Duration interval = const Duration(milliseconds: 500),
  }) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (_) => _detect(boundaryKey));
  }

  void stop() => _timer?.cancel();

  Future<void> _detect(GlobalKey boundaryKey) async {
    if (_detecting) return;
    final boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    _detecting = true;
    ui.Image? image;
    try {
      image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;
      final file = _capture ??= File(
        '${(await getTemporaryDirectory()).path}/remote_frame_${identityHashCode(this)}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      final faces = await _detector.processImage(
        InputImage.fromFilePath(file.path),
      );
      if (_frames.isClosed || !_frames.hasListener) return;
      _frames.add(
        DetectedFrame(
          image: image,
          faces: [for (final face in faces) face.boundingBox],
        ),
      );
      image = null; // 받은 쪽이 정리한다
    } catch (error) {
      appLog('얼굴 감지 실패: ${error.runtimeType}');
    } finally {
      image?.dispose();
      _detecting = false;
    }
  }

  Future<void> dispose() async {
    _timer?.cancel();
    await _frames.close();
    await _detector.close();
    // 상대 얼굴이 담긴 캡처를 기기에 남기지 않는다
    try {
      final file = _capture;
      if (file != null && await file.exists()) await file.delete();
    } catch (error) {
      appLog('캡처 파일을 지우지 못함: ${error.runtimeType}');
    }
  }
}
