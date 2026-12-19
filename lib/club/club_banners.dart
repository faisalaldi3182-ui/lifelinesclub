import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../models/banner_model.dart';
import '../widgets/dynamic_banner_slider.dart' show handleBannerTap;
import 'club_theme.dart';

/// بنرات إعلانية تتحكم فيها الإدارة من لوحة التحكم (البنرات ← المكان:
/// "الرئيسية بتاعة العملاء"). صورة بس، أو صورة + عنوان ووصف وخصم.
/// بتقلب لوحدها كل 5 ثواني، وما تظهرش خالص لو ما فيه بنرات.
class ClubBannerCarousel extends StatefulWidget {
  const ClubBannerCarousel({super.key, this.placement = BannerPlacement.customerHome, this.stream, this.gap = 0});

  final String placement;

  /// مسافة تحته (بس لو فيه بنرات).
  final double gap;

  /// للاختبارات بس.
  final Stream<List<ApiDoc>>? stream;

  @override
  State<ClubBannerCarousel> createState() => _ClubBannerCarouselState();
}

class _ClubBannerCarouselState extends State<ClubBannerCarousel> {
  late final Stream<List<ApiDoc>> _banners =
      widget.stream ?? watchDocs('/v1/banners', 'items', every: const Duration(minutes: 5));
  final _page = PageController();
  Timer? _timer;
  int _index = 0;
  int _count = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (_count < 2) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_page.hasClients) return;
      final next = (_index + 1) % _count;
      _page.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ApiDoc>>(
    stream: _banners,
    builder: (context, snap) {
      final banners = [
        for (final d in snap.data ?? const <ApiDoc>[])
          if (d.data()?['is_active'] == true)
            if (BannerModel.fromFirestore(d.id, d.data()!) case final b when b.showsIn(widget.placement)) b,
      ];
      if (banners.isEmpty) return const SizedBox.shrink();
      if (banners.length != _count) {
        _count = banners.length;
        if (_index >= _count) _index = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) => _restartTimer());
      }
      return Column(
        children: [
          SizedBox(
            height: 190,
            child: PageView.builder(
              controller: _page,
              itemCount: banners.length,
              onPageChanged: (i) {
                setState(() => _index = i);
                _restartTimer();
              },
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _BannerCard(banner: banners[i]),
              ),
            ),
          ),
          if (banners.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < banners.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _index ? Club.strong : Club.handle,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
          ],
          SizedBox(height: widget.gap),
        ],
      );
    },
  );
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.banner});

  final BannerModel banner;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final title = banner.title(lang);
    final subtitle = banner.subtitle(lang);
    final discount = banner.discountText(lang);
    final hasImage = banner.imageUrl.isNotEmpty;
    final textOnImage = !banner.imageOnly && (title.isNotEmpty || subtitle.isNotEmpty);
    return Semantics(
      button: banner.actionType != BannerActionType.none,
      label: title.isEmpty ? null : title,
      child: Material(
        color: Club.ink,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: banner.actionType == BannerActionType.none
              ? null
              : () => handleBannerTap(context, banner, userRole: 'customer'),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (hasImage)
                Image.network(
                  banner.imageUrl,
                  fit: BoxFit.cover,
                  cacheWidth: 1000,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              if (textOnImage && hasImage)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [Color(0xE6111614), Color(0x00111614)],
                    ),
                  ),
                ),
              if (textOnImage)
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (discount != null && discount.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: Club.lime, borderRadius: BorderRadius.circular(99)),
                          child: Text(discount, style: ClubText.tiny.copyWith(color: Club.ink)),
                        ),
                        const SizedBox(height: 8),
                      ],
                      SizedBox(
                        width: 220,
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ClubText.title.copyWith(color: Colors.white, fontSize: 18, height: 1.35),
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        SizedBox(
                          width: 220,
                          child: Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: ClubText.small.copyWith(color: Club.onInkDim),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
