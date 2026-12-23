import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/daon_api.dart';
import 'partner_avatar.dart';

/// 상대가 올린 사진을 옆으로 넘겨 보는 창.
Future<void> showPhotos(
  BuildContext context, {
  required DaonApi api,
  required int userId,
  required String name,
}) => showDialog<void>(
  context: context,
  builder: (_) => _PhotosDialog(api: api, userId: userId, name: name),
);

class _PhotosDialog extends StatefulWidget {
  const _PhotosDialog({
    required this.api,
    required this.userId,
    required this.name,
  });

  final DaonApi api;
  final int userId;
  final String name;

  @override
  State<_PhotosDialog> createState() => _PhotosDialogState();
}

class _PhotosDialogState extends State<_PhotosDialog> {
  late final Future<List<int>> _photos = widget.api.photos(widget.userId);
  int _index = 0;

  Widget _buildPhotos(AsyncSnapshot<List<int>> loaded) {
    final photos = loaded.data;
    if (photos == null) {
      final error = loaded.error;
      return Center(
        child:
            error == null
                ? const CircularProgressIndicator()
                : Text(
                  error is ApiException ? error.message : '사진을 불러오지 못했어요.',
                  textAlign: TextAlign.center,
                ),
      );
    }
    if (photos.isEmpty) return const Center(child: Text('올린 사진이 없어요.'));
    return PageView.builder(
      itemCount: photos.length,
      onPageChanged: (index) => setState(() => _index = index),
      itemBuilder:
          (_, index) => Image(
            image: photoImage(widget.userId, photos[index]),
            fit: BoxFit.cover,
            semanticLabel: '${widget.name} 사진 ${index + 1} / ${photos.length}',
            errorBuilder:
                (_, _, _) => const Center(child: Text('사진을 불러오지 못했어요.')),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(34)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: FutureBuilder(
          future: _photos,
          builder:
              (context, loaded) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: ColoredBox(
                      color: AppColors.lavender,
                      child: SizedBox(
                        width: double.infinity,
                        height: (screen.width * 0.9).clamp(
                          160.0,
                          screen.height * 0.55,
                        ),
                        child: _buildPhotos(loaded),
                      ),
                    ),
                  ),
                  PageDots(count: loaded.data?.length ?? 0, index: _index),
                  const SizedBox(height: 10),
                  Text(
                    widget.name,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('닫기'),
                  ),
                ],
              ),
        ),
      ),
    );
  }
}

/// 여러 장 중 몇 번째인지. 한 장이면 보이지 않는다.
class PageDots extends StatelessWidget {
  const PageDots({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (count < 2) return const SizedBox.shrink();
    final still = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: Duration(milliseconds: still ? 0 : 260),
              curve: Curves.easeOutCubic,
              width: i == index ? 20 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color:
                    i == index ? AppColors.primary : const Color(0xFFD9BDF0),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
