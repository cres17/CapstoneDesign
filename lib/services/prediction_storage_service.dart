import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'call_records.dart';

/// 계정마다 따로 둔다. 로그아웃해도 남지만 다른 계정에서는 보이지 않는다.
class PredictionStorageService {
  static const _sharedKey = 'prediction_results';

  /// 예측 결과를 저장한다. 같은 통화의 '예측 중' 항목은 결과로 바뀐다.
  ///
  /// [owner]는 기록의 주인이며, 없으면 지금 로그인한 계정이다.
  static Future<void> savePrediction(
    Map<String, dynamic> prediction, {
    Future<int?>? owner,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _keyOf(prefs, owner);
    final records = CallRecords.put(_read(prefs, key), prediction);
    await prefs.setStringList(key, records.map(jsonEncode).toList());
  }

  static Future<List<Map<String, dynamic>>> loadPredictions() async {
    final prefs = await SharedPreferences.getInstance();
    return CallRecords.settle(
      _read(prefs, await _keyOf(prefs)),
      DateTime.now(),
    );
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(await _keyOf(prefs));
  }

  static Future<String> _keyOf(
    SharedPreferences prefs, [
    Future<int?>? owner,
  ]) async {
    final userId = await (owner ?? CallRecords.currentUser());
    final key = '${_sharedKey}_$userId';
    // 계정을 나누기 전에 저장한 기록은 지금 로그인해 있는 계정의 것으로 본다
    final shared = prefs.getStringList(_sharedKey);
    if (userId != null && shared != null) {
      if (!prefs.containsKey(key)) await prefs.setStringList(key, shared);
      await prefs.remove(_sharedKey);
    }
    return key;
  }

  static List<Map<String, dynamic>> _read(
    SharedPreferences prefs,
    String key,
  ) => [
    for (final item in prefs.getStringList(key) ?? const <String>[])
      jsonDecode(item) as Map<String, dynamic>,
  ];
}
