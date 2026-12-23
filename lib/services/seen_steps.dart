import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/relationship.dart';

/// 상대마다 마지막으로 본 단계. 단계가 오른 순간을 한 번만 보여 주는 데 쓴다.
///
/// 먼저 동의한 사람은 상대가 나중에 답하므로 다음에 통화내역을 열 때 알게 된다.
class SeenSteps {
  const SeenSteps._();

  static const _key = 'seen_relationship_steps';

  /// 지금 단계를 기억하고, 지난번에 본 것보다 단계가 오른 상대를 돌려준다.
  ///
  /// 처음 보는 상대는 언제 올랐는지 알 수 없어 기억만 한다.
  static Future<List<Relationship>> update(List<Relationship> partners) async {
    final prefs = await SharedPreferences.getInstance();
    final seen = _read(prefs.getString(_key));
    await prefs.setString(
      _key,
      jsonEncode({
        for (final partner in partners) '${partner.partnerId}': partner.step,
      }),
    );
    return [
      for (final partner in partners)
        if (seen['${partner.partnerId}'] case final int step
            when partner.step > step)
          partner,
    ];
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  static Map<String, dynamic> _read(String? saved) {
    if (saved == null) return const {};
    try {
      final data = jsonDecode(saved);
      return data is Map<String, dynamic> ? data : const {};
    } on FormatException {
      return const {};
    }
  }
}
