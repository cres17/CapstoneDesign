import 'dart:convert';
import 'dart:io';

import 'package:capstone_porj/services/analysis_storage_service.dart';
import 'package:capstone_porj/services/call_records.dart';
import 'package:capstone_porj/services/prediction_storage_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const analyses = AnalysisStorageService();
  late Directory directory;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'user_id': 1});
    directory = await Directory.systemTemp.createTemp('daon_records');
    messenger.setMockMethodCallHandler(paths, (_) async => directory.path);
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(paths, null);
    await directory.delete(recursive: true);
  });

  Future<void> logInAs(int userId) async =>
      (await SharedPreferences.getInstance()).setInt('user_id', userId);

  Map<String, dynamic> record(String partner) => CallRecords.failed(
    callId: partner,
    partner: partner,
    now: DateTime.now(),
    message: '대화를 분석하지 못했어요.',
  );

  Future<List<Object?>> partners() async => [
    for (final record in [
      ...await analyses.loadAnalyses(),
      ...await PredictionStorageService.loadPredictions(),
    ])
      record['partner'],
  ];

  test('다른 계정으로 로그인하면 앞 사람의 대화와 호감도가 보이지 않는다', () async {
    await analyses.saveAnalysis(record('10'));
    await PredictionStorageService.savePrediction(record('10'));

    await logInAs(2);
    expect(await partners(), isEmpty);
    await analyses.saveAnalysis(record('20'));
    await analyses.clear();
    await PredictionStorageService.clear();

    await logInAs(1);
    expect(await partners(), ['10', '10']);
  });

  test('분석하는 사이에 계정을 바꿔도 통화한 사람의 기록에 저장한다', () async {
    final owner = CallRecords.currentUser();
    await owner;
    await logInAs(2);
    await AnalysisStorageService(owner: owner).saveAnalysis(record('10'));
    await PredictionStorageService.savePrediction(record('10'), owner: owner);
    expect(await partners(), isEmpty);
    await logInAs(1);
    expect(await partners(), ['10', '10']);
  });

  test('계정을 나누기 전에 저장한 기록은 로그인해 있는 계정으로 옮긴다', () async {
    SharedPreferences.setMockInitialValues({
      'user_id': 1,
      'prediction_results': [jsonEncode(record('10'))],
    });
    await File(
      '${directory.path}/analysis_results.json',
    ).writeAsString(jsonEncode([record('10')]));

    expect(await partners(), ['10', '10']);
    await logInAs(2);
    expect(await partners(), isEmpty);
    await logInAs(1);
    expect(await partners(), ['10', '10']);
  });
}
