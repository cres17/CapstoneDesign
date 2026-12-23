import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../constants/app_colors.dart';
import '../../models/date_spot.dart';
import '../../models/place_filter.dart';
import '../../services/daon_api.dart';
import '../../widgets/busy_button.dart';
import '../../widgets/partner_avatar.dart';
import '../../widgets/partner_picker.dart';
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
    this.fixedPartner = false,
  });

  final DaonApi? api;

  /// 내 현재 위치. 얻지 못하면 이유를 담은 [ApiException].
  final Future<Coordinates> Function() locate;
  final MapOpener openMap;

  /// 장소를 공유한 뒤 그 상대와의 채팅방으로 간다.
  final ChatOpener openChat;

  /// 처음에 골라 둘 상대. null이면 첫 상대다.
  final int? partnerId;

  /// 채팅방에서 연 것처럼 상대가 정해져 있어 바꿀 수 없는지
  final bool fixedPartner;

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

  /// 데이트 단계까지 간 상대. 아직 받지 못했으면 null이다.
  List<DatePartner>? _partners;
  DatePartner? _partner;
  Coordinates? _middle;

  /// 종류 번호마다 받아 둔 장소. 비어 있으면 아직 추천받지 않은 것이다.
  final Map<int, List<DateSpot>> _spots = {};
  PlaceFilter _filter = const PlaceFilter();
  String? _error;
  bool _loading = false;

  bool get _canSwitch => !widget.fixedPartner && _partners!.length > 1;

  @override
  void initState() {
    super.initState();
    _loadPartners();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadPartners() async {
    if (_error != null) setState(() => _error = null);
    try {
      final loaded = await _api.datePartners();
      if (!mounted) return;
      final chosen =
          loaded.where((partner) => partner.id == widget.partnerId).firstOrNull;
      setState(() {
        // 골라 둔 상대가 화면 밖에 있지 않도록 맨 앞에 둔다
        _partners = [
          if (chosen != null) chosen,
          for (final partner in loaded)
            if (partner != chosen) partner,
        ];
        _partner = widget.fixedPartner ? chosen : _partners!.firstOrNull;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  /// 찾기 전에 상대를 고른다.
  void _choose(DatePartner partner) => setState(() {
    _partner = partner;
    _error = null;
  });

  /// 장소를 보다가 다른 상대로 바꾸면 그 상대와의 가운데에서 다시 찾는다.
  Future<void> _switchPartner(DatePartner current) async {
    final partner = await showPartnerSheet(
      context,
      partners: _partners!,
      selected: current,
    );
    if (partner == null || partner.id == current.id || !mounted) return;
    _query.clear();
    setState(() {
      _partner = partner;
      _filter = _filter.withQuery('');
      // 앞 상대로 받던 장소가 늦게 와도 섞이지 않게 한다
      _middle = null;
      _spots.clear();
    });
    if (partner.hasLocation) await _recommend();
  }

  Future<void> _recommend() async {
    final partner = _partner;
    if (_loading || partner == null) return;
    final met =
        MediaQuery.disableAnimationsOf(context)
            ? Future<void>.value()
            : Future<void>.delayed(MiddlePointStage.arrival);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final mine = await widget.locate();
      final middle = (
        latitude: (mine.latitude + partner.latitude!) / 2,
        longitude: (mine.longitude + partner.longitude!) / 2,
      );
      final spots = await _find(middle, _filter.category);
      // 금방 찾았어도 두 사람이 장소로 들어가는 장면은 끝까지 보여 준다
      await met;
      if (!mounted) return;
      setState(() {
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
    final showsPlaces = partner != null && _spots.isNotEmpty && !_loading;
    return TabPage(
      title: '데이트 장소',
      heading: showsPlaces ? _buildHeading(partner) : null,
      showBack: widget.fixedPartner,
      trailing:
          showsPlaces
              ? IconButton(
                tooltip: '다시 추천',
                onPressed: _recommend,
                icon: const Icon(Icons.refresh_rounded),
              )
              : null,
      child: _buildBody(showsPlaces: showsPlaces),
    );
  }

  Widget _buildBody({required bool showsPlaces}) {
    final partners = _partners;
    final partner = _partner;
    if (partners == null) {
      return _error == null
          ? const Center(child: CircularProgressIndicator())
          : StateMessage.error(message: _error!, onRetry: _loadPartners);
    }
    if (partner == null) {
      return const StateMessage(
        icon: Icons.favorite_border_rounded,
        title: '함께 갈 상대가 아직 없어요',
        description: '통화내역에서 서로 데이트에 동의하면\n두 사람의 가운데에서 만날 곳을 찾아드려요.',
      );
    }
    return showsPlaces ? _buildPlaces(partner) : _buildIntro(partners, partner);
  }

  /// 목록을 내려도 누구와 갈 곳인지 남아 있는 제목. 누르면 상대를 바꾼다.
  Widget _buildHeading(DatePartner partner) {
    final heading = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileAvatar(userId: partner.id, size: 40),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            '${partner.nickname}님과 갈 곳',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontSize: 20),
          ),
        ),
        if (_canSwitch) ...[
          const SizedBox(width: 2),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.primary,
          ),
        ],
      ],
    );
    if (!_canSwitch) return heading;
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        hint: '상대 바꾸기',
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _switchPartner(partner),
          child: heading,
        ),
      ),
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

  Widget _buildIntro(List<DatePartner> partners, DatePartner partner) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canSwitch)
          PartnerStrip(
            partners: partners,
            selected: partner,
            onSelect: _loading ? null : _choose,
          ),
        Expanded(
          child:
              _loading || _error == null
                  ? _MiddlePoint(partner: partner, searching: _loading)
                  : StateMessage(
                    icon: Icons.info_outline_rounded,
                    title: '아직 추천할 수 없어요',
                    description: _error!,
                  ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: BusyButton(
            label: '${partner.nickname}님과 만날 곳 찾기',
            icon: Icons.location_on_rounded,
            busy: _loading,
            onPressed: partner.hasLocation ? _recommend : null,
          ),
        ),
      ],
    );
  }
}

/// 두 사람 사이에서 만날 곳을 찾아 준다는 안내. 찾는 동안 두 사람이 가운데로 걸어온다.
class _MiddlePoint extends StatelessWidget {
  const _MiddlePoint({required this.partner, required this.searching});

  final DatePartner partner;
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          children: [
            MiddlePointStage(
              searching: searching,
              partnerName: partner.nickname,
            ),
            const SizedBox(height: 20),
            Text(
              '${partner.nickname}님과 나의 중간에서\n만날 곳을 찾아드려요',
              textAlign: TextAlign.center,
              style: text.headlineSmall,
            ),
            const SizedBox(height: 6),
            Semantics(
              liveRegion: searching,
              child: Text(
                searching
                    ? '두 사람의 가운데를 찾고 있어요'
                    : partner.hasLocation
                    ? '두 사람의 가운데에서 가까운 맛집과 볼거리를 추천해요'
                    : '${partner.nickname}님이 위치를 등록하지 않아 아직 찾을 수 없어요',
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
