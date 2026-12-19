import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../models/car_wash_models.dart';
import '../screens/customer/vehicles.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'club_cart.dart';
import 'club_data.dart';
import 'club_fly.dart';
import 'club_items.dart';
import 'club_theme.dart';

/// يجهّز العنصر للشراء (الحجم، السيارة، اللوحة). null = فيه شي ناقص، ووصلت
/// العميل رسالة به.
CartItem? clubBuildItem(BuildContext context, PackageListing listing, {SizePrice? price, int quantity = 1}) {
  final p = listing.package;
  final data = ClubScope.read(context);
  final chosen = price ?? clubPriceFor(p, data.primarySize);
  if (chosen == null) return null;
  if (p.soldOut) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('club.soldOut'.tr())));
    return null;
  }
  if (!ensureSignedIn(context, messageKey: 'guest.buyPackageMessage')) return null;

  // سيارة العميل لو حجمها نفس الحجم المختار (تفاصيلها بتظهر للمركز)
  final car = data.primaryVehicle;
  final sameCar = car != null && (car.size == chosen.size || chosen.size == VehicleSize.any) ? car : null;
  if (p.requiresPlate && (sameCar?.plate ?? '').isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('club.needPlate'.tr()),
        action: SnackBarAction(
          label: 'club.myCars'.tr(),
          textColor: Club.lime,
          onPressed: () => clubPush(context, '/club/cars', const MyVehiclesScreen()),
        ),
      ),
    );
    return null;
  }
  return CartItem.from(listing, price: chosen, quantity: quantity, vehicleId: sameCar?.id, plate: sameCar?.plate);
}

/// يضيف عنصر للسلة ويطيّر صورته لأيقونة السلة (من غير أي شريط).
/// [from] = المكان اللي الصورة بتطير منه. يرجّع false لو ما انضاف.
Future<bool> clubAddToCart(
  BuildContext context,
  PackageListing listing, {
  SizePrice? price,
  int quantity = 1,
  Rect? from,
}) async {
  final p = listing.package;
  final item = clubBuildItem(context, listing, price: price, quantity: quantity);
  if (item == null) return false;
  if (!ClubCart.add(item)) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('club.cartFull'.tr())));
    return false;
  }
  final tone = categoryTone(p.serviceCategory);
  final image = p.imageUrls.firstOrNull ?? '';
  final flying = image.isEmpty
      ? ColoredBox(color: tone.bg, child: Icon(tone.icon, color: tone.fg))
      : Image.network(
          image,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => ColoredBox(color: tone.bg, child: Icon(tone.icon, color: tone.fg)),
        );
  final source = from ?? Rect.fromCenter(center: MediaQuery.sizeOf(context).center(Offset.zero), width: 90, height: 90);
  await flyToCart(context, from: source, child: flying);
  return true;
}

/// العنصر يتضاف على طول من الكارت؟ (حجم واحد، أو حجم سيارة العميل موجود).
bool clubCanQuickAdd(PackageListing listing, VehicleSize? size) {
  final p = listing.package;
  if (!listing.wash.wash.isOpen || p.soldOut || p.prices.isEmpty) return false;
  if (p.prices.length == 1) return true;
  return size != null && p.prices.any((x) => x.size == size);
}
