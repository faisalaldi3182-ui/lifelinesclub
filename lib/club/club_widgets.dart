import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import 'club_theme.dart';

// ---------------------------------------------------------------------------
// الرأس المنحني
// ---------------------------------------------------------------------------

/// رأس أسود بحافة سفلية منحنية (الرئيسية والقوائم).
class ClubCurvedHeader extends StatelessWidget {
  const ClubCurvedHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 28),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ClipPath(
      clipper: const _BottomCurve(),
      child: Container(
        width: double.infinity,
        color: Club.header,
        child: Padding(
          padding: padding.copyWith(top: padding.top + top),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _BottomCurve extends CustomClipper<Path> {
  const _BottomCurve();

  @override
  Path getClip(Size size) {
    const c = Club.headerCurve;
    return Path()
      ..lineTo(0, size.height - c)
      ..quadraticBezierTo(size.width / 2, size.height + c, size.width, size.height - c)
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// ورقة بيضا بحافة علوية منحنية فوق خلفية سودا (الدخول، الدفع، التفاصيل).
class ClubSheet extends StatelessWidget {
  const ClubSheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 30, 22, 0),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const _TopCurve(),
    child: ColoredBox(
      color: Club.surface,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class _TopCurve extends CustomClipper<Path> {
  const _TopCurve();

  @override
  Path getClip(Size size) {
    const c = Club.headerCurve;
    return Path()
      ..moveTo(0, c)
      ..quadraticBezierTo(size.width / 2, -c, size.width, c)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// شاشة بخلفية سودا فوق + ورقة بيضا منحنية تحت.
class ClubInkScaffold extends StatelessWidget {
  const ClubInkScaffold({
    super.key,
    required this.top,
    required this.body,
    this.bottom,
    this.sheetPadding = const EdgeInsets.fromLTRB(22, 30, 22, 0),
  });

  final Widget top;
  final Widget body;
  final Widget? bottom;
  final EdgeInsets sheetPadding;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Club.header,
      body: Column(
        children: [
          SizedBox(height: inset.top),
          DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: top,
          ),
          Expanded(
            // الورقة بعرض الشاشة كله حتى لو محتواها صغير (السلة الفاضية)
            child: SizedBox.expand(
              child: ClubSheet(padding: sheetPadding, child: body),
            ),
          ),
          if (bottom != null)
            ColoredBox(
              color: Club.surface,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + inset.bottom),
                child: bottom,
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// الأزرار
// ---------------------------------------------------------------------------

/// زرار دائري أبيض 44 (رجوع، سلة، إشعارات).
class ClubCircleButton extends StatelessWidget {
  const ClubCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.badge,
    this.dot = false,
    this.background,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final int? badge;
  final bool dot;
  final Color? background;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final button = Material(
      color: background ?? Club.surface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 21, color: iconColor ?? Club.text),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          button,
          if (badge != null && badge! > 0)
            PositionedDirectional(
              top: -2,
              end: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18),
                height: 18,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Club.lime,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$badge',
                  style: ClubText.tiny.copyWith(color: Club.ink),
                ),
              ),
            )
          else if (dot)
            PositionedDirectional(
              top: 9,
              start: 11,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: Club.heart,
                  shape: BoxShape.circle,
                  border: Border.all(color: Club.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// زرار الرجوع (السهم بيتقلب مع اتجاه اللغة لوحده).
class ClubBackButton extends StatelessWidget {
  const ClubBackButton({super.key, this.background, this.iconColor});

  final Color? background;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => ClubCircleButton(
    icon: Icons.arrow_back_rounded,
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    background: background,
    iconColor: iconColor,
    onTap: () => Navigator.of(context).maybePop(),
  );
}

/// الزرار الأساسي: ليموني بحواف دائرية.
class ClubPrimaryButton extends StatelessWidget {
  const ClubPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: Club.buttonHeight,
    width: double.infinity,
    child: FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Club.lime,
        foregroundColor: Club.ink,
        disabledBackgroundColor: Club.lime.withValues(alpha: 0.5),
        disabledForegroundColor: Club.ink.withValues(alpha: 0.6),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: loading
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: Club.ink),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label))),
              ],
            ),
    ),
  );
}

/// زرار بإطار أسود (اختيار تاني بجانب الأساسي).
class ClubOutlineButton extends StatelessWidget {
  const ClubOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Club.strong,
        side: BorderSide(color: Club.strong, width: 1.5),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), SizedBox(width: 6)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label))),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// عناصر صغيرة
