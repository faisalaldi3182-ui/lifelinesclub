/// منطق الألقاب الديناميكية (Loyalty Titles).
///
/// اللقب يُشتق من `completed_orders` في مستند المستخدم، وهذا الحقل تزيده
/// Cloud Function فقط عند اكتمال الطلب — التطبيق يقرأه ولا يكتبه أبداً.
enum LoyaltyTier { newMember, specialClient, placeOwner }

const int specialClientThreshold = 10;
const int placeOwnerThreshold = 20;

/// النقاط الممنوحة عند تقييم طلب مكتمل.
const int reviewRewardPoints = 50;

LoyaltyTier loyaltyTierFor(int completedOrders) {
  if (completedOrders >= placeOwnerThreshold) return LoyaltyTier.placeOwner;
  if (completedOrders >= specialClientThreshold) {
    return LoyaltyTier.specialClient;
  }
  return LoyaltyTier.newMember;
}

/// مفتاح الترجمة الخاص بكل لقب.
String loyaltyTitleKey(LoyaltyTier tier) {
  switch (tier) {
    case LoyaltyTier.newMember:
      return 'loyalty.newMember';
    case LoyaltyTier.specialClient:
      return 'loyalty.specialClient';
    case LoyaltyTier.placeOwner:
      return 'loyalty.placeOwner';
  }
}

/// الحالات التي تُعتبر "مكتملة" — نفس القيم التي تعتمدها لوحة الأدمن
/// و Cloud Function، والقيم مخزنة بالعربية في Firestore.
const Set<String> completedOrderStatuses = {'مكتمل', 'تم التسليم'};

bool isOrderCompleted(String? status) =>
    status != null && completedOrderStatuses.contains(status);

/// Firestore قد يعيد الأرقام كـ int أو double، أو لا يعيدها إطلاقاً
/// للمستخدمين القدامى الذين لا يملكون الحقل بعد.
int readCount(Object? value) => value is num ? value.toInt() : 0;
