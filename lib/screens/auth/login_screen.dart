import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/daon_logo.dart';
import '../../widgets/labeled_field.dart';
import '../main/main_screen.dart';

typedef LoginRequest = Future<String?> Function(String id, String password);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.login = AuthService.login});

  /// 성공하면 null, 실패하면 보여 줄 이유를 돌려준다.
  final LoginRequest login;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      error = await widget.login(_id.text.trim(), _password.text.trim());
    } catch (_) {
      error = '서버에 연결할 수 없어요. 인터넷 연결을 확인해주세요.';
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute<void>(builder: (_) => const MainScreen()),
        (route) => false,
      );
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('로그인')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: DaonBadge(size: 104)),
                  const SizedBox(height: 32),
                  LabeledField(
                    label: '아이디',
                    child: TextFormField(
                    controller: _id,
                    decoration: const InputDecoration(
                      hintText: '아이디 입력',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    validator:
                        (value) =>
                            value!.trim().isEmpty ? '아이디를 입력해주세요' : null,
                  ),
                  ),
                  LabeledField(
                    label: '비밀번호',
                    child: TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    decoration: InputDecoration(
                      hintText: '비밀번호 입력',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      suffixIcon: IconButton(
                        tooltip: _showPassword ? '비밀번호 숨기기' : '비밀번호 보기',
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed:
                            () =>
                                setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    validator:
                        (value) =>
                            value!.trim().isEmpty ? '비밀번호를 입력해주세요' : null,
                  ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: text.bodyMedium?.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  BusyButton(label: '로그인', busy: _busy, onPressed: _submit),
                  const SizedBox(height: 28),
                  const _SocialLogins(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 기존 화면의 소셜 로그인 자리. 아직 연결된 서비스가 없어 누르면 준비 중이라고 알린다.
class _SocialLogins extends StatelessWidget {
  const _SocialLogins();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final (icon, name) in const [
          (Icons.facebook_rounded, 'Facebook'),
          (Icons.android_rounded, 'Google'),
          (Icons.phone_iphone_rounded, '휴대폰'),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: IconButton(
              tooltip: '$name 로그인 (준비 중)',
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.sub,
                fixedSize: const Size.square(52),
              ),
              icon: Icon(icon),
              onPressed: () {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('$name 로그인은 아직 준비 중이에요.')),
                  );
              },
            ),
          ),
      ],
    );
  }
}
