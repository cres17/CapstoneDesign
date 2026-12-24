import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'call_records.dart';

/// 대화 원문이 들어 있어 계정마다 파일을 따로 둔다. 로그아웃해도 남지만 다른 계정에서는 보이지 않는다.
class AnalysisStorageService {
  const AnalysisStorageService({this.owner});

  /// 기록의 주인. 없으면 지금 로그인한 계정이다.
  final Future<int?>? owner;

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
    final userId = await (owner ?? CallRecords.currentUser());
    final file = File('${dir.path}/analysis_results_$userId.json');
    // 계정을 나누기 전에 저장한 기록은 지금 로그인해 있는 계정의 것으로 본다
    final shared = File('${dir.path}/analysis_results.json');
    return userId != null && await shared.exists() && !await file.exists()
        ? shared.rename(file.path)
        : file;
  }
}
