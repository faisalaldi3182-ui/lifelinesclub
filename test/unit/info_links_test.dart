import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/info_links.dart';

void main() {
  test('splits email and WhatsApp number into link segments', () {
    final segments = parseInfoSegments(
      'للتواصل معنا:\n- البريد الإلكتروني: support@lifelines.sa\n- واتساب: 966532445349',
    );
    final links = segments.where((s) => s.isLink).toList();

    expect(links, hasLength(2));
    expect(links[0].text, 'support@lifelines.sa');
    expect(links[0].linkType, InfoLinkType.email);
    expect(links[0].uri.toString(), 'mailto:support@lifelines.sa');
    expect(links[1].text, '966532445349');
    expect(links[1].linkType, InfoLinkType.whatsapp);
    expect(links[1].uri.toString(), 'https://wa.me/966532445349');
  });

  test('joining all segments reproduces the original text exactly', () {
    const text = 'Email: support@lifelines.sa\n- WhatsApp: 966532445349.';
    expect(parseInfoSegments(text).map((s) => s.text).join(), text);
  });

  test('does not treat numbered clauses or short numbers as links', () {
    final segments = parseInfoSegments(
      '١. المعلومات\n1. Information\nVersion 1.0.0, 2024, 12345678',
    );
    expect(segments.where((s) => s.isLink), isEmpty);
  });

  test('strips + from international numbers in the WhatsApp link', () {
    final link = parseInfoSegments('Call +966532445349').last;
    expect(link.uri.toString(), 'https://wa.me/966532445349');
  });
}
