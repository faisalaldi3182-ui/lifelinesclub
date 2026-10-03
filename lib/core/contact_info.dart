/// أرقام واتساب الرسمية لـ Lifelines — كل زر يختار القناة حسب سياقه، ولا
/// يُكتب أي رقم يدوياً في الشاشات (حتى لا تتباعد الأرقام مرة أخرى).
///
/// الأرقام بالصيغة الدولية بدون "+" كما يتطلبها رابط wa.me.
enum LifelinesWhatsapp {
  /// الدعم الفني: المساعدة في الحساب والتطبيق والشكاوى.
  support('966532445349'),

  /// خدمة العملاء والمبيعات: الطلبات، عروض الأسعار، طلبات الشراكة.
  sales('966545777418');

  const LifelinesWhatsapp(this.number);

  final String number;

  /// رابط محادثة واتساب مع هذه القناة، مع رسالة جاهزة اختيارية.
  Uri uri({String? message}) => Uri.parse(
    message == null
        ? 'https://wa.me/$number'
        : 'https://wa.me/$number?text=${Uri.encodeComponent(message)}',
  );
}
