/// تنظيف كود الكوبون من أي مسافات مخفية (قد تنتج عن الكاميرا) وتوحيد حالة الأحرف.
String sanitizeCouponCode(String rawCode) {
  return rawCode.replaceAll(RegExp(r'\s+'), '').toUpperCase();
}
