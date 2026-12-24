import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../constants/app_colors.dart';
import '../../constants/app_theme.dart';
import '../../services/auth_service.dart';
import '../../services/daon_api.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/soft/soft_motion.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/soft_sheet.dart';
import '../splash/splash_screen.dart';
import 'account_forms.dart';

/// 고른 사진 파일. 고르지 않으면 null이다.
typedef PhotoPicker = Future<File?> Function();

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.api, this.pickPhoto = pickFromGallery});

  final DaonApi? api;
  final PhotoPicker pickPhoto;

  /// 서버가 한 사람에게 받는 사진 수 (server/photos.js)
  static const maxPhotos = 6;

  static Future<File?> pickFromGallery() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 1440,
    );
    return picked == null ? null : File(picked.path);
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final DaonApi _api = widget.api ?? DaonApi();
  // 로그인 때 기기에 저장한 내 정보
  int? _userId;
  String _nickname = '';
  String _username = '';
  File? _localPhoto;

  /// 내가 올린 사진 번호. 아직 불러오지 못했으면 null
  List<int>? _photos;
  String? _photosError;
  bool _updatingLocation = false;
  bool _updatingPhotos = false;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
    _loadPhotos();
  }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final photo = await AuthService.myPhoto();
    if (!mounted) return;
    setState(() {
      _userId = photo.userId;
      _nickname = prefs.getString('nickname') ?? '';
      _username = prefs.getString('username') ?? '';
      _localPhoto = photo.file;
    });
  }

  Future<void> _loadPhotos() async {
    try {
      final photos = await _api.myPhotos();
      if (!mounted) return;
      setState(() {
        _photos = photos;
        _photosError = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _photosError = error.message);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// 사진을 바꾸고 목록을 다시 읽는다. 실패하면 이유를 알린다.
  Future<void> _changePhotos(
    Future<void> Function() change,
    String done,
  ) async {
    if (_updatingPhotos) return;
    setState(() => _updatingPhotos = true);
    try {
      await change();
      // 대표 사진이 바뀌었을 수 있으니 예전 사진을 버린다
      await AuthService.forgetLocalPhoto();
      await profileImage(userId: _userId)?.evict();
      _localPhoto = null;
      await _loadPhotos();
      _showMessage(done);
    } on ApiException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _updatingPhotos = false);
    }
  }

  Future<void> _addPhoto() async {
    File? picked;
    try {
      picked = await widget.pickPhoto();
    } catch (_) {
      _showMessage('사진을 가져오지 못했어요. 사진 접근 권한을 확인해주세요.');
      return;
    }
    final photo = picked;
    if (photo == null || !mounted) return;
    await _changePhotos(() => _api.addPhoto(photo), '사진을 추가했어요.');
  }

  Future<void> _openPhoto(int userId, int photoId) async {
    final photos = _photos!;
    final action = await showSoftSheet<_PhotoAction>(
      context,
      builder:
          (_) => _PhotoSheet(
            image: photoImage(userId, photoId),
            isMain: photos.first == photoId,
            canDelete: photos.length > 1,
          ),
    );
    switch (action) {
      case _PhotoAction.main:
        await _changePhotos(
          () => _api.setMainPhoto(photoId),
          '대표 사진을 바꿨어요.',
        );
      case _PhotoAction.delete:
        await _changePhotos(() => _api.deletePhoto(photoId), '사진을 지웠어요.');
      case null:
    }
  }

  Future<void> _editProfile() async {
    final nickname = await showSoftSheet<String>(
      context,
      builder: (_) => ProfileForm(api: _api),
    );
    if (nickname == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nickname', nickname);
    if (mounted) setState(() => _nickname = nickname);
    _showMessage('저장했어요.');
  }

  Future<void> _changePassword() async {
    final changed = await showSoftSheet<bool>(
      context,
      builder: (_) => PasswordForm(api: _api),
    );
    if (changed ?? false) _showMessage('비밀번호를 바꿨어요.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final photos = _photos;
    return TabPage(
      title: '설정',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          SoftCard(
            child: Row(
              children: [
                ProfileAvatar(
                  userId: photos != null && photos.isEmpty ? null : _userId,
                  file: _localPhoto,
                  size: 76,
                  isMe: true,
                ),
                const SizedBox(width: 16),
                Expanded(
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
          ),
          const SizedBox(height: 14),
          SoftCard(child: _buildPhotos()),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SettingsListItem(
                  icon: Icons.person_outline_rounded,
                  title: '개인 정보',
                  onTap: _editProfile,
                ),
                const Divider(indent: 18, endIndent: 18),
                SettingsListItem(
                  icon: Icons.location_on_outlined,
                  title: _updatingLocation ? '내 위치를 바꾸는 중' : '내 위치',
                  onTap: _askLocation,
                ),
                const Divider(indent: 18, endIndent: 18),
                SettingsListItem(
                  icon: Icons.lock_outline_rounded,
                  title: '비밀번호 바꾸기',
                  onTap: _changePassword,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: AppTheme.quietButton(Colors.white),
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

  Widget _buildPhotos() {
    final text = Theme.of(context).textTheme;
    final photos = _photos;
    final userId = _userId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('내 사진', style: text.titleMedium),
        const SizedBox(height: 2),
        Text('사진 공개에 서로 동의한 상대에게만 보여요', style: text.bodySmall),
        const SizedBox(height: 14),
        if (photos == null || userId == null)
          _photosError == null
              ? const SizedBox(
                height: 96,
                child: Center(child: CircularProgressIndicator()),
              )
              : Column(
                children: [
                  Text(_photosError!, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: _loadPhotos,
                    child: const Text('다시 시도'),
                  ),
                ],
              )
        else
          GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final (index, photo) in photos.indexed)
                _PhotoTile(
                  key: ValueKey(photo),
                  image: photoImage(userId, photo),
                  label: '내 사진 ${index + 1}',
                  isMain: index == 0,
                  onTap: () => _openPhoto(userId, photo),
                ),
              if (photos.length < SettingsScreen.maxPhotos)
                _AddPhotoTile(busy: _updatingPhotos, onTap: _addPhoto),
            ],
          ),
      ],
    );
  }

  /// 장소 추천에 쓰는 내 위치를 현재 위치로 바꾼다
  void _askLocation() {
    showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('지금 있는 곳으로 바꿀까요?'),
            content: const Text('데이트 장소를 찾을 때 두 사람의 가운데를 정하는 데 쓰여요.'),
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
                child: const Text('바꾸기'),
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
      _showMessage(error ?? '내 위치를 바꿨어요.');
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
      message: '계정과 통화내역, 채팅, 프로필 사진, 이 휴대폰에 저장된 분석과 호감도 기록이 모두 삭제되고 되돌릴 수 없어요.',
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

enum _PhotoAction { main, delete }

class _PhotoSheet extends StatelessWidget {
  const _PhotoSheet({
    required this.image,
    required this.isMain,
    required this.canDelete,
  });

  final ImageProvider image;
  final bool isMain;
  final bool canDelete;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: ColoredBox(
                color: AppColors.lavender,
                child: Image(
                  image: image,
                  fit: BoxFit.cover,
                  semanticLabel: isMain ? '내 대표 사진' : '내 사진',
                  errorBuilder: _photoError,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 18),
      if (isMain)
        Text(
          '처음 공개될 때 보이는 대표 사진이에요',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        )
      else
        FilledButton(
          onPressed: () => Navigator.pop(context, _PhotoAction.main),
          child: const Text('대표 사진으로 하기'),
        ),
      const SizedBox(height: 10),
      if (canDelete)
        FilledButton(
          style: AppTheme.quietButton(
            AppColors.lavender,
            foreground: AppColors.error,
          ),
          onPressed: () => Navigator.pop(context, _PhotoAction.delete),
          child: const Text('사진 지우기'),
        )
      else
        Text(
          '사진은 한 장 이상 있어야 해서 지울 수 없어요',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
    ],
  );
}

Widget _photoError(BuildContext _, Object _, StackTrace? _) => const Center(
  child: Icon(Icons.broken_image_outlined, color: AppColors.sub),
);

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    super.key,
    required this.image,
    required this.label,
    required this.isMain,
    required this.onTap,
  });

  final ImageProvider image;
  final String label;
  final bool isMain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: isMain ? '$label, 대표 사진' : label,
    excludeSemantics: true,
    child: Squish(
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: AppColors.lavender),
              Image(
                image: image,
                fit: BoxFit.cover,
                errorBuilder: _photoError,
              ),
              if (isMain)
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      '대표',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Squish(
    child: Material(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : onTap,
        child: Center(
          child:
              busy
                  ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      semanticsLabel: '사진 처리 중',
                    ),
                  )
                  : const Icon(
                    Icons.add_rounded,
                    size: 32,
                    color: AppColors.primary,
                    semanticLabel: '사진 추가',
                  ),
        ),
      ),
    ),
  );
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
