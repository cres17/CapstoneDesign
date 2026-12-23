import 'package:capstone_porj/screens/call_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../constants/app_colors.dart';
import '../../services/prediction_storage_service.dart';
import '../../widgets/between_us.dart';
import '../../widgets/hearts.dart';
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

  static const List<Widget> _pages = [
    MainHomePage(),
    CallHistoryScreen(),
    DateRecommendationScreen(),
    ChatScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_selectedIndex],
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected:
              (index) => setState(() => _selectedIndex = index),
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

/// 고르면 채워진 보라 아이콘으로 바뀌는 하단 메뉴.
class _Destination extends StatelessWidget {
  const _Destination(this.icon, this.label);

  final String icon;
  final String label;

  @override
  Widget build(BuildContext context) => NavigationDestination(
    icon: SvgPicture.asset('assets/icons/$icon.svg', width: 27, height: 27),
    selectedIcon: SvgPicture.asset(
      'assets/icons/$icon-on.svg',
      width: 27,
      height: 27,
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

  void _call() => _open(const VideoCallScreen());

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
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: AppColors.lavender,
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(36),
                            ),
                          ),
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
    // 두 사람과 점선이 보일 자리를 남긴다
    final circle = (MediaQuery.sizeOf(context).width - 196).clamp(124.0, 188.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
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
            padding: const EdgeInsets.symmetric(vertical: 24),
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
                const SizedBox(height: 24),
                BetweenUs(
                  height: circle,
                  lineY: circle / 2,
                  child: _CallCircle(size: circle, onTap: _call),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 60),
              textStyle: text.labelLarge?.copyWith(fontSize: 18),
            ),
            onPressed: _call,
            icon: const Icon(Icons.videocam_outlined, size: 26),
            label: const Text('상대방과 연결하기'),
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
                icon: const Icon(
                  Icons.sms_rounded,
                  size: 44,
                  color: AppColors.primary,
                ),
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
                  size: 46,
                  level: (_lastScore ?? 50) / 100,
                  emptyColor: Colors.white,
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

/// 아래 버튼과 같은 동작. 큰 그림을 눌러도 통화가 시작된다.
class _CallCircle extends StatelessWidget {
  const _CallCircle({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.115),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFE6D3F4),
      ),
      child: Material(
        color: AppColors.primary,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Icon(
            Icons.videocam_outlined,
            size: size * 0.4,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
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
