import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

/// أقصى ضلع (بالبكسل) لأي صورة يختارها المستخدم قبل رفعها. 1600 تكفي لعرض
/// الصورة بعرض الشاشة كاملة على أي جوال، وتنزل بصورة كاميرا 12 ميجابكسل من
/// عدة ميجابايت إلى بضع مئات من الكيلوبايت.
const double kUploadMaxSide = 1600;
const int kUploadQuality = 82;

/// الـ binding الخاص بالتطبيق: نفس WidgetsFlutterBinding، مع حد أقصى عام
/// لأبعاد فك أي صورة (شبكة، asset، ملف) = أطول ضلع في شاشة الجهاز.
///
/// بدونه، صورة 4000×3000 مرفوعة من لوحة الإدارة تُفك في الذاكرة بحجمها
/// الكامل (~48MB) حتى لو ظهرت كمصغّرة صغيرة. الحد هنا يطبَّق تلقائيًا على كل
/// Image/DecorationImage في التطبيق — الحالية وأي شاشة جديدة — دون أن يتذكر
/// أحد إضافة cacheWidth. الصور الأصغر من الشاشة لا تُمس، ولو حدّدت الشاشة
/// نفسها مقاسًا أصغر (cacheWidth/ResizeImage) فهو المعتمد.
class AppBinding extends WidgetsFlutterBinding {
  AppBinding._();

  /// يُستدعى بدل WidgetsFlutterBinding.ensureInitialized() وقبل أي شيء آخر.
  static WidgetsBinding ensureInitialized() {
    if (!_created) {
      _created = true;
      AppBinding._();
    }
    return WidgetsBinding.instance;
  }

  static bool _created = false;

  int? _maxDecodeSide;

  int get _maxSide {
    if (_maxDecodeSide != null) return _maxDecodeSide!;
    final views = platformDispatcher.views;
    final size = views.isEmpty ? Size.zero : views.first.physicalSize;
    final longest = math.max(size.width, size.height).round();
    // لو لم تُعرف الشاشة بعد نستخدم 2048، ولا ننزل تحت 1080 أبدًا.
    return longest == 0
        ? 2048
        : (_maxDecodeSide = math.max(longest, 1080));
  }

  @override
  Future<ui.Codec> instantiateImageCodecWithSize(
    ui.ImmutableBuffer buffer, {
    ui.TargetImageSizeCallback? getTargetSize,
  }) {
    return super.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (int width, int height) {
        final requested =
            getTargetSize?.call(width, height) ?? const ui.TargetImageSize();
        return capTargetSize(requested, width, height, _maxSide);
      },
    );
  }
}

@visibleForTesting
ui.TargetImageSize capTargetSize(
  ui.TargetImageSize requested,
  int intrinsicWidth,
  int intrinsicHeight,
  int maxSide,
) {
  // المقاس الفعلي اللي هيتفك بيه لو ما تدخلناش (ضلع واحد محدد = يحافظ على النسبة).
  final rw = requested.width;
  final rh = requested.height;
  final int w;
  final int h;
  if (rw == null && rh == null) {
    w = intrinsicWidth;
    h = intrinsicHeight;
  } else if (rh == null) {
    w = rw!;
    h = (intrinsicHeight * rw / intrinsicWidth).round();
  } else {
    h = rh;
    w = rw ?? (intrinsicWidth * rh / intrinsicHeight).round();
  }

  final longest = math.max(w, h);
  if (longest <= maxSide) return requested;

  final scale = maxSide / longest;
  return ui.TargetImageSize(
    width: math.max(1, (w * scale).round()),
    height: math.max(1, (h * scale).round()),
  );
}

/// اختيار صورة للرفع — مصغّرة ومضغوطة دائمًا. أي شاشة تختار صورة لرفعها
/// تستخدم هذه الدالة بدل ImagePicker().pickImage مباشرة.
Future<File?> pickImageForUpload({
  ImageSource source = ImageSource.gallery,
  double maxSide = kUploadMaxSide,
  int quality = kUploadQuality,
}) async {
  final picked = await ImagePicker().pickImage(
    source: source,
    maxWidth: maxSide,
    maxHeight: maxSide,
    imageQuality: quality,
  );
  return picked == null ? null : File(picked.path);
}
