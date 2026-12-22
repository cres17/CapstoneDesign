import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'call_records.dart';

class PredictionStorageService {
  static const _key = 'prediction_results';

  /// 예측 결과를 저장한다. 같은 통화의 '예측 중' 항목은 결과로 바뀐다.
  static Future<void> savePrediction(Map<String, dynamic> prediction) async {
    final prefs = await SharedPreferences.getInstance();
    final records = CallRecords.put(_read(prefs), prediction);
    await prefs.setStringList(_key, records.map(jsonEncode).toList());
  }

  static Future<List<Map<String, dynamic>>> loadPredictions() async {
    final prefs = await SharedPreferences.getInstance();
    return CallRecords.settle(_read(prefs), DateTime.now());
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  static List<Map<String, dynamic>> _read(SharedPreferences prefs) => [
    for (final item in prefs.getStringList(_key) ?? const <String>[])
      jsonDecode(item) as Map<String, dynamic>,
  ];
}
