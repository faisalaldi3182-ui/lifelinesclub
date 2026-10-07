import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import '../models/course_video.dart';
import 'loyalty_title_badge.dart';
import 'load_error_view.dart';

// أقسام الشاشة الرئيسية — منفصلة عن home_screen.dart حتى يبقى ترتيب الشاشة
// نفسه مقروءاً في مكان واحد (_buildHomeBodyContent).

/// القسم الأول: ترحيب صغير، وتحته في صف واحد: اسم العميل + شارة العضوية +
/// زر الماسح (QR) — يظهر فقط إذا مُرِّر [onScanTap] (المغاسل والأدمن).
class HomeGreetingHeader extends StatelessWidget {
  const HomeGreetingHeader({
    super.key,
    required this.userName,
    required this.completedOrders,
    required this.accentColor,
    required this.mutedColor,
    this.showLoyaltyBadge = true,
    this.onScanTap,
  });

  final String userName;
  final int completedOrders;

  /// الزائر بلا حساب لا لقب عضوية له.
  final bool showLoyaltyBadge;
  final Color accentColor;
  final Color mutedColor;
  final VoidCallback? onScanTap;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onScanTap = this.onScanTap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'home.greeting'.tr(),
          style: TextStyle(color: mutedColor, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  // الاسم يأخذ كل المساحة المتبقية بعد البادج، ويُختصر عند الطول.
                  Flexible(
                    child: Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (showLoyaltyBadge) ...[
                    const SizedBox(width: 10),
                    // عرض أقصى للبادج حتى لا يزاحم الاسم على الشاشات الضيقة
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: LoyaltyTitleBadge(
                        completedOrders: completedOrders,
                        color: accentColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onScanTap != null) ...[
              const SizedBox(width: 12),
              Tooltip(
                message: 'home.scanQr'.tr(),
                child: Material(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: onScanTap,
                    borderRadius: BorderRadius.circular(14),
                    child: const SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(
                        Icons.qr_code_scanner,
                        color: Colors.black,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// زر واحد في صف التنقل السريع.
class HomeQuickNavItem {
  const HomeQuickNavItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// القسم الثالث: أزرار التنقل السريع بعرض متساوٍ.
class HomeQuickNavRow extends StatelessWidget {
  const HomeQuickNavRow({
    super.key,
    required this.items,
    required this.accentColor,
    required this.mutedColor,
  });

  final List<HomeQuickNavItem> items;
  final Color accentColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _buildItem(items[i])),
        ],
      ],
    );
  }

  Widget _buildItem(HomeQuickNavItem item) {
    return Material(
      color: Colors.white.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
          child: Column(
            children: [
              Icon(item.icon, color: accentColor, size: 28),
              const SizedBox(height: 10),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: mutedColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// القسم الخامس: أحدث فيديوهات الأكاديمية في شريط أفقي. الضغط يفتح تبويب
/// الأكاديمية حيث التفاصيل والتشغيل.
class HomeAcademyVideosStrip extends StatefulWidget {
  const HomeAcademyVideosStrip({
    super.key,
    required this.onVideoTap,
    required this.accentColor,
    required this.mutedColor,
  });

  final VoidCallback onVideoTap;
  final Color accentColor;
  final Color mutedColor;

  @override
  State<HomeAcademyVideosStrip> createState() => _HomeAcademyVideosStripState();
}

class _HomeAcademyVideosStripState extends State<HomeAcademyVideosStrip> {
  static const int _maxVideos = 6;

  late final Stream<QuerySnapshot> _videosStream = FirebaseFirestore.instance
      .collection('education_videos')
      .limit(_maxVideos)
      .snapshots();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 170,
      child: StreamBuilder<QuerySnapshot>(
        stream: _videosStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return LoadErrorView(error: snapshot.error, compact: true);
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: widget.accentColor),
            );
          }
          final docs = snapshot.data?.docs ?? const [];
          if (docs.isEmpty) {
            return Center(
              child: Text(
                'home.noVideos'.tr(),
                style: TextStyle(color: widget.mutedColor),
              ),
            );
          }

          final String languageCode = context.locale.languageCode;
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: docs.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final video = CourseVideo.fromFirestore(
                docs[index].id,
                docs[index].data() as Map<String, dynamic>,
              );
              return _buildVideoCard(video, languageCode);
            },
          );
        },
      ),
    );
  }

  Widget _buildVideoCard(CourseVideo video, String languageCode) {
    final String videoId =
        YoutubePlayerController.convertUrlToId(video.videoUrl) ?? '';

    return SizedBox(
      width: 200,
      child: Material(
        color: Colors.white.withValues(alpha: 0.04),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onVideoTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    height: 110,
                    width: double.infinity,
                    color: Colors.black,
                    child: videoId.isEmpty
                        ? Icon(
                            Icons.video_library_rounded,
                            color: widget.mutedColor,
                            size: 36,
                          )
                        : Image.network(
                            YoutubePlayerController.getThumbnail(
                              videoId: videoId,
                            ),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.video_library_rounded,
                              color: widget.mutedColor,
                              size: 36,
                            ),
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: widget.accentColor,
                      size: 26,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: Text(
                  video.title(languageCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// آخر عنصر في الرئيسية: الدعم الفني عبر واتساب.
class HomeSupportCard extends StatelessWidget {
  const HomeSupportCard({
    super.key,
    required this.onContactTap,
    required this.accentColor,
    required this.mutedColor,
  });

  final VoidCallback onContactTap;
  final Color accentColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.support_agent_rounded,
              color: accentColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'home.supportTitle'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'home.supportSubtitle'.tr(),
                  style: TextStyle(color: mutedColor, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: onContactTap,
            icon: const Icon(Icons.chat_rounded, size: 16),
            label: Text(
              'home.contactUs'.tr(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366), // لون واتساب
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
