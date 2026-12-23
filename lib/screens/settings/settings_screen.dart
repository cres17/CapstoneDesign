import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/soft_card.dart';
import '../splash/splash_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // 로그인 때 기기에 저장한 내 정보
  int? _userId;
  String _nickname = '';
  String _username = '';
  bool _updatingLocation = false;
  bool _updatingPhoto = false;

  File? _profileImageFile;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(AuthService.profileImagePathKey);
    final file =
        (path != null && await File(path).exists()) ? File(path) : null;
    if (!mounted) return;
    setState(() {
      _userId = prefs.getInt('user_id');
      _nickname = prefs.getString('nickname') ?? '';
      _username = prefs.getString('username') ?? '';
      _profileImageFile = file;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _showNotReady(String feature) => _showMessage('$feature은 아직 준비 중이에요.');

  /// 프로필 사진을 골라 서버에 올린다.
  Future<void> _changePhoto() async {
    if (_updatingPhoto) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1080,
      );
      if (picked == null || !mounted) return;
      setState(() => _updatingPhoto = true);
      final directory = await getApplicationDocumentsDirectory();
      final file = await File(picked.path).copy(
        '${directory.path}/profile_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      final error = await AuthService.uploadProfileImage(file);
      if (error != null) {
        _showMessage(error);
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AuthService.profileImagePathKey, file.path);
      if (mounted) setState(() => _profileImageFile = file);
      _showMessage('프로필 사진을 바꿨어요.');
    } catch (_) {
      _showMessage('사진을 바꾸지 못했어요. 잠시 후 다시 시도해주세요.');
    } finally {
      if (mounted) setState(() => _updatingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return TabPage(
      title: '설정',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          SoftCard(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 14,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ProfileAvatar(
                      userId: _userId,
                      file: _profileImageFile,
                      size: 76,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 16),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nickname.isEmpty ? '닉네임 없음' : _nickname,
                            style: text.titleLarge?.copyWith(fontSize: 21),
                          ),
                          Text(_username, style: text.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    textStyle: text.labelLarge?.copyWith(fontSize: 15),
                  ),
                  onPressed: _updatingPhoto ? null : _changePhoto,
                  child: Text(_updatingPhoto ? '올리는 중' : '사진 바꾸기'),
                ),
              ],
            ),
          ),
          _SettingsSection(
            title: '계정 설정',
            items: [
              SettingsListItem(
                icon: Icons.person_outline_rounded,
                title: '개인 정보',
                onTap: () => _showNotReady('개인 정보 수정'),
              ),
              SettingsListItem(
                icon: Icons.location_on_outlined,
                title: _updatingLocation ? '주소(위치) 갱신 중' : '주소 수정',
                onTap: () => _showAddressEditDialog(context),
              ),
              SettingsListItem(
                icon: Icons.notifications_none_rounded,
                title: '알림 설정',
                onTap: () => _showNotReady('알림 설정'),
              ),
            ],
          ),
          _SettingsSection(
            title: '앱 설정',
            items: [
              SettingsListItem(
                icon: Icons.language_rounded,
                title: '언어 설정',
                onTap: () => _showNotReady('언어 설정'),
              ),
              SettingsListItem(
                icon: Icons.palette_outlined,
                title: '테마 설정',
                onTap: () => _showNotReady('테마 설정'),
              ),
              SettingsListItem(
                icon: Icons.shield_outlined,
                title: '보안 및 개인정보',
                onTap: () => _showNotReady('보안 및 개인정보 설정'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.deepPurple,
            ),
            onPressed: () => _showLogoutDialog(context),
            child: const Text('로그아웃'),
          ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: _deleteAccount,
            child: const Text('회원 탈퇴'),
          ),
          const SizedBox(height: 12),
          Text('버전 1.0.0', textAlign: TextAlign.center, style: text.bodySmall),
        ],
      ),
    );
  }

  // 주소 수정: 장소 추천에 쓰는 내 위치를 현재 위치로 갱신한다
  void _showAddressEditDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('주소 수정'),
            content: const Text(
              '현재 위치로 내 주소를 갱신해요. 상대방이 데이트 장소를 추천받을 때 두 사람의 중간 지점을 찾는 데 쓰여요.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('취소'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _updateLocation();
                },
                child: const Text('현재 위치로 갱신'),
              ),
            ],
          ),
    );
  }

  Future<void> _updateLocation() async {
    if (_updatingLocation) return;
    setState(() => _updatingLocation = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('위치 서비스를 켜 주세요.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('위치 권한이 필요합니다.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      final error = await AuthService.updateLocation(
        position.latitude,
        position.longitude,
      );
      _showMessage(error ?? '주소(위치)를 갱신했습니다.');
    } catch (_) {
      _showMessage('현재 위치를 가져오지 못했습니다.');
    } finally {
      if (mounted) setState(() => _updatingLocation = false);
    }
  }

  void _goToStart() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const SplashScreen()),
      (route) => false,
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('로그아웃'),
            content: const Text('정말 로그아웃하시겠습니까?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('취소'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await AuthService.logout();
                  _goToStart();
                },
                child: const Text('로그아웃'),
              ),
            ],
          ),
    );
  }

  Future<void> _deleteAccount() async {
    final confirmed = await confirmDelete(
      context,
      title: '회원 탈퇴',
      message: '계정과 통화내역, 채팅, 프로필 사진이 모두 삭제되고 되돌릴 수 없어요.',
      action: '탈퇴하기',
    );
    if (!confirmed) return;
    final error = await AuthService.deleteAccount();
    if (error != null) {
      _showMessage(error);
      return;
    }
    _goToStart();
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.items});

  final String title;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(indent: 18, endIndent: 18),
                items[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class SettingsListItem extends StatelessWidget {
  const SettingsListItem({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.lavender,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: AppColors.primary, size: 21),
      ),
      title: Text(title, style: Theme.of(context).textTheme.bodyLarge),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.sub),
      onTap: onTap,
    );
  }
}