// ---------------------------------------------------------------------------

/// شارة صغيرة ملوّنة.
class ClubPill extends StatelessWidget {
  const ClubPill(
    this.label, {
    super.key,
    this.background,
    this.color,
    this.height = 26,
  });

  final String label;
  final Color? background;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: background ?? Club.okBg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Align(
      widthFactor: 1,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ClubText.tiny.copyWith(color: color ?? Club.okText),
      ),
    ),
  );
}

/// زر ليموني بارتفاع صغير جوه الكروت.
class ClubSmallButton extends StatelessWidget {
  const ClubSmallButton({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Club.lime,
        foregroundColor: Club.ink,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: ClubText.bodyBold,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label))),
        ],
      ),
    ),
  );
}

/// خطوات الحالة: دوائر بينها خط، واللي تمّ ليموني ([done] = آخر خطوة تمّت).
class ClubSteps extends StatelessWidget {
  const ClubSteps({super.key, required this.icons, required this.labels, required this.done});

  final List<IconData> icons;
  final List<String> labels;
  final int done;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          for (final (i, icon) in icons.indexed) ...[
            if (i > 0)
              Expanded(child: Container(height: 4, color: i <= done ? Club.lime : Club.line)),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: i <= done ? Club.lime : Club.surfaceAlt, shape: BoxShape.circle),
              child: Icon(icon, size: 17, color: i <= done ? Club.ink : Club.muted),
            ),
          ],
        ],
      ),
      const SizedBox(height: 4),
      Row(
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: i == 0
                    ? TextAlign.start
                    : i == labels.length - 1
                    ? TextAlign.end
                    : TextAlign.center,
                style: ClubText.small.copyWith(
                  color: i <= done ? Club.text : Club.muted,
                  fontWeight: i <= done ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

/// تبويبات على شكل كبسولة (شغّالة / منتهية).
class ClubSegmented extends StatelessWidget {
  const ClubSegmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.onInk = true,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  /// فوق الرأس الأسود (وإلا فوق خلفية بيضا).
  final bool onInk;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: onInk ? Club.inkSoft : Club.surface,
      borderRadius: BorderRadius.circular(99),
      border: onInk ? null : Border.all(color: Club.line),
    ),
    child: Row(
      children: [
        for (final (i, label) in labels.indexed)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: Duration(milliseconds: 180),
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == index
                      ? (onInk ? Club.lime : Club.strong)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ClubText.body.copyWith(
                    fontSize: 13,
                    fontWeight: i == index ? FontWeight.w700 : FontWeight.w600,
                    color: i == index
                        ? (onInk ? Club.ink : Club.onStrong)
                        : (onInk ? Club.onInkDim : Club.muted),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// كارت أبيض بحدود خفيفة.
class ClubCard extends StatelessWidget {
  const ClubCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.borderColor,
    this.border = true,
    this.borderWidth = 1,
    this.radius = Club.radius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;
  final bool border;
  final double borderWidth;
  final double radius;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? Club.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: !border
          ? BorderSide.none
          : BorderSide(color: borderColor ?? Club.line, width: borderWidth),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// شعار المركز: صورة، أو أول حرف على خلفية لون الفئة.
class ClubLogo extends StatelessWidget {
  const ClubLogo({
    super.key,
    required this.name,
    this.url = '',
    this.size = 52,
    this.circle = false,
    this.tone,
  });

  final String name;
  final String url;
  final double size;
  final bool circle;
  final CategoryTone? tone;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? (bg: Club.ink, fg: Club.lime, icon: Icons.store);
    final letter = name.trim().isEmpty ? '•' : name.trim().characters.first;
    final radius = circle ? size / 2 : size * 0.3;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: t.bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontWeight: FontWeight.w700,
          fontSize: size * 0.38,
          color: t.fg,
        ),
      ),
    );
    if (url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// مربع أيقونة الفئة (أو صورة العنصر لو موجودة).
class ClubThumb extends StatelessWidget {
  const ClubThumb({
    super.key,
    required this.tone,
    this.imageUrl,
    this.size = 52,
  });

  final CategoryTone tone;
  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      alignment: Alignment.center,
      child: Icon(tone.icon, color: tone.fg, size: size * 0.48),
    );
    final url = imageUrl ?? '';
    if (url.isEmpty) return box;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => box,
      ),
    );
  }
}

/// السعر "149 ر.س" (والسعر قبل الخصم مشطوب).
class ClubPrice extends StatelessWidget {
  const ClubPrice(
    this.price, {
    super.key,
    this.original,
    this.style,
    this.prefix,
  });

  final String price;
  final String? original;
  final TextStyle? style;
  final String? prefix;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      if (original != null) ...[
        Text(
          original!,
          style: ClubText.small.copyWith(
            color: Club.faint,
            decoration: TextDecoration.lineThrough,
          ),
        ),
        const SizedBox(width: 6),
      ],
      Text(
        '${prefix == null ? '' : '$prefix '}$price ${'club.sar'.tr()}',
        style: style ?? ClubText.price,
      ),
    ],
  );
}

