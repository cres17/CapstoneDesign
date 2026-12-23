import 'dart:io';

import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';

import '../utils/app_log.dart';

/// 통화 한 번의 녹음. 연결된 뒤에 [start], 통화가 끝나면 [stop]을 부른다.
class RecorderService {
  FlutterSoundRecorder? _recorder;
  Future<void>? _starting;
  String? _path;

  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    final recorder = FlutterSoundRecorder();
    _recorder = recorder;
    await recorder.openRecorder();
    final dir = await getTemporaryDirectory();
    // 이전 통화를 분석하는 동안 새 통화를 시작해도 덮어쓰지 않도록 파일을 나눈다
    final path =
        '${dir.path}/call_${DateTime.now().millisecondsSinceEpoch}.aac';
    await recorder.startRecorder(toFile: path, codec: Codec.aacADTS);
    _path = path;
  }

  /// 마이크를 끈 동안에는 녹음도 멈춘다.
  Future<void> setPaused(bool paused) async {
    final recorder = _recorder;
    if (_path == null || recorder == null) return;
    try {
      if (paused && recorder.isRecording) await recorder.pauseRecorder();
      if (!paused && recorder.isPaused) await recorder.resumeRecorder();
    } catch (error) {
      appLog('녹음 일시정지 실패: ${error.runtimeType}');
    }
  }

  /// 녹음 파일 경로. 녹음을 시작하지 못했으면 null.
  Future<String?> stop() async {
    try {
      await _starting;
      final path = _path;
      _path = null;
      if (path == null) return null;
      await _recorder?.stopRecorder();
      return path;
    } catch (error) {
      appLog('녹음 종료 실패: ${error.runtimeType}');
      return null;
    }
  }

  /// 분석에 넘기지 않은 녹음은 지운다.
  Future<void> dispose() async {
    final leftover = await stop();
    try {
      await _recorder?.closeRecorder();
      if (leftover != null) await File(leftover).delete();
    } catch (error) {
      appLog('녹음 정리 실패: ${error.runtimeType}');
    }
    _recorder = null;
  }
}
