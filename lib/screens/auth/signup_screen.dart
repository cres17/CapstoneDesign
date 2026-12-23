import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/partner_avatar.dart';

/// 서버에는 목록의 순서(1부터)를 쉼표로 이어 저장하므로 순서를 바꾸지 않는다.
const List<String> interestList = [
  '영화/드라마 감상',
  '음악 감상',
  '독서',
  '운동/스포츠',
  '여행',
  '요리/베이킹',
  '게임',
  '사진/영상 촬영',
  '미술/공예',
  '패션/뷰티',
  'IT/테크',
  '자동차/오토바이',
  '반려동물',
  '자기계발/공부',
  '봉사활동',
  '투자/재테크',
  '건강/피트니스',
  '맛집 탐방',
  '춤/댄스',
  '가드닝/식물 키우기',
];

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _password = TextEditingController();
  final _nickname = TextEditingController();
  final Set<int> _interests = {};
  String _gender = '남성';
  File? _photo;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _password.dispose();
    _nickname.dispose();
    super.dispose();
  }

  // 서버의 가입 규칙과 같은 기준으로 먼저 확인한다
  static String? _validateId(String? value) {
    final id = value!.trim();
    if (id.isEmpty) return '아이디를 입력해주세요';
    return id.length > 50 ? '아이디는 50자까지 쓸 수 있어요' : null;
  }

  static String? _validatePassword(String? value) {
    final length = value!.trim().length;
    if (length < 8) return '비밀번호는 8자 이상 입력해주세요';
    return length > 72 ? '비밀번호는 72자까지 쓸 수 있어요' : null;
  }

  static String? _validateNickname(String? value) {
    final nickname = value!.trim();
    if (nickname.isEmpty) return '닉네임을 입력해주세요';
    return nickname.length > 30 ? '닉네임은 30자까지 쓸 수 있어요' : null;
  }

  Future<Position?> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    String? photoError;
    try {
      final position = await _currentPosition();
      if (position == null) {
        error = '데이트 장소를 찾으려면 위치가 필요해요. 위치 서비스를 켜고 권한을 허용해주세요.';
      } else {
        final order = _interests.toList()..sort();
        error = await AuthService.signup(
          _id.text.trim(),
          _password.text.trim(),
          _nickname.text.trim(),
          order.map((index) => index + 1).join(','),
          _gender,
          latitude: position.latitude,
          longitude: position.longitude,
        );
        if (error == null && _photo != null) {
          photoError = await _uploadPhoto(_photo!);
        }
      }
    } catch (_) {
      error = '가입하지 못했어요. 인터넷 연결을 확인하고 다시 시도해주세요.';
    }
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          photoError == null
              ? '가입했어요. 로그인해주세요.'
              : '가입했어요. 사진은 올리지 못했으니 로그인한 뒤 설정에서 다시 올려주세요.',
        ),
      ),
    );
  }

  Future<String?> _uploadPhoto(File photo) async {
    try {
      final error = await AuthService.uploadProfileImage(photo);
      if (error != null) return error;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AuthService.profileImagePathKey, photo.path);
      return null;
    } catch (_) {
      return '사진을 올리지 못했어요.';
    }
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      maxHeight: 1080,
    );
    if (picked == null) return;
    final directory = await getApplicationDocumentsDirectory();
    final saved = await File(picked.path).copy(
      '${directory.path}/profile_${DateTime.now().millisecondsSinceEpoch}.png',
    );
    if (mounted) setState(() => _photo = saved);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('회원가입')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: _PhotoPicker(
                    photo: _photo,
                    onPressed: _busy ? null : _pickPhoto,
                  ),
                ),
                const SizedBox(height: 20),
                LabeledField(
                  label: '아이디',
                  child: TextFormField(
                    controller: _id,
                    decoration: const InputDecoration(
                      hintText: '로그인할 때 쓰는 이름',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    autofillHints: const [AutofillHints.newUsername],
                    textInputAction: TextInputAction.next,
                    validator: _validateId,
                  ),
                ),
                LabeledField(
                  label: '비밀번호',
                  child: TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                      hintText: '8자 이상',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    validator: _validatePassword,
                  ),
                ),
                LabeledField(
                  label: '닉네임',
                  child: TextFormField(
                    controller: _nickname,
                    decoration: const InputDecoration(
                      hintText: '상대방에게 보이는 이름',
                      prefixIcon: Icon(Icons.sentiment_satisfied_alt_rounded),
                    ),
                    textInputAction: TextInputAction.done,
                    validator: _validateNickname,
                  ),
                ),
                LabeledField(
                  label: '성별',
                  child: _GenderPicker(
                    value: _gender,
                    onChanged: (value) => setState(() => _gender = value),
                  ),
                ),
                const LabeledField(
                  label: '주소',
                  child: InputDecorator(
                    decoration: InputDecoration(
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    child: Text(
                      '가입할 때 현재 위치로 저장돼요',
                      style: TextStyle(fontSize: 16, color: AppColors.sub),
                    ),
                  ),
                ),
                LabeledField(
                  label: '관심사 선택',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < interestList.length; i++)
                        FilterChip(
                          label: Text(interestList[i]),
                          labelStyle: TextStyle(
                            fontSize: 14.5,
                            fontWeight:
                                _interests.contains(i)
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                            color:
                                _interests.contains(i)
                                    ? Colors.white
                                    : AppColors.ink,
                          ),
                          selected: _interests.contains(i),
                          onSelected:
                              (selected) => setState(
                                () =>
                                    selected
                                        ? _interests.add(i)
                                        : _interests.remove(i),
                              ),
                        ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: text.bodyMedium?.copyWith(color: AppColors.error),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                BusyButton(label: '회원가입', busy: _busy, onPressed: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({required this.photo, required this.onPressed});

  final File? photo;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: photo == null ? '프로필 사진 고르기' : '프로필 사진 바꾸기',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onPressed,
        child: Stack(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: ProfileAvatar(
                file: photo,
                size: 96,
                color: const Color(0xFFC9A9E4),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 2,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary,
                  border: Border.all(color: AppColors.lavender, width: 3),
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GenderPicker extends StatelessWidget {
  const _GenderPicker({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: const ShapeDecoration(
        color: Colors.white,
        shape: StadiumBorder(),
      ),
      child: Row(
        children: [
          for (final gender in const ['남성', '여성'])
            Expanded(
              child: Semantics(
                inMutuallyExclusiveGroup: true,
                checked: gender == value,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 46),
                    shape: const StadiumBorder(),
                    backgroundColor:
                        gender == value ? AppColors.primary : null,
                    foregroundColor:
                        gender == value ? Colors.white : AppColors.sub,
                  ),
                  onPressed: () => onChanged(gender),
                  child: Text(gender),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
