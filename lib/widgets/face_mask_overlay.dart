import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/webrtc_face_detection.dart';
import '../utils/app_log.dart';

/// 상대 영상 위를 덮어 얼굴을 가린다.
///
/// 원본 영상이 보이지 않도록 항상 불투명하게 덮는다.
/// - 아직 얼굴을 확인한 장면이 없거나 마스크를 읽지 못했으면 안내 화면으로 덮는다.
/// - 장면에서 얼굴을 찾지 못했으면 그 장면을 흐리게 보여 준다.
/// - 얼굴을 찾았으면 얼굴마다 마스크를 씌운다.
class FaceMaskOverlay extends StatefulWidget {
  const FaceMaskOverlay({
    super.key,
    required this.frame,
    this.maskImage,
    this.maskAssetPath = 'assets/images/default_mask.png',
  });

  final DetectedFrame? frame;

  /// 지정하지 않으면 [maskAssetPath]에서 읽는다.
  final ui.Image? maskImage;
  final String maskAssetPath;

  @override
  State<FaceMaskOverlay> createState() => _FaceMaskOverlayState();
}

class _FaceMaskOverlayState extends State<FaceMaskOverlay> {
  ui.Image? _loadedMask;

  @override
  void initState() {
    super.initState();
    if (widget.maskImage == null) _loadMask();
  }

  Future<void> _loadMask() async {
    try {
      final data = await rootBundle.load(widget.maskAssetPath);
      final image = await decodeImageFromList(data.buffer.asUint8List());
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _loadedMask = image);
    } catch (error) {
      appLog('마스크 이미지를 읽지 못함: ${error.runtimeType}');
    }
  }

  @override
  void dispose() {
    _loadedMask?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frame = widget.frame;
    final mask = widget.maskImage ?? _loadedMask;
    if (frame == null || mask == null) return const _FaceCover();
    return CustomPaint(
      painter: FaceMaskPainter(
        image: frame.image,
        faces: frame.faces,
        mask: mask,
      ),
      size: Size.infinite,
    );
  }
}

class _FaceCover extends StatelessWidget {
  const _FaceCover();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF1E1A24),
      child: Center(
        child: Text(
          '상대 얼굴을 가리고 있어요',
          style: TextStyle(color: Colors.white70, fontSize: 16),
        ),
      ),
    );
  }
}

class FaceMaskPainter extends CustomPainter {
  const FaceMaskPainter({
    required this.image,
    required this.faces,
    required this.mask,
  });

  final ui.Image image;
  final List<Rect> faces;
  final ui.Image mask;

  /// 얼굴 위치를 모르면 장면 전체를 흐리게 그린다.
  bool get isBlurred => faces.isEmpty;

  /// 이미지 좌표의 얼굴 영역을 화면 좌표로 바꾸고, 가장자리가 드러나지 않게 조금 넓힌다.
  static Rect maskRect(Rect face, Size imageSize, Size canvasSize) {
    final scaleX = canvasSize.width / imageSize.width;
    final scaleY = canvasSize.height / imageSize.height;
    final rect = Rect.fromLTRB(
      face.left * scaleX,
      face.top * scaleY,
      face.right * scaleX,
      face.bottom * scaleY,
    );
    return Rect.fromCenter(
      center: rect.center,
      width: rect.width * 1.2,
      height: rect.height * 1.2,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final imageSize = Size(image.width.toDouble(), image.height.toDouble());
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = const Color(0xFF1E1A24));
    canvas.drawImageRect(
      image,
      Offset.zero & imageSize,
      bounds,
      isBlurred
          ? (Paint()
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: 28,
              sigmaY: 28,
              tileMode: TileMode.clamp,
            ))
          : Paint(),
    );
    final maskSource =
        Offset.zero & Size(mask.width.toDouble(), mask.height.toDouble());
    for (final face in faces) {
      canvas.drawImageRect(
        mask,
        maskSource,
        maskRect(face, imageSize, size),
        Paint(),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FaceMaskPainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.mask != mask ||
      oldDelegate.faces != faces;
}
