/// تقسيم نص صفحات المعلومات إلى أجزاء عادية وروابط قابلة للنقر
/// (بريد إلكتروني، ورقم واتساب) حتى تعرضها StaticInfoScreen.
enum InfoLinkType { email, whatsapp }

class InfoTextSegment {
  final String text;
  final InfoLinkType? linkType;

  const InfoTextSegment(this.text, [this.linkType]);

  bool get isLink => linkType != null;

  /// الرابط الذي يُفتح عند النقر — `null` للنص العادي.
  Uri? get uri {
    switch (linkType) {
      case InfoLinkType.email:
        return Uri(scheme: 'mailto', path: text);
      case InfoLinkType.whatsapp:
        return Uri.parse('https://wa.me/${text.replaceAll('+', '')}');
      case null:
        return null;
    }
  }
}

// المجموعة 1: بريد إلكتروني. المجموعة 2: رقم دولي من 9 إلى 15 خانة (بأرقام
// لاتينية فقط، فلا تتأثر أرقام البنود العربية مثل "١.").
final RegExp _linkPattern = RegExp(
  r'([\w.+-]+@[\w-]+(?:\.[\w-]+)+)|((?<!\d)\+?\d{9,15}(?!\d))',
);

List<InfoTextSegment> parseInfoSegments(String text) {
  final List<InfoTextSegment> segments = [];
  int cursor = 0;

  for (final match in _linkPattern.allMatches(text)) {
    if (match.start > cursor) {
      segments.add(InfoTextSegment(text.substring(cursor, match.start)));
    }
    segments.add(
      InfoTextSegment(
        match.group(0)!,
        match.group(1) != null ? InfoLinkType.email : InfoLinkType.whatsapp,
      ),
    );
    cursor = match.end;
  }

  if (cursor < text.length) {
    segments.add(InfoTextSegment(text.substring(cursor)));
  }
  return segments;
}
