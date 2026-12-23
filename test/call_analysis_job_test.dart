import 'dart:io';

import 'package:capstone_porj/services/call_analysis_job.dart';
import 'package:capstone_porj/services/call_records.dart';
import 'package:capstone_porj/services/clova_speech_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late File audio;
  late List<Map<String, dynamic>> analyses;
  late List<Map<String, dynamic>> predictions;
  late int changes;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('daon_test');
    audio = File('${dir.path}/call.aac');
    await audio.writeAsBytes(List.filled(2000, 1));
    analyses = [];
    predictions = [];
    changes = 0;
  });
  tearDown(() => dir.delete(recursive: true));

  CallAnalysisJob job({
    Future<String?> Function(String)? transcribe,
    Future<Object?> Function(String)? analyze,
    Future<double?> Function(String)? predict,
  }) => CallAnalysisJob(
    transcribe: transcribe ?? (_) async => 'A: 안녕하세요',
    analyze: analyze ?? (_) async => {'주제탐색': {}},
    predict: predict ?? (_) async => 0.824,
    saveAnalysis:
        (record) async => analyses = CallRecords.put(analyses, record),
    savePrediction:
        (record) async => predictions = CallRecords.put(predictions, record),
    onChanged: () => changes++,
  );

  bool processing(List<Map<String, dynamic>> records) =>
      records.any((record) => record['isProcessing'] == true);

  test('분석과 예측이 끝나면 처리 중 카드가 결과로 바뀌고 녹음을 지운다', () async {
    await job(
      transcribe: (_) async {
        expect(processing(analyses), isTrue);
        expect(processing(predictions), isTrue);
        return 'A: 안녕하세요';
      },
    ).run(audio.path, '7');

    expect(analyses.single['conversation'], 'A: 안녕하세요');
    expect(analyses.single['partner'], '7');
    expect(processing(analyses), isFalse);
    expect(predictions.single['result'], '82');
    expect(await audio.exists(), isFalse);
    expect(changes, greaterThan(1));
  });

  test('글로 옮기지 못하면 두 카드 모두 이유를 남긴다', () async {
    for (final transcribe in <Future<String?> Function(String)>[
      (_) async => null,
      (_) async => '  ',
      (_) async => throw const SocketException('offline'),
    ]) {
      analyses = [];
      predictions = [];
      await audio.writeAsBytes(List.filled(2000, 1));
      await job(transcribe: transcribe).run(audio.path, '7');
      expect(analyses.single['failed'], isTrue);
      expect(
        analyses.single['message'],
        CallAnalysisJob.noTranscriptMessage,
      );
      expect(predictions.single['failed'], isTrue);
      expect(processing(analyses) || processing(predictions), isFalse);
    }
  });

  test('분석이 실패해도 예측은 저장되고, 반대도 같다', () async {
    await job(
      analyze: (_) async => throw const FormatException(),
    ).run(audio.path, '7');
    expect(analyses.single['message'], CallAnalysisJob.noAnalysisMessage);
    expect(predictions.single['result'], '82');

    analyses = [];
    predictions = [];
    await audio.writeAsBytes(List.filled(2000, 1));
    await job(predict: (_) async => null).run(audio.path, '7');
    expect(analyses.single['failed'], isNull);
    expect(predictions.single['message'], CallAnalysisJob.noPredictionMessage);
  });

  test('녹음이 없거나 비어 있으면 서버에 보내지 않는다', () async {
    await audio.writeAsBytes(List.filled(10, 1));
    for (final path in [null, '${dir.path}/missing.aac', audio.path]) {
      analyses = [];
      predictions = [];
      await job(
        transcribe: (_) async => fail('보내면 안 된다'),
      ).run(path, '7');
      expect(analyses.single['message'], CallAnalysisJob.noAudioMessage);
      expect(predictions.single['message'], CallAnalysisJob.noAudioMessage);
    }
  });

  group('CallRecords', () {
    final now = DateTime(2026, 12, 23, 21);
    Map<String, dynamic> waiting(String callId, DateTime at) =>
        CallRecords.processing(callId: callId, partner: '7', now: at);

    test('같은 상대의 다른 통화는 바꾸지 않는다', () {
      final records = CallRecords.put(
        [waiting('b', now), waiting('a', now)],
        {'callId': 'a', 'partner': '7', 'isProcessing': false},
      );
      expect(records.map((r) => (r['callId'], r['isProcessing'])), [
        ('a', false),
        ('b', true),
      ]);
    });

    test('10분 넘게 끝나지 않은 항목은 실패로 보여 준다', () {
      final settled = CallRecords.settle([
        waiting('new', now.subtract(const Duration(minutes: 9))),
        waiting('old', now.subtract(const Duration(minutes: 11))),
        {'partner': '3', 'isProcessing': true},
      ], now);
      expect(settled.map((r) => r['failed']), [null, true, true]);
      expect(settled[1]['message'], CallRecords.interruptedMessage);
    });
  });

  group('ClovaSpeechService.parseTranscript', () {
    test('화자 구분이 있으면 한 줄에 한 발화씩 적는다', () {
      expect(
        ClovaSpeechService.parseTranscript({
          'segments': [
            {
              'speaker': {'name': 'A'},
              'text': '안녕하세요',
            },
            {
              'diarization': {'label': '2'},
              'text': '반가워요',
            },
            {'text': '네'},
          ],
        }),
        'A: 안녕하세요\n2: 반가워요\n화자: 네',
      );
    });

    test('전체 글만 있거나 형식이 다르면', () {
      expect(ClovaSpeechService.parseTranscript({'text': '안녕'}), '안녕');
      expect(
        ClovaSpeechService.parseTranscript({'segments': [], 'text': '안녕'}),
        '안녕',
      );
      expect(ClovaSpeechService.parseTranscript({'error': 'x'}), isNull);
      expect(ClovaSpeechService.parseTranscript([]), isNull);
    });
  });
}
