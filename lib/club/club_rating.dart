import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'club_cart.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// "وش رأيك في غسلة أمس؟" — بيظهر مرة لكل زيارة لحد ما يقيّم أو يقول "لاحقاً".
Future<void> showClubRatingSheet(
  BuildContext context,
  PendingRating visit, {
  RatingService service = const RatingService(),
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Club.surface,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(34))),
  builder: (_) => _RatingSheet(visit: visit, service: service),
);

class _RatingSheet extends StatefulWidget {
  const _RatingSheet({required this.visit, required this.service});

  final PendingRating visit;
  final RatingService service;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  int _stars = 0;
  final _tags = <String>{};
  final _comment = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_stars == 0) return;
    setState(() => _busy = true);
    try {
      await widget.service.submit(widget.visit, stars: _stars, tags: _tags.toList(), comment: _comment.text);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text('club.rateThanks'.tr())));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('club.rateFailed'.tr())));
    }
  }

  Future<void> _later() async {
    Navigator.of(context).pop();
    try {
      await widget.service.skip(widget.visit);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.visit;
    final labels = ['', 'club.stars1', 'club.stars2', 'club.stars3', 'club.stars4', 'club.stars5'];
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 14, 24, 16 + MediaQuery.viewInsetsOf(context).bottom + MediaQuery.paddingOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ClubHandle(),
            const SizedBox(height: 16),
            ClubLogo(name: v.washName, url: v.washLogoUrl, size: 64, circle: true),
            const SizedBox(height: 12),
            Text(
              v.isProduct ? 'club.rateTitleProduct'.tr() : 'club.rateTitle'.tr(),
              textAlign: TextAlign.center,
              style: ClubText.title.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 4),
            Text(
              [v.washName, if (v.branchName.isNotEmpty) v.branchName].join(' • '),
              style: ClubText.small.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    Semantics(
                      button: true,
                      selected: i <= _stars,
                      label: 'club.starsN'.plural(i),
                      child: IconButton(
                        iconSize: 42,
                        onPressed: () => setState(() => _stars = i),
                        icon: Icon(
                          i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: i <= _stars ? Club.star : Club.handle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_stars > 0) Text(labels[_stars].tr(), style: ClubText.bodyBold),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in RatingService.tags)
                  FilterChip(
                    label: Text('club.tag.$t'.tr()),
                    selected: _tags.contains(t),
                    onSelected: (on) => setState(() => on ? _tags.add(t) : _tags.remove(t)),
                    showCheckmark: false,
                    selectedColor: Club.okBg,
                    backgroundColor: Club.surface,
                    side: BorderSide(color: _tags.contains(t) ? Club.okText : Club.line, width: 1.5),
                    shape: const StadiumBorder(),
                    labelStyle: ClubText.body.copyWith(
                      fontSize: 13,
                      color: _tags.contains(t) ? Club.okText : Club.text,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _comment,
              maxLines: 3,
              maxLength: 500,
              style: ClubText.body,
              decoration: InputDecoration(
                hintText: 'club.rateCommentHint'.tr(),
                hintStyle: ClubText.small.copyWith(fontSize: 14),
                filled: true,
                fillColor: Club.bg,
                counterText: '',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            ClubPrimaryButton(
              label: 'club.rateSend'.tr(),
              loading: _busy,
              onPressed: _stars == 0 ? null : _send,
            ),
            TextButton(
              onPressed: _busy ? null : _later,
              style: TextButton.styleFrom(foregroundColor: Club.muted),
              child: Text('club.later'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
