import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../core/loyalty_utils.dart';

/// بادج اللقب الديناميكي — يُستخدم في الشاشة الرئيسية وشاشة الحساب.
class LoyaltyTitleBadge extends StatelessWidget {
  final int completedOrders;
  final Color color;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const LoyaltyTitleBadge({
    super.key,
    required this.completedOrders,
    required this.color,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  IconData _iconFor(LoyaltyTier tier) {
    switch (tier) {
      case LoyaltyTier.newMember:
        return Icons.star_outline_rounded;
      case LoyaltyTier.specialClient:
        return Icons.star_rounded;
      case LoyaltyTier.placeOwner:
        return Icons.workspace_premium_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final LoyaltyTier tier = loyaltyTierFor(completedOrders);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_iconFor(tier), color: color, size: fontSize + 7),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              loyaltyTitleKey(tier).tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
