import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../constants/app_theme.dart';
import '../../widgets/daon_logo.dart';
import '../auth/login_screen.dart';
import '../auth/signup_screen.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    const size = Size(64, 60);
    const label = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: LayoutBuilder(
          builder:
              (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          top: box.maxHeight * 0.2,
                          bottom: 40,
                        ),
                        child: Center(
                          child: DaonLogo(
                            width: (box.maxWidth * 0.52).clamp(140, 240),
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton(
                            style: AppTheme.quietButton(
                              Colors.white,
                              foreground: AppColors.primary,
                            ).copyWith(
                              minimumSize: const WidgetStatePropertyAll(size),
                            ),
                            onPressed: () => _open(context, const LoginScreen()),
                            child: const Text('로그인', style: label),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: AppTheme.quietButton(
                              const Color(0xFF6929A0),
                              foreground: Colors.white,
                            ).copyWith(
                              minimumSize: const WidgetStatePropertyAll(size),
                            ),
                            onPressed:
                                () => _open(context, const SignupScreen()),
                            child: const Text('회원가입', style: label),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            '로그인을 하면 이용약관, 개인정보 처리방침, 쿠키 정책에 동의하게 됩니다.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.6,
                              color: Color(0xFFE9D9F6),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ),
      ),
    );
  }
}
