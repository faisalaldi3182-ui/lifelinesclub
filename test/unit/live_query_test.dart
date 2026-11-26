import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/core/api/api_client.dart';

void main() {
  test('the same API stream can be listened to more than once', () async {
    var calls = 0;
    final stream = liveQuery(() async => ++calls);
    // زي شاشة المنتجات: أيقونة السلة والقايمة بيسمعوا لنفس الـ stream
    final first = await stream.first;
    final second = await stream.first;
    expect(first, 1);
    expect(second, 2, reason: 'each listener gets its own fresh load');
  });

  test('two listeners at the same time both get data', () async {
    final stream = liveQuery(() async => 'ok');
    final results = await Future.wait([stream.first, stream.first]);
    expect(results, ['ok', 'ok']);
  });
}
