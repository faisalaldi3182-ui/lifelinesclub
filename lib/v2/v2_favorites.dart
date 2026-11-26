import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';

/// المفضلة في النسخة الجديدة (/v1/me/favorites) — المفتاح washId_itemId.
/// بتتحمّل مرة لكل جلسة وكل القلوب بتسمع لنفس [keys].
abstract final class V2Favorites {
  static final ValueNotifier<Set<String>> keys = ValueNotifier(const {});
  static StreamSubscription<List<ApiDoc>>? _sub;
  static String? _uid;

  static String keyOf(String washId, String itemId) => '${washId}_$itemId';

  static void start() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid == _uid) return;
    _uid = uid;
    _sub?.cancel();
    _sub = watchDocs('/v1/me/favorites', 'favorites', every: const Duration(minutes: 5)).listen(
      (docs) => keys.value = {
        for (final d in docs) keyOf('${d.data()?['wash_id']}', '${d.data()?['item_id']}'),
      },
      onError: (Object e) => debugPrint('⚠️ [Favorites] $e'),
    );
  }

  static bool contains(String washId, String itemId) =>
      keys.value.contains(keyOf(washId, itemId));

  /// `false` لو الزائر مش مسجّل (لازم يسجّل الأول).
  static Future<bool> toggle(String washId, String itemId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    final key = keyOf(washId, itemId);
    final had = keys.value.contains(key);
    // تحديث فوري للقلب، والسيرفر بيأكد
    keys.value = had ? ({...keys.value}..remove(key)) : {...keys.value, key};
    try {
      if (had) {
        await Api.delete('/v1/me/favorites', query: {'washId': washId, 'itemId': itemId});
      } else {
        await Api.put('/v1/me/favorites', {'wash_id': washId, 'item_id': itemId});
      }
    } catch (e) {
      debugPrint('⚠️ [Favorites] toggle: $e');
      keys.value = had ? {...keys.value, key} : ({...keys.value}..remove(key));
    }
    return true;
  }
}
