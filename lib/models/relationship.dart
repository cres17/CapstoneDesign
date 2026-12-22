/// 한 번 이상 통화한 상대와의 관계. 통화(1) → 사진 공개(2) → 데이트(3) 순서로 진행한다.
class Relationship {
  const Relationship({
    required this.partnerId,
    required this.step,
    required this.count,
    required this.myAgree,
    required this.partnerAgree,
  });

  factory Relationship.fromJson(Map<String, dynamic> json) {
    // SUM(count)처럼 DECIMAL로 계산된 값은 서버가 문자열로 보낸다
    int number(String key, int fallback) =>
        num.tryParse('${json[key]}')?.toInt() ?? fallback;
    return Relationship(
      partnerId: number('partner_id', 0),
      step: number('step', 1).clamp(1, 3),
      count: number('count', 1),
      myAgree: number('my_agree', 0),
      partnerAgree: number('partner_agree', 0),
    );
  }

  final int partnerId;
  final int step;
  final int count;

  /// 0 미동의, 1 사진 공개 동의, 2 데이트 동의
  final int myAgree;
  final int partnerAgree;

  int? get nextStep => step < 3 ? step + 1 : null;
  bool get photosVisible => step >= 2;
  bool get iAgreed => nextStep != null && myAgree >= step;
  bool get partnerAgreed => nextStep != null && partnerAgree >= step;

  /// 지금 단계
  String get stepName => switch (step) {
    1 => '대기 중',
    2 => '사진 공개',
    _ => '데이트 단계',
  };

  /// 다음에 서로 동의할 것
  String get _goal => step == 1 ? '사진 공개' : '데이트';

  /// 카드에 보여 줄 지금 상태
  String get guide {
    if (step == 3) return '서로 데이트에 동의했어요. 채팅과 데이트 장소를 이용해보세요.';
    if (iAgreed) return '$_goal에 동의했어요. 상대방의 답을 기다리고 있어요.';
    if (partnerAgreed) return '상대방이 먼저 $_goal에 동의했어요.';
    return step == 1
        ? '두 사람이 모두 동의하면 서로의 사진이 공개돼요.'
        : '두 사람이 모두 동의하면 채팅방이 열려요.';
  }

  /// 답할 차례일 때의 버튼. 이미 동의했거나 마지막 단계면 null.
  String? get answerLabel =>
      nextStep == null || iAgreed ? null : '$_goal에 답하기';

  String get question =>
      step == 1
          ? '서로의 사진을 공개할까요?'
          : '서로 데이트에 동의하면 채팅방이 열려요. 동의할까요?';
}
