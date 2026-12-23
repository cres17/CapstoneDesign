import 'dart:convert';

/// 대화 분석 결과. 항목 → 발화자 → 평가 순서로 나뉜다.
class AnalysisSummary {
  const AnalysisSummary(this.topics);

  /// 모델이 만든 JSON이라 항목이 빠지거나 형식이 다를 수 있다. 읽을 수 있는 부분만 쓴다.
  ///
  /// 인용문은 [conversation]에 실제로 있는 문장일 때만 보여 준다.
  factory AnalysisSummary.parse(dynamic raw, {String conversation = ''}) {
    var data = raw;
    if (data is String) {
      try {
        data = jsonDecode(data);
      } on FormatException {
        data = null;
      }
    }
    if (data is! Map) return const AnalysisSummary([]);
    final spoken = _normalize(conversation);
    return AnalysisSummary([
      for (final topic in data.entries)
        if (topic.value is Map)
          AnalysisTopic(
            title: '${topic.key}',
            speakers: [
              for (final speaker in (topic.value as Map).entries)
                if (speaker.value is Map)
                  SpeakerReview(
                    speaker: '${speaker.key}',
                    good: _text(speaker.value as Map, '잘 드러난 부분'),
                    lacking: _text(speaker.value as Map, '아쉬운 부분'),
                    quote: _spokenQuote(
                      _text(speaker.value as Map, '대표 발화'),
                      spoken,
                    ),
                  ),
            ],
          ),
    ]);
  }

  final List<AnalysisTopic> topics;

  static String _text(Map<dynamic, dynamic> map, String key) =>
      '${map[key] ?? ''}'.trim();

  static String _normalize(String text) =>
      text.replaceAll(RegExp(r'[\s"“”‘’]'), '').replaceAll("'", '');

  static String? _spokenQuote(String quote, String spoken) {
    final normalized = _normalize(quote);
    if (normalized.length < 2 || !spoken.contains(normalized)) return null;
    return quote.replaceAll(RegExp('^["“]|["”]\$'), '');
  }
}

class AnalysisTopic {
  const AnalysisTopic({required this.title, required this.speakers});

  final String title;
  final List<SpeakerReview> speakers;
}

class SpeakerReview {
  const SpeakerReview({
    required this.speaker,
    required this.good,
    required this.lacking,
    this.quote,
  });

  final String speaker;
  final String good;
  final String lacking;

  /// 이 평가를 잘 보여 주는 실제 발화
  final String? quote;
}
