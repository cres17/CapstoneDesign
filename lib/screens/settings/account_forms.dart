import 'package:flutter/material.dart';

import '../../constants/app_colors.dart';
import '../../models/my_profile.dart';
import '../../services/daon_api.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/interest_chips.dart';
import '../../widgets/labeled_field.dart';

const _fieldDecoration = InputDecoration(fillColor: AppColors.lavender);

/// 저장하는 동안 다시 누르지 못하게 하고, 실패하면 이유를 창 안에 보여 준다.
mixin _Saving<T extends StatefulWidget> on State<T> {
  final formKey = GlobalKey<FormState>();
  bool saving = false;
  String? error;

  /// 저장에 성공하면 [result]를 돌려주며 창을 닫는다.
  Future<void> save(Future<void> Function() request, Object result) async {
    if (saving || !formKey.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await request();
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (failure) {
      if (mounted) {
        setState(() {
          saving = false;
          error = failure.message;
        });
      }
    }
  }

  Widget buildError(BuildContext context) =>
      error == null
          ? const SizedBox.shrink()
          : Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppColors.error),
              ),
            ),
          );
}

/// 닉네임과 관심사를 고친다. 저장하면 새 닉네임을 돌려준다.
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, required this.api});

  final DaonApi api;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> with _Saving {
  final _nickname = TextEditingController();
  Set<int>? _interests;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final MyProfile profile = await widget.api.myProfile();
      if (!mounted) return;
      _nickname.text = profile.nickname;
      setState(() => _interests = decodeInterests(profile.interests));
    } on ApiException catch (failure) {
      if (mounted) setState(() => error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final interests = _interests;
    return Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('개인 정보', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 18),
          if (interests == null && error == null)
            const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            ),
          if (interests != null) ...[
            LabeledField(
              label: '닉네임',
              child: TextFormField(
                controller: _nickname,
                decoration: _fieldDecoration,
                validator: (value) {
                  final nickname = value!.trim();
                  if (nickname.isEmpty) return '닉네임을 입력해주세요';
                  return nickname.length > 30 ? '닉네임은 30자까지 쓸 수 있어요' : null;
                },
              ),
            ),
            LabeledField(
              label: '관심사',
              child: InterestChips(
                selected: interests,
                onLavender: false,
                onChanged:
                    (index, selected) => setState(
                      () =>
                          selected
                              ? interests.add(index)
                              : interests.remove(index),
                    ),
              ),
            ),
          ],
          buildError(context),
          if (interests != null)
            BusyButton(
              label: '저장하기',
              busy: saving,
              onPressed:
                  () => save(
                    () => widget.api.updateProfile(
                      nickname: _nickname.text.trim(),
                      interests: encodeInterests(interests),
                    ),
                    _nickname.text.trim(),
                  ),
            ),
        ],
      ),
    );
  }
}

/// 비밀번호를 바꾼다. 바꾸면 true를 돌려준다.
class PasswordForm extends StatefulWidget {
  const PasswordForm({super.key, required this.api});

  final DaonApi api;

  @override
  State<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<PasswordForm> with _Saving {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Widget _buildField(
    String label,
    TextEditingController controller,
    String? Function(String value) validate,
  ) => LabeledField(
    label: label,
    child: TextFormField(
      controller: controller,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: _fieldDecoration,
      // 가입과 로그인에서도 앞뒤 공백을 뺀다
      validator: (value) => validate(value!.trim()),
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: formKey,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('비밀번호 바꾸기', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 18),
        _buildField(
          '지금 비밀번호',
          _current,
          (value) => value.isEmpty ? '지금 비밀번호를 입력해주세요' : null,
        ),
        _buildField('새 비밀번호', _next, (value) {
          if (value.length < 8) return '비밀번호는 8자 이상 입력해주세요';
          return value.length > 72 ? '비밀번호는 72자까지 쓸 수 있어요' : null;
        }),
        _buildField(
          '새 비밀번호 확인',
          _again,
          (value) => value == _next.text.trim() ? null : '새 비밀번호와 달라요',
        ),
        buildError(context),
        BusyButton(
          label: '바꾸기',
          busy: saving,
          onPressed:
              () => save(
                () => widget.api.changePassword(
                  current: _current.text.trim(),
                  next: _next.text.trim(),
                ),
                true,
              ),
        ),
      ],
    ),
  );
}
