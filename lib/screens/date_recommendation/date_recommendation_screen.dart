import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/app_colors.dart';
import '../../models/date_spot.dart';
import '../../services/daon_api.dart';
import '../../widgets/between_us.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/state_message.dart';
import '../../widgets/tag.dart';

typedef Coordinates = ({double latitude, double longitude});

class DateRecommendationScreen extends StatefulWidget {
  const DateRecommendationScreen({
    super.key,
    this.api,
    this.locate = currentCoordinates,
    this.openMap = openInMap,
  });

  final DaonApi? api;

  /// 내 현재 위치. 얻지 못하면 이유를 담은 [ApiException].
  final Future<Coordinates> Function() locate;
  final Future<bool> Function(Uri uri) openMap;

  static Future<bool> openInMap(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static Future<Coordinates> currentCoordinates() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ApiException('휴대폰의 위치 서비스를 켜고 다시 시도해주세요.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const ApiException('중간 지점을 찾으려면 위치 권한이 필요해요.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const ApiException('휴대폰 설정에서 Daon의 위치 권한을 허용해주세요.');
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return (latitude: position.latitude, longitude: position.longitude);
    } on Exception {
      throw const ApiException('현재 위치를 가져오지 못했어요. 잠시 후 다시 시도해주세요.');
    }
  }

  @override
  State<DateRecommendationScreen> createState() =>
      _DateRecommendationScreenState();
}

class _DateRecommendationScreenState extends State<DateRecommendationScreen> {
  late final DaonApi _api = widget.api ?? DaonApi();
  List<DateSpot>? _spots;
  DatePartner? _partner;
  String? _error;
  bool _loading = false;

  Future<void> _recommend() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final partners = await _api.datePartners();
      if (!mounted) return;
      if (partners.isEmpty) {
        throw const ApiException('아직 데이트 단계까지 간 상대가 없어요. 통화내역에서 서로 동의하면 추천받을 수 있어요.');
      }
      final partner =
          partners.length == 1 ? partners.single : await _choose(partners);
      if (partner == null || !mounted) return;
      final latitude = partner.latitude;
      final longitude = partner.longitude;
      if (latitude == null || longitude == null) {
        throw ApiException('${partner.nickname}님의 위치가 없어 중간 지점을 찾을 수 없어요.');
      }
      final mine = await widget.locate();
      final spots = await _api.dateSpots(
        (mine.latitude + latitude) / 2,
        (mine.longitude + longitude) / 2,
      );
      if (!mounted) return;
      setState(() {
        _partner = partner;
        _spots = spots;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _spots = null;
          _error = error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<DatePartner?> _choose(List<DatePartner> partners) {
    return showDialog<DatePartner>(
      context: context,
      builder:
          (context) => SimpleDialog(
            title: const Text('상대방 선택'),
            children: [
              for (final partner in partners)
                SimpleDialogOption(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 10,
                  ),
                  onPressed: () => Navigator.pop(context, partner),
                  child: Row(
                    children: [
                      ProfileAvatar(userId: partner.id, size: 44),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          partner.nickname,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
    );
  }

  Future<void> _openMap(DateSpot spot) async {
    var opened = false;
    try {
      opened = await widget.openMap(spot.mapUri);
    } catch (_) {
      // 아래에서 안내한다
    }
    if (opened || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('지도를 열지 못했어요.')));
  }

  @override
  Widget build(BuildContext context) {
    final spots = _spots;
    return TabPage(
      title: '데이트 장소',
      trailing:
          spots == null || _loading
              ? null
              : TextButton.icon(
                onPressed: _recommend,
                icon: const Icon(Icons.refresh_rounded, size: 22),
                label: const Text('다시 추천'),
              ),
      child:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : spots == null
              ? _buildIntro()
              : spots.isEmpty
              ? const StateMessage(
                icon: Icons.location_off_outlined,
                title: '가까운 추천 장소가 없어요',
                description: '두 사람의 중간 지점에서 5km 안에 등록된 음식점이 없어요.',
              )
              : ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                itemCount: spots.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${_partner?.nickname ?? '상대방'}님과 나의 중간 지점에서 가까운 곳이에요.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    );
                  }
                  final spot = spots[index - 1];
                  return DatePlaceCard(
                    spot: spot,
                    onOpenMap: () => _openMap(spot),
                  );
                },
              ),
    );
  }

  Widget _buildIntro() {
    return Column(
      children: [
        Expanded(
          child:
              _error == null
                  ? const _MiddlePoint()
                  : StateMessage(
                    icon: Icons.info_outline_rounded,
                    title: '아직 추천할 수 없어요',
                    description: _error!,
                  ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SizedBox(
            width: double.infinity,
            child: BusyButton(
              label: '데이트장소 추천',
              icon: Icons.location_on_rounded,
              busy: _loading,
              onPressed: _recommend,
            ),
          ),
        ),
      ],
    );
  }
}

/// 두 사람 사이의 식당을 찾아 준다는 안내.
class _MiddlePoint extends StatelessWidget {
  const _MiddlePoint();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: BetweenUs(
                height: 172,
                lineY: 116,
                child: Stack(
                  alignment: Alignment.topCenter,
                  children: const [
                    SizedBox(width: 120, height: 122),
                    Icon(
                      Icons.location_on_rounded,
                      size: 128,
                      color: AppColors.pink,
                    ),
                    Positioned(
                      top: 24,
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.restaurant_rounded,
                          size: 28,
                          color: AppColors.pink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              '두 사람의 중간에서\n만날 곳을 찾아드려요',
              textAlign: TextAlign.center,
              style: text.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              '내 위치와 상대 위치의 가운데에서\n가까운 맛집을 추천해요',
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class DatePlaceCard extends StatelessWidget {
  const DatePlaceCard({super.key, required this.spot, required this.onOpenMap});

  final DateSpot spot;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final image = spot.imageUrl;
    const placeholder = ColoredBox(
      color: Color(0xFFFFD4E0),
      child: Center(
        child: Icon(Icons.restaurant_rounded, size: 56, color: Colors.white),
      ),
    );
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child:
                image == null
                    ? placeholder
                    : Image.network(
                      image,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => placeholder,
                      loadingBuilder:
                          (_, child, progress) =>
                              progress == null ? child : placeholder,
                    ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  spot.title,
                  style: text.titleLarge?.copyWith(fontSize: 21),
                ),
                if (spot.address.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(spot.address, style: text.bodySmall),
                ],
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    const Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [Tag('#데이트'), Tag('#맛집')],
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        textStyle: text.labelLarge?.copyWith(fontSize: 15),
                      ),
                      onPressed: onOpenMap,
                      icon: const Icon(Icons.location_on_rounded, size: 20),
                      label: const Text('위치 보기'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
