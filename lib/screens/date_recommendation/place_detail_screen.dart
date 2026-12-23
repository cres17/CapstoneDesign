import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/app_colors.dart';
import '../../constants/app_theme.dart';
import '../../models/date_spot.dart';
import '../../services/daon_api.dart';
import '../../widgets/partner_picker.dart';
import '../../widgets/photo_pager.dart';
import '../../widgets/place/place_cards.dart';
import '../../widgets/place/place_image.dart';
import '../../widgets/soft/soft_motion.dart';
import '../../widgets/soft/soft_panel.dart';
import '../../widgets/soft_sheet.dart';
import 'share_place_form.dart';

typedef MapOpener = Future<bool> Function(Uri uri);

Future<bool> openInMap(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

/// 장소 한 곳의 사진과 소개. 채팅에 공유하고 지도로 연다.
class PlaceDetailScreen extends StatefulWidget {
  const PlaceDetailScreen({
    super.key,
    required this.api,
    required this.spot,
    required this.partnerId,
    required this.partnerNickname,
    required this.onShared,
    this.openMap = openInMap,
  });

  final DaonApi api;
  final DateSpot spot;

  /// 함께 장소를 찾은 상대. 이 상대와의 채팅방에 공유한다.
  final int partnerId;
  final String partnerNickname;

  /// 공유한 뒤에 할 일
  final VoidCallback onShared;
  final MapOpener openMap;

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  PlaceDetail? _detail;
  String? _error;
  int _image = 0;

  @override
  void initState() {
    super.initState();
    if (widget.spot.id != null) _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final detail = await widget.api.placeDetail(widget.spot);
      if (mounted) setState(() => _detail = detail);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _openMap() async {
    var opened = false;
    try {
      opened = await widget.openMap(widget.spot.mapUri);
    } catch (_) {
      // 아래에서 안내한다
    }
    if (opened || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('지도를 열지 못했어요.')));
  }

  Future<void> _share() async {
    final shared = await showSoftSheet<bool>(
      context,
      builder:
          (_) => SharePlaceForm(
            api: widget.api,
            spot: widget.spot,
            partnerId: widget.partnerId,
            partnerNickname: widget.partnerNickname,
          ),
    );
    if ((shared ?? false) && mounted) widget.onShared();
  }

  Widget _buildImages(double height) {
    final spot = widget.spot;
    final images = switch (_detail?.images) {
      final List<String> images when images.isNotEmpty => images,
      _ => [spot.imageUrl],
    };
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            label: images.length > 1 ? '${spot.title} 사진 ${images.length}장' : null,
            child: PageView(
              onPageChanged: (index) => setState(() => _image = index),
              children: [
                for (final url in images)
                  PlaceImage(category: spot.category, url: url),
              ],
            ),
          ),
          const IgnorePointer(
            child: Align(alignment: Alignment.bottomCenter, child: WaveEdge()),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 26,
            child: PageDots(count: images.length, index: _image),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 84, child: Text(label, style: text.bodySmall)),
                Expanded(child: Text(value, style: text.bodyLarge)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetail() {
    final text = Theme.of(context).textTheme;
    final detail = _detail;
    final address = detail?.address ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail != null && detail.overview.isNotEmpty) ...[
          Text(detail.overview, style: text.bodyLarge?.copyWith(height: 1.6)),
          const SizedBox(height: 18),
        ],
        _buildRow('주소', address.isEmpty ? widget.spot.address : address),
        if (detail != null) ...[
          _buildRow('여는 시간', detail.hours),
          _buildRow('쉬는 날', detail.closed),
          _buildRow('대표 메뉴', detail.menu),
          _buildRow('이용 요금', detail.fee),
          _buildRow('전화', detail.tel),
        ] else if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Text(_error!, textAlign: TextAlign.center),
                TextButton(onPressed: _load, child: const Text('다시 시도')),
              ],
            ),
          )
        else if (widget.spot.id != null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final screen = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildImages(
                        math.min(screen.width * 0.8, screen.height * 0.42),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                widget.spot.title,
                                style: text.titleLarge,
                              ),
                            ),
                            const SizedBox(height: 10),
                            PlaceTags(spot: widget.spot),
                            const SizedBox(height: 14),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: PartnerChip(
                                id: widget.partnerId,
                                nickname: widget.partnerNickname,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildDetail(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Squish(
                          child: FilledButton(
                            style: AppTheme.quietButton(AppColors.lavender),
                            onPressed: _openMap,
                            child: const Text('지도'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 4,
                        child: Squish(
                          child: FilledButton(
                            // 번호가 없는 장소는 서버가 확인할 수 없어 공유하지 못한다
                            onPressed: widget.spot.id == null ? null : _share,
                            child: Text(
                              '${widget.partnerNickname}님에게 공유하기',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 0, 0),
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.ink,
                  fixedSize: const Size.square(46),
                ),
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
