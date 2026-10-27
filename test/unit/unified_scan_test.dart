import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/screens/my_wash/unified_scan.dart';

void main() {
  test(
    'one scan: wash cards go to the card screen, coupons to the wallet',
    () async {
      final db = FakeFirebaseFirestore();
      await db.collection('single_use_coupons').doc('K7QM3XPA').set({
        'is_used': false,
        'discount_amount': 10,
      });

      // QR الكارت دايماً بالبادئة — كارت من غير ما نسأل قاعدة البيانات
      expect(
        await resolveScanTarget('LLWC:abcdefghijklmnopqrstuvwx', firestore: db),
        ScanTarget.washCard,
      );
      // كوبون خصم موجود (حتى لو اتمسح بمسافات أو حروف صغيرة)
      expect(
        await resolveScanTarget(' k7qm3xpa ', firestore: db),
        ScanTarget.discountCoupon,
      );
      // مش كوبون ← يتدوّر عليه ككود كارت قصير
      expect(
        await resolveScanTarget('ABCD2345', firestore: db),
        ScanTarget.washCard,
      );
    },
  );
}
