import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// أيقونة السلة الظاهرة حالياً (آخر شاشة اتفتحت) — هدف أنيميشن "طار للسلة".
abstract final class ClubCartTarget {
  static final List<GlobalKey> _stack = [];

  /// بيزيد مع كل وصول، وزرار السلة بيعمل نبضة لما يتغيّر.
  static final ValueNotifier<int> arrivals = ValueNotifier(0);

  static void register(GlobalKey key) {
    _stack
      ..remove(key)
      ..add(key);
  }

  static void unregister(GlobalKey key) => _stack.remove(key);

  /// مكان أيقونة السلة الظاهرة على الشاشة (لو فيه).
  static Rect? get rect {
    for (final key in _stack.reversed) {
      final box = key.currentContext?.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        final offset = box.localToGlobal(Offset.zero);
        return offset & box.size;
      }
    }
    return null;
  }
}

/// مكان ويدجت على الشاشة (المصدر اللي الصورة بتطير منه).
Rect? clubRectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// صورة المنتج بتطير في قوس من [from] لحد أيقونة السلة وتصغر جواها.
/// لو ما فيه سلة ظاهرة، بيكتفي بالنبضة والاهتزاز.
Future<void> flyToCart(BuildContext context, {required Rect from, required Widget child}) async {
  HapticFeedback.lightImpact();
  final target = ClubCartTarget.rect;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (target == null || overlay == null) {
    ClubCartTarget.arrivals.value++;
    return;
  }
  final controller = AnimationController(
    vsync: overlay,
    duration: const Duration(milliseconds: 720),
  );
  final start = from.center;
  final end = target.center;
  final size = math.min(math.min(from.width, from.height), 120.0).clamp(36.0, 120.0);
  // نقطة تحكم فوق الخط عشان الحركة تبقى قوس
  final control = Offset((start.dx + end.dx) / 2, math.min(start.dy, end.dy) - 140);

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        final t = Curves.easeInOutCubic.transform(controller.value);
        final p = _bezier(start, control, end, t);
        final scale = 1 - 0.78 * t;
        final s = size * scale;
        return Positioned(
          left: p.dx - s / 2,
          top: p.dy - s / 2,
          width: s,
          height: s,
          child: IgnorePointer(
            child: Opacity(
              opacity: t > 0.92 ? (1 - t) / 0.08 : 1,
              child: Transform.rotate(
                angle: -0.5 * t,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(s * 0.28),
                    boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 6))],
                  ),
                  child: ClipRRect(borderRadius: BorderRadius.circular(s * 0.28), child: child),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
  overlay.insert(entry);
  try {
    await controller.forward();
  } finally {
    entry.remove();
    controller.dispose();
    HapticFeedback.selectionClick();
    ClubCartTarget.arrivals.value++;
  }
}

Offset _bezier(Offset a, Offset c, Offset b, double t) {
  final u = 1 - t;
  return a * (u * u) + c * (2 * u * t) + b * (t * t);
}

/// نبضة صغيرة كل ما حاجة توصل السلة.
class ClubCartBounce extends StatefulWidget {
  const ClubCartBounce({super.key, required this.child});

  final Widget child;

  @override
  State<ClubCartBounce> createState() => _ClubCartBounceState();
}

class _ClubCartBounceState extends State<ClubCartBounce> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    ClubCartTarget.arrivals.addListener(_bounce);
  }

  void _bounce() {
    if (mounted) _c.forward(from: 0);
  }

  @override
  void dispose() {
    ClubCartTarget.arrivals.removeListener(_bounce);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final v = _c.value;
      // 1 ← 1.28 ← 0.94 ← 1
      final scale = v < 0.4
          ? 1 + 0.28 * (v / 0.4)
          : v < 0.75
          ? 1.28 - 0.34 * ((v - 0.4) / 0.35)
          : 0.94 + 0.06 * ((v - 0.75) / 0.25);
      return Transform.scale(scale: scale, child: child);
    },
    child: widget.child,
  );
}
