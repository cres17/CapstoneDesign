import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'call_records.dart';

class AnalysisStorageService {
  static const String _fileName = 'analysis_results.json';

  /// 분석 결과를 저장한다. 같은 통화의 '분석 중' 항목은 결과로 바뀐다.
  Future<void> saveAnalysis(Map<String, dynamic> analysis) async {
    final file = await _getFile();
    final records = CallRecords.put(await _read(file), analysis);
    await file.writeAsString(jsonEncode(records));
  }

  Future<List<Map<String, dynamic>>> loadAnalyses() async =>
      CallRecords.settle(await _read(await _getFile()), DateTime.now());

  /// 발화자 중 누가 나인지 기록한다.
  Future<void> setMySpeaker(Map<String, dynamic> record, String speaker) async {
    final file = await _getFile();
    final records = await _read(file);
    for (final saved in records) {
      if (saved['partner'] == record['partner'] &&
          saved['date'] == record['date']) {
        saved['mySpeaker'] = speaker;
      }
    }
    await file.writeAsString(jsonEncode(records));
  }

  Future<void> clear() async {
    final file = await _getFile();
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<List<Map<String, dynamic>>> _read(File file) async {
    if (!await file.exists()) return [];
    final content = await file.readAsString();
    if (content.isEmpty) return [];
    return (jsonDecode(content) as List).cast<Map<String, dynamic>>();
  }

  Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }
}