/// رسالة فاضية / خطأ في نص الشاشة.
class ClubEmpty extends StatelessWidget {
  const ClubEmpty({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: Club.okBg,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Club.okText, size: 32),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: ClubText.title),
        if (body != null) ...[
          const SizedBox(height: 6),
          Text(
            body!,
            textAlign: TextAlign.center,
            style: ClubText.small.copyWith(height: 1.6, fontSize: 13),
          ),
        ],
        if (action != null && onAction != null) ...[
          const SizedBox(height: 18),
          SizedBox(
            width: 220,
            child: ClubPrimaryButton(label: action!, onPressed: onAction),
          ),
        ],
      ],
    ),
  );
}

/// عنوان قسم مع رابط اختياري ("قريب منك ... اعرض الخريطة").
class ClubSectionTitle extends StatelessWidget {
  const ClubSectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: ClubText.section)),
      if (action != null)
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: Club.strong,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 32),
            textStyle: ClubText.bodyBold.copyWith(fontSize: 13),
          ),
          child: Text(action!),
        ),
    ],
  );
}

/// مقبض الشيت (الخط الرمادي الصغير).
class ClubHandle extends StatelessWidget {
  const ClubHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 48,
      height: 4,
      decoration: BoxDecoration(
        color: Club.handle,
        borderRadius: BorderRadius.circular(99),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// شريط التنقل
// ---------------------------------------------------------------------------

typedef ClubNavItem = ({IconData icon, String label});

class ClubNavBar extends StatelessWidget {
  const ClubNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onSelected,
  });

  final List<ClubNavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        color: Club.surface,
        border: Border(top: BorderSide(color: Club.line)),
      ),
      padding: EdgeInsets.only(top: 8, bottom: 8 + bottom),
      child: Row(
        children: [
          for (final (i, item) in items.indexed)
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                label: item.label,
                excludeSemantics: true,
                child: InkResponse(
                  onTap: () => onSelected(i),
                  radius: 36,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 48,
                        height: 30,
                        decoration: BoxDecoration(
                          color: i == index ? Club.lime : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Icon(
                          item.icon,
                          size: 21,
                          color: i == index ? Club.ink : Club.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ClubText.tiny.copyWith(
                          fontWeight: i == index ? FontWeight.w700 : FontWeight.w600,
                          color: i == index ? Club.strong : Club.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
