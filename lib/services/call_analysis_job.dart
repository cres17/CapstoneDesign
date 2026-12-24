import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_log.dart';
import 'analysis_storage_service.dart';
import 'call_records.dart';
import 'clova_speech_service.dart';
import 'openai_service.dart';
import 'prediction_service.dart';
import 'prediction_storage_service.dart';

typedef SaveRecord = Future<void> Function(Map<String, dynamic> record);

/// 통화가 끝난 뒤 녹음을 글로 바꾸고 대화 분석과 호감도 예측을 만든다.
///
/// 어느 단계에서 멈추더라도 '분석 중'·'예측 중' 카드를 남기지 않고 결과나 실패 이유로 바꾼다.
/// 분석과 예측은 서로 기다리지 않으므로 하나가 실패해도 다른 하나는 저장된다.
class CallAnalysisJob {
  CallAnalysisJob({
    required this.transcribe,
    required this.analyze,
    required this.predict,
    required this.saveAnalysis,
    required this.savePrediction,
    this.onChanged,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// 서버의 STT·분석·예측 API와 기기 저장소를 쓰는 기본 구성.
  factory CallAnalysisJob.standard({void Function()? onChanged}) {
    // 분석하는 사이에 다른 계정으로 바꿔도 통화한 사람의 기록에 저장한다
    final owner = CallRecords.currentUser();
    final analyses = AnalysisStorageService(owner: owner);
    return CallAnalysisJob(
      transcribe: ClovaSpeechService().requestSpeechToText,
      analyze: OpenAIService().analyzeConversation,
      predict: (conversation) async {
        final prefs = await SharedPreferences.getInstance();
        final gender = prefs.getString('gender');
        if (gender == null) return null;
        return PredictionService.requestScore(conversation, gender);
      },
      saveAnalysis: analyses.saveAnalysis,
      savePrediction:
          (record) =>
              PredictionStorageService.savePrediction(record, owner: owner),
      onChanged: onChanged,
    );
  }

  /// 이보다 작은 파일은 녹음된 소리가 없는 것으로 본다.
  static const minAudioBytes = 1000;

  static const noAudioMessage = '녹음된 대화가 없어 결과를 만들지 못했어요.';
  static const noTranscriptMessage = '대화를 글로 옮기지 못했어요.';
  static const noAnalysisMessage = '대화를 분석하지 못했어요.';
  static const noPredictionMessage = '호감도를 예측하지 못했어요.';

  final Future<String?> Function(String audioPath) transcribe;
  final Future<Object?> Function(String conversation) analyze;
  final Future<double?> Function(String conversation) predict;
  final SaveRecord saveAnalysis;
  final SaveRecord savePrediction;
  final void Function()? onChanged;
  final DateTime Function() _now;

  Future<void> run(String? audioPath, String partner) async {
    final callId = '${_now().microsecondsSinceEpoch}';
    final waiting = CallRecords.processing(
      callId: callId,
      partner: partner,
      now: _now(),
    );
    Map<String, dynamic> failure(String message) => CallRecords.failed(
      callId: callId,
      partner: partner,
      now: _now(),
      message: message,
    );

    await saveAnalysis(waiting);
    await savePrediction(waiting);
    onChanged?.call();

    final audio = audioPath == null ? null : File(audioPath);
    try {
      if (audio == null ||
          !await audio.exists() ||
          await audio.length() < minAudioBytes) {
        await saveAnalysis(failure(noAudioMessage));
        await savePrediction(failure(noAudioMessage));
        return;
      }
      final text = (await _attempt(() => transcribe(audio.path)))?.trim() ?? '';
      if (text.isEmpty) {
        await saveAnalysis(failure(noTranscriptMessage));
        await savePrediction(failure(noTranscriptMessage));
        return;
      }

      await Future.wait([
        _attempt(() => analyze(text)).then((summary) async {
          await saveAnalysis(
            summary == null
                ? failure(noAnalysisMessage)
                : {
                  'callId': callId,
                  'date': _now().toIso8601String(),
                  'partner': partner,
                  'conversation': text,
                  'summary': summary,
                  'isProcessing': false,
                },
          );
          onChanged?.call();
        }),
        _attempt(() => predict(text)).then((score) async {
          await savePrediction(
            score == null
                ? failure(noPredictionMessage)
                : {
                  'callId': callId,
                  'date': _now().toIso8601String(),
                  'partner': partner,
                  'result': (score * 100).toStringAsFixed(0),
                  'isProcessing': false,
                },
          );
          onChanged?.call();
        }),
      ]);
    } finally {
      onChanged?.call();
      await _deleteAudio(audio);
    }
  }

  static Future<T?> _attempt<T>(Future<T?> Function() action) async {
    try {
      return await action();
    } catch (error) {
      appLog('통화 분석 단계 실패: ${error.runtimeType}');
      return null;
    }
  }

  /// 녹음은 분석에만 쓰므로 끝나면 기기에 남기지 않는다.
  static Future<void> _deleteAudio(File? audio) async {
    try {
      if (audio != null && await audio.exists()) await audio.delete();
    } catch (error) {
      appLog('녹음 파일을 지우지 못함: ${error.runtimeType}');
    }
  }
}
