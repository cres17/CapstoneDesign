/// 설정에서 보고 고치는 내 정보.
class MyProfile {
  const MyProfile({
    required this.username,
    required this.nickname,
    required this.interests,
  });

  factory MyProfile.fromJson(dynamic json) {
    final map = json is Map ? json : const {};
    return MyProfile(
      username: '${map['username'] ?? ''}',
      nickname: '${map['nickname'] ?? ''}',
      interests: map['interests'] as String?,
    );
  }

  final String username;
  final String nickname;

  /// 관심사 번호를 쉼표로 이은 것
  final String? interests;
}
