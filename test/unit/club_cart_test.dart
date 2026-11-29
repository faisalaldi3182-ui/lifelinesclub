import 'package:flutter_test/flutter_test.dart';
import 'package:lifeliensclub/club/club_cart.dart';
import 'package:lifeliensclub/models/car_wash_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

CartItem _item({
  String wash = 'w1',
  String id = 'p1',
  ItemKind kind = ItemKind.product,
  VehicleSize size = VehicleSize.any,
  double price = 100,
  double? installment,
  bool installmentEnabled = true,
  int qty = 1,
  int max = 4,
}) => CartItem(
  washId: wash,
  washName: 'Center $wash',
  washLogoUrl: '',
  packageId: id,
  nameAr: 'عنصر $id',
  nameEn: 'Item $id',
  kind: kind,
  category: 'oil',
  imageUrl: '',
  size: size,
  unitPrice: price,
  installmentPrice: installment,
  installmentEnabled: installmentEnabled,
  quantity: qty,
  maxQuantity: max,
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ClubCart.clear();
  });

  test('adding the same product twice merges quantities up to the max', () {
    ClubCart.add(_item(qty: 2));
    ClubCart.add(_item(qty: 3));
    expect(ClubCart.items.value, hasLength(1));
    expect(ClubCart.items.value.single.quantity, 4);
    expect(ClubCart.count, 4);
  });

  test('a package replaces itself instead of stacking', () {
    ClubCart.add(_item(kind: ItemKind.package, size: VehicleSize.sedan, max: 1));
    ClubCart.add(_item(kind: ItemKind.package, size: VehicleSize.sedan, max: 1));
    expect(ClubCart.items.value.single.quantity, 1);
    // حجم تاني = عنصر تاني
    ClubCart.add(_item(kind: ItemKind.package, size: VehicleSize.suv, max: 1));
    expect(ClubCart.items.value, hasLength(2));
  });

  test('totals use installment prices only for tabby/tamara', () {
    ClubCart.add(_item(id: 'a', price: 100, installment: 110, qty: 2));
    ClubCart.add(_item(wash: 'w2', id: 'b', price: 50));
    expect(ClubCart.total('card'), 250);
    expect(ClubCart.total('tabby'), 270);
  });

  test('installments need every item to allow them', () {
    ClubCart.add(_item(id: 'a'));
    expect(ClubCart.installmentAllowed, isTrue);
    ClubCart.add(_item(id: 'b', installmentEnabled: false));
    expect(ClubCart.installmentAllowed, isFalse);
  });

  test('cart is capped at 10 different items', () {
    for (var i = 0; i < ClubCart.maxItems; i++) {
      expect(ClubCart.add(_item(id: 'p$i')), isTrue);
    }
    expect(ClubCart.add(_item(id: 'extra')), isFalse);
  });

  test('request body carries only what the server needs', () {
    final body = _item(qty: 3, size: VehicleSize.sedan).toRequest();
    expect(body, {'washId': 'w1', 'packageId': 'p1', 'size': 'sedan', 'quantity': 3});
  });

  test('items survive a round trip through json', () {
    final item = _item(installment: 120, qty: 2);
    final back = CartItem.fromJson(item.toJson());
    expect(back.key, item.key);
    expect(back.quantity, 2);
    expect(back.installmentPrice, 120);
    expect(back.kind, ItemKind.product);
  });

  test('product order steps follow the fulfillment status', () {
    expect(ProductOrder({'fulfillment_status': 'new'}).step, 0);
    expect(ProductOrder({'fulfillment_status': 'contacted'}).step, 1);
    expect(ProductOrder({'fulfillment_status': 'completed'}).step, 2);
    expect(ProductOrder({}).step, 0);
  });
}
