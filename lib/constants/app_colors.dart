import 'package:flutter/material.dart';

/// Daon의 색. 보라는 나와 버튼, 분홍은 상대와 호감도에 쓴다.
class AppColors {
  const AppColors._();

  static const Color lavender = Color(0xFFF3E6FA);

  /// 사진이 없는 프로필과 홈의 바깥 원
  static const Color lilac = Color(0xFFEADAF6);
  static const Color line = Color(0xFFEDE3F5);

  static const Color primary = Color(0xFF7A35B5);
  static const Color deepPurple = Color(0xFF5B2392);

  /// 주요 버튼
  static const LinearGradient button = LinearGradient(
    colors: [primary, Color(0xFF9A4BD0)],
  );

  /// 호감도 하트를 채우는 분홍. 글자에는 대비가 충분한 [rose]를 쓴다
  static const Color pink = Color(0xFFEF527C);
  static const Color pinkWave = Color(0xFFFE8FAB);
  static const Color pinkSoft = Color(0xFFFF9EB6);
  static const Color blush = Color(0xFFFFDBE6);
  static const Color bubble = Color(0xFFFEE2E9);
  static const Color rose = Color(0xFFCB3564);

  static const Color ink = Color(0xFF24132F);
  static const Color sub = Color(0xFF6B5A7A);
  static const Color error = Color(0xFFB3261E);

  /// 통화 화면
  static const Color night = Color(0xFF1E1229);
  static const Color nightButton = Color(0xFF46355A);
  static const Color hangUp = Color(0xFFD6334F);
}
