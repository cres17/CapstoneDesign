import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../models/date_spot.dart';
import '../../models/place_filter.dart';
import '../../services/daon_api.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/place/place_cards.dart';
import '../../widgets/place/place_filter_bar.dart';
import '../../widgets/soft/middle_point_stage.dart';
import '../../widgets/soft/soft_motion.dart';
import '../../widgets/soft_card.dart';
import '../../widgets/state_message.dart';
import '../chat/chat_screen.dart';
import 'place_detail_screen.dart';

typedef Coordinates = ({double latitude, double longitude});

class DateRecommendationScreen extends StatefulWidget {
  const DateRecommendationScreen({
    super.key,
    this.api,
    this.locate = currentCoordinates,
    this.openMap = openInMap,
    this.openChat = openChatRoom,
    this.partnerId,
  });

  final DaonApi? api;

  /// 내 현재 위치. 얻지 못하면 이유를 담은 [ApiException].
  final Future<Coordinates> Function() locate;
  final MapOpener openMap;

  /// 장소를 공유한 뒤 그 상대와의 채팅방으로 간다.
  final ChatOpener openChat;

  /// 채팅방에서 열었을 때의 상대. 누구와 갈지 다시 묻지 않는다.
  final int? partnerId;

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
  final _query = TextEditingController();
  DatePartner? _partner;
  Coordinates? _middle;

  /// 종류 번호마다 받아 둔 장소. 비어 있으면 아직 추천받지 않은 것이다.
  final Map<int, List<DateSpot>> _spots = {};
  PlaceFilter _filter = const PlaceFilter();
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _recommend() async {
    if (_loading) return;
    final met =
        MediaQuery.disableAnimationsOf(context)
            ? Future<void>.value()
            : Future<void>.delayed(MiddlePointStage.arrival);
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
      final known =
          partners.where((partner) => partner.id == widget.partnerId).firstOrNull;
      final partner =
          known ??
          (partners.length == 1 ? partners.single : await _choose(partners));
      if (partner == null || !mounted) return;
      final latitude = partner.latitude;
      final longitude = partner.longitude;
      if (latitude == null || longitude == null) {
        throw ApiException('${partner.nickname}님의 위치가 없어 중간 지점을 찾을 수 없어요.');
      }
      final mine = await widget.locate();
      final middle = (
        latitude: (mine.latitude + latitude) / 2,
        longitude: (mine.longitude + longitude) / 2,
      );
      final spots = await _find(middle, _filter.category);
      // 금방 찾았어도 두 사람이 장소로 들어가는 장면은 끝까지 보여 준다
      await met;
      if (!mounted) return;
      setState(() {
        _partner = partner;
        _middle = middle;
        _spots
          ..clear()
          ..[_filter.category.type] = spots;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _spots.clear();
          _error = error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<DateSpot>> _find(Coordinates middle, PlaceCategory category) =>
      _api.dateSpots(middle.latitude, middle.longitude, category: category);

  /// 처음 고른 종류의 장소는 그때 받는다.
  Future<void> _applyFilter(PlaceFilter filter) async {
    setState(() {
      _filter = filter;
      _error = null;
    });
    final type = filter.category.type;
    final middle = _middle;
    if (_spots.containsKey(type) || middle == null) return;
    try {
      final spots = await _find(middle, filter.category);
      // 기다리는 동안 다른 상대로 다시 추천받았으면 버린다
      if (mounted && _middle == middle) setState(() => _spots[type] = spots);
    } on ApiException catch (error) {
      if (mounted && _filter.category.type == type) {
        setState(() => _error = error.message);
      }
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

  void _open(DateSpot spot, DatePartner partner) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder:
          (_) => PlaceDetailScreen(
            api: _api,
            spot: spot,
            partnerId: partner.id,
            partnerNickname: partner.nickname,
            openMap: widget.openMap,
            onShared: () => _openChat(partner),
          ),
    ),
  );

  Future<void> _openChat(DatePartner partner) async {
    try {
      await widget.openChat(
        context,
        api: _api,
        partnerId: partner.id,
        nickname: partner.nickname,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final partner = _partner;
    final showsPlaces = _spots.isNotEmpty && !_loading;
    return TabPage(
      title: '데이트 장소',
      showBack: widget.partnerId != null,
      trailing:
          showsPlaces
              ? TextButton.icon(
                onPressed: _recommend,
                icon: const Icon(Icons.refresh_rounded, size: 22),
                label: const Text('다시 추천'),
              )
              : null,
      child:
          showsPlaces && partner != null
              ? _buildPlaces(partner)
              : _buildIntro(),
    );
  }

  Widget _buildPlaces(DatePartner partner) {
    final text = Theme.of(context).textTheme;
    final loaded = _spots[_filter.category.type];
    final found = _filter.apply(loaded ?? const []);
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          sliver: SliverList.list(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(
                  '${partner.nickname}님과 나의 가운데에서 가까운 곳이에요',
                  style: text.bodySmall,
                ),
              ),
              PlaceFilterBar(
                controller: _query,
                filter: _filter,
                onChanged: _applyFilter,
                countOf: (filter) => filter.apply(loaded ?? const []).length,
              ),
              if (found.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                  child: Text('${found.length}곳', style: text.bodySmall),
                ),
            ],
          ),
        ),
        if (found.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmpty(loaded),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverList.separated(
              itemCount: found.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, index) {
                final spot = found[index];
                return Appear.rise(
                  key: ValueKey(spot.id ?? spot.title),
                  order: index,
                  child: DatePlaceCard(spot: spot, onTap: () => _open(spot, partner)),
                );
              },
            ),
          ),
      ],
    );
  }

  /// 불러오는 중인지, 실패했는지, 정말 없는지, 조건 때문에 없는지 나눠 알린다.
  Widget _buildEmpty(List<DateSpot>? loaded) {
    if (_error != null) {
      return StateMessage.error(
        message: _error!,
        onRetry: () => _applyFilter(_filter),
      );
    }
    if (loaded == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final cleared = _filter.cleared();
    if (cleared.apply(loaded).isEmpty) {
      return StateMessage(
        icon: Icons.location_off_outlined,
        title: '가까운 곳이 없어요',
        description:
            '두 사람의 가운데에서 5km 안에 등록된 ${_filter.category.label} 장소가 없어요.',
      );
    }
    return StateMessage(
      icon: Icons.search_off_rounded,
      title: '조건에 맞는 곳이 없어요',
      description: '검색어를 줄이거나 거리를 넓혀 보세요.',
      actionLabel: '조건 지우기',
      onAction: () {
        _query.clear();
        _applyFilter(cleared);
      },
    );
  }

  Widget _buildIntro() {
    return Column(
      children: [
        Expanded(
          child:
              _loading || _error == null
                  ? _MiddlePoint(searching: _loading)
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

/// 두 사람 사이에서 만날 곳을 찾아 준다는 안내. 찾는 동안 두 사람이 가운데로 걸어온다.
class _MiddlePoint extends StatelessWidget {
  const _MiddlePoint({required this.searching});

  final bool searching;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          children: [
            MiddlePointStage(searching: searching),
            const SizedBox(height: 20),
            Text(
              '두 사람의 중간에서\n만날 곳을 찾아드려요',
              textAlign: TextAlign.center,
              style: text.headlineSmall,
            ),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: searching,
              child: Text(
                searching
                    ? '두 사람의 가운데를 찾고 있어요'
                    : '내 위치와 상대 위치의 가운데에서 가까운 맛집과 볼거리를 추천해요',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
