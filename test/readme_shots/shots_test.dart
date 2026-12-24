import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:capstone_porj/models/analysis_summary.dart';
import 'package:capstone_porj/models/chat.dart';
import 'package:capstone_porj/models/date_spot.dart';
import 'package:capstone_porj/screens/analysis/analysis_detail_screen.dart';
import 'package:capstone_porj/screens/analysis/analysis_screen.dart';
import 'package:capstone_porj/screens/auth/login_screen.dart';
import 'package:capstone_porj/screens/auth/signup_screen.dart';
import 'package:capstone_porj/screens/call_history_screen.dart';
import 'package:capstone_porj/screens/chat/chat_screen.dart';
import 'package:capstone_porj/screens/date_recommendation/date_recommendation_screen.dart';
import 'package:capstone_porj/screens/date_recommendation/place_detail_screen.dart';
import 'package:capstone_porj/screens/main/main_screen.dart';
import 'package:capstone_porj/screens/milestone_screen.dart';
import 'package:capstone_porj/screens/prediction/prediction_screen.dart';
import 'package:capstone_porj/screens/settings/settings_screen.dart';
import 'package:capstone_porj/screens/splash/splash_screen.dart';
import 'package:capstone_porj/widgets/soft/couple_stage.dart';
import 'package:capstone_porj/widgets/soft/middle_point_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/screen_fixture.dart' hide sharedPlace;

/// 화면 그림을 shots/ 아래에 남긴다. 비교하는 검사가 아니라 눈으로 확인하기 위한 것이다.
///
/// flutter test --update-goldens --dart-define=SCREENSHOTS=true test/screenshots
class _Photos extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client extends Fake implements HttpClient {
  @override
  set autoUncompress(bool value) {}
  @override
  // 음식 사진만 돌려준다. 상대 얼굴은 아직 받는 중인 것으로 둔다.
  Future<HttpClientRequest> getUrl(Uri url) =>
      url.host == 'tong.visitkorea.or.kr'
          ? Future.value(_Request())
          : Completer<HttpClientRequest>().future;
}

class _Request extends Fake implements HttpClientRequest {
  @override
  HttpHeaders get headers => _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response();
}

