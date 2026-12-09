import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// تقييمات المركز (المتوسط + آخر التعليقات).
class ClubRatingsList extends StatefulWidget {
  const ClubRatingsList({super.key, required this.washId});

  final String washId;

  @override
  State<ClubRatingsList> createState() => _ClubRatingsListState();
}

class _ClubRatingsListState extends State<ClubRatingsList> {
  late final Future<Map<String, dynamic>> _load =
      Api.get('/v1/catalog/centers/${Uri.encodeComponent(widget.washId)}/ratings');

  /// اللي العميل بلّغ عنها في الجلسة دي (السيرفر كمان بيخفيها عنه بعد كده)
  final Set<String> _reported = {};

  Future<void> _report(String id) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('club.reportTitle'.tr(), style: ClubText.title),
            ),
            for (final r in const ['abusive', 'spam', 'false', 'other'])
              ListTile(
                title: Text('club.reportReason_$r'.tr()),
                onTap: () => Navigator.pop(ctx, r),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (reason == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Api.post('/v1/catalog/ratings/${Uri.encodeComponent(id)}/report', {'reason': reason});
      if (!mounted) return;
      setState(() => _reported.add(id));
      messenger.showSnackBar(SnackBar(content: Text('club.reportThanks'.tr())));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text('club.reportFailed'.tr())));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _load,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
      }
      final data = snap.data;
      final list = [for (final r in (data?['ratings'] as List? ?? const [])) if (r is Map) r];
      final avg = (data?['average'] as num?)?.toDouble();
      final count = (data?['count'] as num?)?.toInt() ?? 0;
      if (snap.hasError || count == 0) {
        return ClubEmpty(icon: Icons.star_outline_rounded, title: 'club.noRatings'.tr(), body: 'club.noRatingsBody'.tr());
      }
      final lang = context.locale.languageCode;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClubCard(
            child: Row(
              children: [
                Text(avg!.toStringAsFixed(1), style: ClubText.h1.copyWith(fontSize: 34)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Stars(value: avg.round(), size: 18),
                      Text('club.ratingsCount'.plural(count), style: ClubText.small),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          for (final r in list.where((r) => !_reported.contains('${r['id']}'))) ...[
            ClubCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _Stars(value: (r['stars'] as num?)?.toInt() ?? 0, size: 15),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          [
                            if ('${r['customer_first_name'] ?? ''}'.isNotEmpty) '${r['customer_first_name']}',
                            if ('${r['branch_name'] ?? ''}'.isNotEmpty) '${r['branch_name']}',
                          ].join(' • '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ClubText.small,
                        ),
                      ),
                      if (apiDate(r['created_at']) case final d?)
                        Text(DateFormat.MMMd(lang).format(d), style: ClubText.small),
                      SizedBox(
                        width: 32,
                        height: 28,
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          tooltip: 'club.reportRating'.tr(),
                          icon: Icon(Icons.more_vert_rounded, color: Club.muted),
                          onSelected: (_) => _report('${r['id']}'),
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'report',
                              child: Row(
                                children: [
                                  const Icon(Icons.flag_outlined, size: 18),
                                  const SizedBox(width: 8),
                                  Text('club.reportRating'.tr()),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if ((r['tags'] as List?)?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final t in r['tags'] as List)
                          ClubPill('club.tag.$t'.tr(), background: Club.surfaceAlt, color: Club.text, height: 24),
                      ],
                    ),
                  ],
                  if ('${r['comment'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('${r['comment']}', style: ClubText.body.copyWith(fontWeight: FontWeight.w500, height: 1.6)),
                  ],
                  if ('${r['reply'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Club.surfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                        border: BorderDirectional(start: BorderSide(color: Club.lime, width: 3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('club.centerReply'.tr(), style: ClubText.small.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('${r['reply']}', style: ClubText.body.copyWith(fontWeight: FontWeight.w500, height: 1.5)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      );
    },
  );
}

class _Stars extends StatelessWidget {
  const _Stars({required this.value, required this.size});

  final int value;
  final double size;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= value ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i <= value ? Club.star : Club.handle),
      ],
    ),
  );
}
