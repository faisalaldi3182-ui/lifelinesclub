import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/contact_info.dart';

void main() {
  test('technical support and sales use their own WhatsApp numbers', () {
    expect(
      LifelinesWhatsapp.support.uri().toString(),
      'https://wa.me/966532445349',
    );
    expect(
      LifelinesWhatsapp.sales.uri().toString(),
      'https://wa.me/966545777418',
    );
  });

  test('the prefilled message is URL-encoded, Arabic included', () {
    final uri = LifelinesWhatsapp.sales.uri(
      message: 'السلام عليكم\nطلب #12 & شكراً',
    );

    expect(uri.host, 'wa.me');
    expect(uri.path, '/966545777418');
    expect(uri.queryParameters['text'], 'السلام عليكم\nطلب #12 & شكراً');
  });
}
