import 'package:capstone_porj/screens/call_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../constants/app_colors.dart';
import '../../services/prediction_storage_service.dart';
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected:
            (index) => setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_rounded),
            selectedIcon: Icon(Icons.watch_later_rounded),
            label: '통화내역',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_on_outlined),
            selectedIcon: Icon(Icons.location_on_rounded),
            label: '데이트 장소',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: '채팅',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_rounded),
            label: '설정',
          ),
        ],
      ),
    );
  }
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

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder:
            (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SvgPicture.asset(
                          'assets/brand/daon-lockup.svg',
                          height: 40,
                          semanticsLabel: 'Daon',
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '랜덤 소개팅 시작하기',
                            textAlign: TextAlign.center,
                            style: text.headlineSmall?.copyWith(fontSize: 26),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '얼굴을 가린 상태에서 대화를 시작해보세요',
                            textAlign: TextAlign.center,
                            style: text.bodySmall?.copyWith(fontSize: 15.5),
                          ),
                          const SizedBox(height: 26),
                          const Center(child: _CallCircle()),
                          const SizedBox(height: 28),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(64, 60),
                              textStyle: text.labelLarge?.copyWith(
                                fontSize: 18,
                              ),
                            ),
                            onPressed: () => _open(const VideoCallScreen()),
                            icon: const Icon(Icons.videocam_outlined, size: 26),
                            label: const Text('상대방과 연결하기'),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _Shortcut(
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
                                icon: MiniHeart(
                                  size: 46,
                                  level: (_lastScore ?? 50) / 100,
                                ),
                                title: '호감도 예측',
                                caption:
                                    _lastScore == null
                                        ? '아직 결과가 없어요'
                                        : '최근 점수 $_lastScore',
                                onTap: () => _open(const PredictionScreen()),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }
}

class _CallCircle extends StatelessWidget {
  const _CallCircle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      height: 200,
      padding: const EdgeInsets.all(23),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFFE6D3F4),
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primary,
        ),
        child: Icon(Icons.videocam_outlined, size: 80, color: Colors.white),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.title,
    required this.caption,
    required this.onTap,
  });

  final Widget icon;
  final String title;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SoftCard(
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