class _Headers extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _Response extends StreamView<List<int>> implements HttpClientResponse {
  _Response() : super(Stream.value(File('test/readme_shots/photos/food.jpg').readAsBytesSync()));
  @override
  int get statusCode => 200;
  @override
  int get contentLength => -1;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const foodUrl = 'https://tong.visitkorea.or.kr/a.jpg';
const sharedPlace = DateSpot(
  id: '100',
  title: '성수 작은식당',
  address: '서울특별시 성동구 서울숲길 00',
  imageUrl: foodUrl,
);

Future<void> loadPhoto(String url) {
  final done = Completer<void>();
  NetworkImage(url).resolve(ImageConfiguration.empty).addListener(ImageStreamListener(
    (_, _) => done.isCompleted ? null : done.complete(),
    onError: (error, _) {
      debugPrint('PHOTO $error');
      if (!done.isCompleted) done.complete();
    },
  ));
  return done.future;
}

void main() {
  const enabled = bool.fromEnvironment('SCREENSHOTS');

  setUpAll(() => HttpOverrides.global = _Photos());
  setUpAll(() async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final family in manifest) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(rootBundle.load(font['asset'] as String));
      }
      await loader.load();
    }
  });

  final screens = <String, Widget Function()>{
    '01-start': () => app(const SplashScreen()),
    '02-login': () => app(const LoginScreen()),
    '03-signup': () => app(const SignupScreen()),
    '04-home': () => app(const MainScreen()),
    '05-call-history':
        () => app(
          CallHistoryScreen(api: fakeApi(), loadNicknames: loadNicknames),
          tab: true,
        ),
    '06-analysis':
        () => app(
          AnalysisScreen(
            storage: FakeAnalysisStorage(),
            loadNicknames: loadNicknames,
          ),
        ),
    '07-analysis-detail':
        () => app(
          AnalysisDetailScreen(
            partner: '초여름',
            date: '2026-12-20 21:04',
            summary: AnalysisSummary.parse(summary, conversation: conversation),
            conversation: conversation,
          ),
        ),
    '07-analysis-listen':
        () => app(
          AnalysisDetailScreen(
            partner: '초여름',
            date: '2026-12-20 21:04',
            summary: AnalysisSummary.parse(summary, conversation: conversation),
            conversation: conversation,
          ),
        ),
    '08-prediction':
        () => app(const PredictionScreen(loadNicknames: loadNicknames)),
    '09-date-places':
        () => app(
          DateRecommendationScreen(
            api: fakeApi(),
            locate: () async => (latitude: 37.5, longitude: 127.0),
          ),
          tab: true,
        ),
    '09-date-start':
        () => app(DateRecommendationScreen(api: fakeApi()), tab: true),
    '10-chat-list':
        () => app(
          ChatScreen(api: fakeApi(), loadNicknames: loadNicknames),
          tab: true,
        ),
    '11-chat':
        () => app(
          Scaffold(
            backgroundColor: Colors.white,
            appBar: const ChatAppBar(nickname: '노을', partnerId: 4),
            body: ChatMessageList(
              myUserId: 1,
              partnerId: 4,
              messages: [
                for (final (sender, text) in [
                  (4, '안녕하세요! 지난번 통화 즐거웠어요'),
                  (4, '주말에 뭐 하세요?'),
                  (1, '저도 즐거웠어요. 토요일은 비어 있어요'),
                  (1, '성수 쪽 어떠세요?'),
                ])
                  ChatMessage(
                    senderId: sender,
                    text: text,
                    createdAt: DateTime(2026, 12, 23, 21, 4),
                  ),
                ChatMessage(
                  senderId: 1,
                  text: '',
                  place: sharedPlace,
                  createdAt: DateTime(2026, 12, 23, 21, 6),
                ),
              ],
            ),
          ),
        ),
    '12-settings': () => app(SettingsScreen(api: fakeApi()), tab: true),
    '13-finding':
        () => app(const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CoupleWaiting()),
        ), tab: true),
    '18-place-detail':
        () => app(
          PlaceDetailScreen(
            api: fakeApi(),
            spot: sharedPlace,
            partnerId: 4,
            partnerNickname: '노을',
            onShared: () {},
          ),
        ),
    for (final (name, step) in const [
      ('16-photos-open', 2),
      ('17-date-agreed', 3),
    ])
      name:
          () => app(
            MilestoneScreen(
              me: (userId: 1, file: null),
              partnerId: 2,
              partnerName: '민들레',
              step: step,
            ),
          ),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets(name, skip: !enabled, (tester) async {
      SharedPreferences.setMockInitialValues({
        'user_id': 1,
        'nickname': '준석',
        'username': 'junseok',
        'prediction_results': predictions,
      });
      tester.view.physicalSize = Size(1170, 3 * (const {'05-call-history': 1100.0, '09-date-places': 1100.0, '18-place-detail': 900.0, '03-signup': 1100.0}[name] ?? 844.0));
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        for (final url in [foodUrl, 'https://tong.visitkorea.or.kr/b.jpg']) {
          await loadPhoto(url);
        }
        await tester.pumpWidget(build());
        // SVG와 글꼴은 가짜 시계 밖에서 읽힌다
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pump();
      if (name == '09-date-places') {
        await tester.tap(find.text('노을님과 만날 곳 찾기'));
        await tester.pump();
      }
      if (name == '07-analysis-listen') {
        await tester.tap(find.text('경청협력'));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('shots/$name.png'),
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  // 연결 버튼을 누른 뒤 두 사람이 걸어와 만나는 장면을 차례로 남긴다
  testWidgets('meeting', skip: !enabled, (tester) async {
    tester.view.physicalSize = const Size(1026, 960);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(
        Center(child: CoupleStage(onCall: () {})),
        tab: true,
        animate: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    tester.state<CoupleStageState>(find.byType(CoupleStage)).start();
    for (var frame = 0; frame <= 78; frame++) {
      if (frame % 13 == 0) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/14-meeting-${frame ~/ 13}.png'),
        );
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(const SizedBox());
  });

  // 두 사람이 길을 걸어와 핀 안으로 들어가는 장면
  testWidgets('arriving', skip: !enabled, (tester) async {
    tester.view.physicalSize = const Size(1050, 960);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      app(
        const Center(
          child: MiddlePointStage(searching: true, partnerName: '노을'),
        ),
        tab: true,
        animate: true,
      ),
    );
    for (var frame = 0; frame <= 126; frame++) {
      if (frame % 14 == 0) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('shots/15-arriving-${frame ~/ 14}.png'),
        );
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpWidget(const SizedBox());
  });
}
