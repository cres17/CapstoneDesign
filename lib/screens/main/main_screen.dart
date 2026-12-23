import 'dart:math' as math;

import 'package:capstone_porj/screens/call_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../constants/app_colors.dart';
import '../../services/prediction_storage_service.dart';
import '../../widgets/hearts.dart';
import '../../widgets/soft/couple_stage.dart';
import '../../widgets/soft/soft_motion.dart';
import '../../widgets/soft/soft_panel.dart';
import '../../widgets/soft/soft_shapes.dart';
import '../../widgets/soft_card.dart';
import '../analysis/analysis_screen.dart';
import '../chat/chat_screen.dart';
import '../date_recommendation/date_recommendation_screen.dart';
import '../prediction/prediction_screen.dart';
import '../settings/settings_screen.dart';
import '../video_call/video_call_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  /// 통화내역에서 고른, 장소를 함께 찾을 상대. 메뉴로 들어가면 null이다.
  int? _placePartner;

  void _select(int index, {int? placePartner}) => setState(() {
    _selectedIndex = index;
    _placePartner = placePartner;
  });

  Widget _buildPage() => switch (_selectedIndex) {
    1 => CallHistoryScreen(
      onOpenPlaces: (partnerId) => _select(2, placePartner: partnerId),
    ),
    2 => DateRecommendationScreen(partnerId: _placePartner),
    3 => const ChatScreen(),
    4 => const SettingsScreen(),
    _ => const MainHomePage(),
  };

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      // 홈은 아래가 흰 바탕이라 메뉴의 둥근 모서리 뒤도 흰색이어야 한다
      backgroundColor: _selectedIndex == 0 ? Colors.white : AppColors.lavender,
      body: AnimatedSwitcher(
        duration: still ? Duration.zero : const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder:
            (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.03),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
        child: KeyedSubtree(
          key: ValueKey(_selectedIndex),
          child: _buildPage(),
        ),
      ),
      bottomNavigationBar: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            HapticFeedback.selectionClick();
            _select(index);
          },
          destinations: const [
            _Destination('home', '홈'),
            _Destination('history', '통화내역'),
            _Destination('place', '데이트 장소'),
            _Destination('chat', '채팅'),
            _Destination('settings', '설정'),
          ],
        ),
      ),
    );
  }
}

/// 고르면 채워진 보라 아이콘이 톡 튀어나오는 하단 메뉴.
class _Destination extends StatelessWidget {
  const _Destination(this.icon, this.label);

  final String icon;
  final String label;

  @override
  Widget build(BuildContext context) => NavigationDestination(
    icon: SvgPicture.asset('assets/icons/$icon.svg', width: 27, height: 27),
    selectedIcon: Appear.pop(
      origin: Alignment.bottomCenter,
      child: SvgPicture.asset(
        'assets/icons/$icon-on.svg',
        width: 27,
        height: 27,
      ),
    ),
    label: label,
  );
}

class MainHomePage extends StatefulWidget {
  const MainHomePage({super.key});

  @override
  State<MainHomePage> createState() => _MainHomePageState();
}

class _MainHomePageState extends State<MainHomePage> {
  final _stage = GlobalKey<CoupleStageState>();
  int? _lastScore;

  @override
  void initState() {
    super.initState();
    _loadLastScore();
  }

  Future<void> _loadLastScore() async {
    final predictions = await PredictionStorageService.loadPredictions();
    final scores = predictions
        .map((prediction) => int.tryParse('${prediction['result']}'))
        .whereType<int>();
    if (mounted) setState(() => _lastScore = scores.firstOrNull);
  }

  void _open(Widget screen) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _call() => Navigator.push(
    context,
    // 두 사람이 같은 자리에서 이어지도록 화면은 겹쳐 바뀌기만 한다
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => const VideoCallScreen(),
      transitionsBuilder:
          (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: LayoutBuilder(
        builder:
            (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: WavePanel(
                          child: SafeArea(bottom: false, child: _buildCall()),
                        ),
                      ),
                      _buildShortcuts(),
                    ],
                  ),
                ),
              ),
            ),
      ),
    );
  }

  Widget _buildCall() {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SvgPicture.asset(
              'assets/brand/daon-lockup.svg',
              height: 40,
              semanticsLabel: 'Daon',
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '랜덤 소개팅 시작하기',
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(fontSize: 26),
                ),
                const SizedBox(height: 4),
                Text(
                  '얼굴을 가린 상태에서 대화를 시작해보세요',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(fontSize: 15.5),
                ),
                const SizedBox(height: 14),
                CoupleStage(key: _stage, onCall: _call),
              ],
            ),
          ),
          Squish(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(64, 60),
                textStyle: text.labelLarge?.copyWith(fontSize: 18),
              ),
              onPressed: () => _stage.currentState?.start(),
              icon: const Icon(Icons.videocam_outlined, size: 26),
              label: const Text('상대방과 연결하기'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcuts() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Shortcut(
                background: AppColors.lavender,
                icon: const _TalkIcon(),
                title: '대화 분석',
                caption: '통화별 분석 보기',
                onTap: () => _open(const AnalysisScreen()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Shortcut(
                background: AppColors.bubble,
                icon: MiniHeart(
                  size: 48,
                  level: (_lastScore ?? 50) / 100,
                  emptyColor: Colors.white,
                  live: true,
                ),
                title: '호감도 예측',
                caption:
                    _lastScore == null ? '아직 결과가 없어요' : '최근 점수 $_lastScore',
                onTap: () => _open(const PredictionScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 주고받는 말풍선. 큰 쪽의 점들이 차례로 움직인다.
class _TalkIcon extends StatelessWidget {
  const _TalkIcon();

  @override
  Widget build(BuildContext context) => SoftCanvas(
    size: const Size(52, 46),
    onPaint: (canvas, _, t) {
      canvas
        ..drawPath(
          blobPath(const Offset(20, 17), 18, 14, t, seed: 1),
          Paint()..color = AppColors.primary,
        )
        ..drawPath(
          blobPath(const Offset(38, 33), 12.5, 10, t, wobble: 0.07, seed: 4),
          Paint()..color = AppColors.pink,
        );
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(13.0 + 7 * i, 17 + 1.6 * math.sin(t * 3 - i * 0.8)),
          2.2,
          Paint()..color = Colors.white,
        );
      }
    },
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.background,
    required this.icon,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  final Color background;
  final Widget icon;
  final String title;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
      color: background,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 46, child: Center(widthFactor: 1, child: icon)),
          const SizedBox(height: 10),
          Text(title, style: text.titleMedium),
          Text(caption, style: text.bodySmall),
        ],
      ),
    );
  }
}
