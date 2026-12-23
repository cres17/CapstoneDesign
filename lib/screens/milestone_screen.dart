import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/partner_avatar.dart';
import '../widgets/portrait_pair.dart';
import '../widgets/soft/soft_motion.dart';

/// 단계가 오른 화면에서 고른 다음 할 일.
enum MilestoneChoice { photo, chat, places }

/// 두 사람이 서로 동의해 다음 단계로 넘어간 순간.
///
/// 사진 공개(2)면 눈가리개가 한 사람씩 풀리며 사진이 드러나고,
/// 데이트(3)면 두 사람이 다가서며 말풍선이 뜬다.
class MilestoneScreen extends StatefulWidget {
  const MilestoneScreen({
    super.key,
    required this.me,
    required this.partnerId,
    required this.partnerName,
    required this.step,
  });

  final MyPhoto me;
  final int partnerId;
  final String partnerName;
  final int step;

  /// 사진을 이만큼 기다려도 못 받으면 그림 속 얼굴로 진행한다.
  static const photoWait = Duration(seconds: 3);

  @override
  State<MilestoneScreen> createState() => _MilestoneScreenState();
}

class _MilestoneScreenState extends State<MilestoneScreen>
    with SingleTickerProviderStateMixin {
  /// 화면이 뜨고 나서 움직이기까지, 그리고 내 다음에 상대가 시작하기까지의 시간
  static const _begins = 0.45;
  static const _between = 0.28;

  late final bool _photos = widget.step == 2;

  /// 둘 다 드러나 점이 터지는 때와 글이 떠오르는 때
  late final double _burstAt = _photos ? 1.65 : 0.9;
  late final double _wordsAt = _photos ? 1.5 : 0.8;
  late final double _length = _burstAt + 1;

  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_length * 1000).round()),
  )..addListener(_feel);
  Timer? _deadline;
  bool _prepared = false;
  bool _felt = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) return;
    _prepared = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    // 사진을 다 받은 뒤에 시작해야 드러나는 순간에 비어 있지 않다
    _deadline = Timer(MilestoneScreen.photoWait, _play);
    final photos = [
      profileImage(userId: widget.me.userId, file: widget.me.file),
      profileImage(userId: widget.partnerId),
    ];
    Future.wait([
      for (final photo in photos)
        if (photo != null) precacheImage(photo, context, onError: (_, _) {}),
    ]).whenComplete(_play);
  }

  void _play() {
    _deadline?.cancel();
    if (mounted && _controller.isDismissed) _controller.forward();
  }

  void _feel() {
    if (_felt || _controller.value * _length < _burstAt) return;
    _felt = true;
    HapticFeedback.mediumImpact();
  }

  @override
  void dispose() {
    _deadline?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Widget _buildPortraits(double seconds) {
    final since = seconds - _begins;
    return PortraitPair(
      me: widget.me,
      partnerId: widget.partnerId,
      partnerName: widget.partnerName,
      mine: _photos ? Portrait.opening(since) : Portrait.open,
      theirs: _photos ? Portrait.opening(since - _between) : Portrait.open,
      closer:
          _photos
              ? 0
              : 16 *
                  Curves.easeInOutCubic.transform(
                    ((seconds - 0.2) / 0.7).clamp(0.0, 1.0),
                  ),
      foreground: _MomentPainter(
        burst: seconds - _burstAt,
        bubble:
            _photos
                ? 0
                : Curves.easeOutBack.transform(
                  ((seconds - _burstAt) / 0.35).clamp(0.0, 1.0),
                ),
      ),
    );
  }

  Widget _buildWords() {
    final text = Theme.of(context).textTheme;
    final (title, detail) =
        _photos
            ? ('서로의 사진이\n공개됐어요', '이제 ${widget.partnerName}님의 얼굴을 볼 수 있어요')
            : ('서로 데이트에\n동의했어요', '둘만의 채팅방이 열렸어요');
    Widget button(String label, MilestoneChoice? choice, {bool quiet = false}) =>
        Squish(
          child: FilledButton(
            style: quiet ? AppTheme.quietButton(Colors.white) : null,
            onPressed: () => Navigator.pop(context, choice),
            child: Text(label),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: text.headlineSmall?.copyWith(fontSize: 26, height: 1.35),
          ),
        ),
        const SizedBox(height: 6),
        Text(detail, textAlign: TextAlign.center, style: text.bodySmall),
        const SizedBox(height: 26),
        if (_photos) ...[
          button('확인', null),
          const SizedBox(height: 10),
          button('사진 크게 보기', MilestoneChoice.photo, quiet: true),
        ] else ...[
          button('채팅하기', MilestoneChoice.chat),
          const SizedBox(height: 10),
          button('데이트 장소 찾기', MilestoneChoice.places, quiet: true),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.lavender,
    body: SafeArea(
      child: LayoutBuilder(
        builder:
            (_, box) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, box.maxHeight - 40),
                  minWidth: double.infinity,
                ),
                child: AnimatedBuilder(
                  animation: _controller,
                  child: _buildWords(),
                  builder: (_, words) {
                    final seconds = _controller.value * _length;
                    final shown = Curves.easeOutCubic.transform(
                      ((seconds - _wordsAt) / 0.4).clamp(0.0, 1.0),
                    );
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildPortraits(seconds),
                        const SizedBox(height: 28),
                        IgnorePointer(
                          ignoring: shown < 1,
                          child: Opacity(
                            opacity: shown,
                            child: Transform.translate(
                              offset: Offset(0, 18 * (1 - shown)),
                              child: words,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
      ),
    ),
  );
}

/// 둘 다 드러난 순간에 퍼지는 점과, 채팅방이 열렸다는 말풍선.
class _MomentPainter extends CustomPainter {
  const _MomentPainter({required this.burst, required this.bubble});

  /// 점이 터진 뒤 지난 시간. 0과 1 사이에만 그린다.
  final double burst;

  /// 말풍선의 크기
  final double bubble;

  static const _colors = [
    AppColors.primary,
    AppColors.pink,
    AppColors.pinkSoft,
    Color(0xFFB98ADB),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (burst > 0 && burst < 1) {
      const count = 14;
      final distance = 60 + burst * 120;
      for (var i = 0; i < count; i++) {
        final angle = 2 * math.pi * i / count + 0.2;
        canvas.drawCircle(
          PortraitPair.middle +
              Offset(
                math.cos(angle) * distance * 1.25,
                math.sin(angle) * distance * 0.9,
              ),
          4.5 * (1 - burst * 0.5),
          Paint()
            ..color = _colors[i % _colors.length].withValues(alpha: 1 - burst),
        );
      }
    }
    if (bubble <= 0) return;
    final fill = Paint()..color = AppColors.primary;
    canvas
      ..save()
      ..translate(PortraitPair.middle.dx, 28)
      ..scale(bubble)
      ..drawRRect(
        RRect.fromLTRBR(-34, -24, 34, 20, const Radius.circular(20)),
        fill,
      )
      ..drawPath(
        Path()
          ..moveTo(-8, 16)
          ..lineTo(-14, 32)
          ..lineTo(8, 18)
          ..close(),
        fill,
      );
    for (final x in const [-13.0, 0.0, 13.0]) {
      canvas.drawCircle(Offset(x, -2), 4, Paint()..color = Colors.white);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MomentPainter old) =>
      old.burst != burst || old.bubble != bubble;
}
