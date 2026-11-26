import 'package:flutter/painting.dart';

import 'car_wash_models.dart';

/// كتالوج السيارات اللي العميل بيختار منه في "سياراتي": كل الماركات (الأشهر
/// في السعودية الأول)، وموديلات الماركات الأشهر مع الحجم المقترح لكل موديل.
/// ماركة مش في الموديلات ← العميل بيكتب الموديل بنفسه.

class CarMake {
  const CarMake(this.key, this.ar, this.en);

  /// المفتاح اللي بيتحفظ (ثابت حتى لو الاسم المعروض اتغيّر).
  final String key;
  final String ar;
  final String en;

  String name(String languageCode) => languageCode == 'ar' ? ar : en;

  /// البحث بالعربي أو الإنجليزي.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty || ar.contains(q) || en.toLowerCase().contains(q);
  }
}

class CarModel {
  const CarModel(this.name, this.size);
  final String name;

  /// الحجم المقترح (العميل يقدر يغيّره).
  final VehicleSize size;
}

/// "أخرى": ماركة مش في اللستة ← العميل بيكتب اسمها.
const kOtherMakeKey = 'other';

const _s = VehicleSize.small;
const _d = VehicleSize.sedan;
const _u = VehicleSize.suv;
const _l = VehicleSize.large;

/// كل الماركات — الأشهر في السعودية الأول، وبعدها الباقي.
const List<CarMake> kCarMakes = [
  CarMake('toyota', 'تويوتا', 'Toyota'),
  CarMake('hyundai', 'هيونداي', 'Hyundai'),
  CarMake('nissan', 'نيسان', 'Nissan'),
  CarMake('kia', 'كيا', 'Kia'),
  CarMake('lexus', 'لكزس', 'Lexus'),
  CarMake('chevrolet', 'شيفروليه', 'Chevrolet'),
  CarMake('gmc', 'جي إم سي', 'GMC'),
  CarMake('ford', 'فورد', 'Ford'),
  CarMake('honda', 'هوندا', 'Honda'),
  CarMake('mazda', 'مازدا', 'Mazda'),
  CarMake('mitsubishi', 'ميتسوبيشي', 'Mitsubishi'),
  CarMake('isuzu', 'إيسوزو', 'Isuzu'),
  CarMake('changan', 'شانجان', 'Changan'),
  CarMake('geely', 'جيلي', 'Geely'),
  CarMake('mg', 'إم جي', 'MG'),
  CarMake('chery', 'شيري', 'Chery'),
  CarMake('haval', 'هافال', 'Haval'),
  CarMake('jetour', 'جيتور', 'Jetour'),
  CarMake('byd', 'بي واي دي', 'BYD'),
  CarMake('mercedes', 'مرسيدس بنز', 'Mercedes-Benz'),
  CarMake('bmw', 'بي إم دبليو', 'BMW'),
  CarMake('audi', 'أودي', 'Audi'),
  CarMake('volkswagen', 'فولكس واجن', 'Volkswagen'),
  CarMake('dodge', 'دودج', 'Dodge'),
  CarMake('jeep', 'جيب', 'Jeep'),
  CarMake('land_rover', 'لاند روفر', 'Land Rover'),
  CarMake('cadillac', 'كاديلاك', 'Cadillac'),
  CarMake('genesis', 'جينيسيس', 'Genesis'),
  CarMake('infiniti', 'إنفينيتي', 'Infiniti'),
  CarMake('suzuki', 'سوزوكي', 'Suzuki'),
  CarMake('ram', 'رام', 'RAM'),
  CarMake('lincoln', 'لينكون', 'Lincoln'),
  CarMake('chrysler', 'كرايسلر', 'Chrysler'),
  CarMake('porsche', 'بورشه', 'Porsche'),
  CarMake('tesla', 'تسلا', 'Tesla'),
  CarMake('lucid', 'لوسيد', 'Lucid'),
  CarMake('gac', 'جي إيه سي', 'GAC'),
  CarMake('hongqi', 'هونشي', 'Hongqi'),
  CarMake('tank', 'تانك', 'Tank'),
  CarMake('gwm', 'جريت وول', 'Great Wall (GWM)'),
  CarMake('exeed', 'إكسيد', 'Exeed'),
  CarMake('omoda', 'أومودا', 'Omoda'),
  CarMake('jaecoo', 'جايكو', 'Jaecoo'),
  CarMake('jac', 'جاك', 'JAC'),
  CarMake('baic', 'بايك', 'BAIC'),
  CarMake('dongfeng', 'دونغ فينغ', 'Dongfeng'),
  CarMake('bestune', 'بيستون', 'Bestune'),
  CarMake('kaiyi', 'كايي', 'Kaiyi'),
  CarMake('foton', 'فوتون', 'Foton'),
  CarMake('maxus', 'ماكسوس', 'Maxus'),
  CarMake('zeekr', 'زيكر', 'Zeekr'),
  CarMake('lynk_co', 'لينك آند كو', 'Lynk & Co'),
  CarMake('peugeot', 'بيجو', 'Peugeot'),
  CarMake('renault', 'رينو', 'Renault'),
  CarMake('citroen', 'ستروين', 'Citroën'),
  CarMake('subaru', 'سوبارو', 'Subaru'),
  CarMake('volvo', 'فولفو', 'Volvo'),
  CarMake('mini', 'ميني', 'MINI'),
  CarMake('acura', 'أكيورا', 'Acura'),
  CarMake('buick', 'بيويك', 'Buick'),
  CarMake('skoda', 'سكودا', 'Škoda'),
  CarMake('seat', 'سيات', 'SEAT'),
  CarMake('opel', 'أوبل', 'Opel'),
  CarMake('fiat', 'فيات', 'Fiat'),
  CarMake('alfa_romeo', 'ألفا روميو', 'Alfa Romeo'),
  CarMake('kgm', 'كي جي إم (سانغ يونغ)', 'KGM (SsangYong)'),
  CarMake('mahindra', 'ماهيندرا', 'Mahindra'),
  CarMake('tata', 'تاتا', 'Tata'),
  CarMake('proton', 'بروتون', 'Proton'),
  CarMake('polestar', 'بولستار', 'Polestar'),
  CarMake('maserati', 'مازيراتي', 'Maserati'),
  CarMake('bentley', 'بنتلي', 'Bentley'),
  CarMake('rolls_royce', 'رولز رويس', 'Rolls-Royce'),
  CarMake('ferrari', 'فيراري', 'Ferrari'),
  CarMake('lamborghini', 'لامبورغيني', 'Lamborghini'),
  CarMake('aston_martin', 'أستون مارتن', 'Aston Martin'),
  CarMake('mclaren', 'ماكلارين', 'McLaren'),
  CarMake('lotus', 'لوتس', 'Lotus'),
  CarMake('jaguar', 'جاكوار', 'Jaguar'),
  CarMake(kOtherMakeKey, 'أخرى', 'Other'),
];

CarMake? carMakeByKey(String? key) {
  for (final m in kCarMakes) {
    if (m.key == key) return m;
  }
  return null;
}

/// موديلات الماركات الأشهر في السعودية والحجم المقترح لكل موديل.
const Map<String, List<CarModel>> kCarModels = {
  'toyota': [
    CarModel('Camry', _d),
    CarModel('Corolla', _d),
    CarModel('Yaris', _d),
    CarModel('Yaris Hatchback', _s),
    CarModel('Avalon', _d),
    CarModel('Crown', _d),
    CarModel('Raize', _u),
    CarModel('Rush', _u),
    CarModel('Yaris Cross', _u),
    CarModel('Corolla Cross', _u),
    CarModel('RAV4', _u),
    CarModel('Fortuner', _u),
    CarModel('Highlander', _u),
    CarModel('Land Cruiser Prado', _u),
    CarModel('Land Cruiser', _u),
    CarModel('Land Cruiser 70', _u),
    CarModel('Sequoia', _u),
    CarModel('FJ Cruiser', _u),
    CarModel('Veloz', _u),
    CarModel('Innova', _u),
    CarModel('bZ4X', _u),
    CarModel('Supra', _d),
    CarModel('GR86', _d),
    CarModel('Hilux', _l),
    CarModel('Tundra', _l),
    CarModel('Hiace', _l),
    CarModel('Granvia', _l),
    CarModel('Coaster', _l),
  ],
  'hyundai': [
    CarModel('i10', _s),
    CarModel('Grand i10', _s),
    CarModel('Accent', _d),
    CarModel('Elantra', _d),
    CarModel('Sonata', _d),
    CarModel('Azera', _d),
    CarModel('Venue', _u),
    CarModel('Creta', _u),
    CarModel('Kona', _u),
    CarModel('Tucson', _u),
    CarModel('Santa Fe', _u),
    CarModel('Palisade', _u),
    CarModel('Ioniq 5', _u),
    CarModel('Staria', _l),
    CarModel('H-1', _l),
  ],
  'nissan': [
    CarModel('Sunny', _d),
    CarModel('Sentra', _d),
    CarModel('Altima', _d),
    CarModel('Maxima', _d),
    CarModel('Z', _d),
    CarModel('Magnite', _u),
    CarModel('Kicks', _u),
    CarModel('Juke', _u),
    CarModel('X-Trail', _u),
    CarModel('Pathfinder', _u),
    CarModel('Patrol', _u),
    CarModel('Navara', _l),
    CarModel('Urvan', _l),
  ],
  'kia': [
    CarModel('Picanto', _s),
    CarModel('Pegas', _d),
    CarModel('Rio', _d),
    CarModel('K4', _d),
    CarModel('Cerato', _d),
    CarModel('K5', _d),
    CarModel('K8', _d),
    CarModel('Sonet', _u),
    CarModel('Seltos', _u),
    CarModel('Sportage', _u),
    CarModel('Sorento', _u),
    CarModel('Telluride', _u),
    CarModel('EV6', _u),
    CarModel('EV9', _u),
    CarModel('Carnival', _l),
  ],
  'lexus': [
    CarModel('IS', _d),
    CarModel('ES', _d),
    CarModel('LS', _d),
    CarModel('UX', _u),
    CarModel('NX', _u),
    CarModel('RX', _u),
    CarModel('TX', _u),
    CarModel('GX', _u),
    CarModel('LX', _u),
    CarModel('LM', _l),
  ],
  'chevrolet': [
    CarModel('Spark', _s),
    CarModel('Aveo', _d),
    CarModel('Malibu', _d),
    CarModel('Camaro', _d),
    CarModel('Corvette', _d),
    CarModel('Groove', _u),
    CarModel('Trailblazer', _u),
    CarModel('Captiva', _u),
    CarModel('Equinox', _u),
    CarModel('Blazer', _u),
    CarModel('Traverse', _u),
    CarModel('Tahoe', _u),
    CarModel('Suburban', _u),
    CarModel('Silverado', _l),
  ],
  'gmc': [
    CarModel('Terrain', _u),
    CarModel('Acadia', _u),
    CarModel('Yukon', _u),
    CarModel('Yukon XL', _u),
    CarModel('Hummer EV', _u),
    CarModel('Canyon', _l),
    CarModel('Sierra', _l),
    CarModel('Savana', _l),
  ],
  'ford': [
    CarModel('Taurus', _d),
    CarModel('Mustang', _d),
    CarModel('Territory', _u),
    CarModel('Escape', _u),
    CarModel('Edge', _u),
    CarModel('Bronco', _u),
    CarModel('Everest', _u),
    CarModel('Explorer', _u),
    CarModel('Expedition', _u),
    CarModel('Ranger', _l),
    CarModel('F-150', _l),
    CarModel('Transit', _l),
  ],
  'honda': [
    CarModel('City', _d),
    CarModel('Civic', _d),
    CarModel('Accord', _d),
    CarModel('HR-V', _u),
    CarModel('ZR-V', _u),
    CarModel('CR-V', _u),
    CarModel('Pilot', _u),
    CarModel('Odyssey', _l),
  ],
  'mazda': [
    CarModel('Mazda2', _d),
    CarModel('Mazda3', _d),
    CarModel('Mazda6', _d),
    CarModel('MX-5', _d),
    CarModel('CX-3', _u),
    CarModel('CX-30', _u),
    CarModel('CX-5', _u),
    CarModel('CX-60', _u),
    CarModel('CX-9', _u),
    CarModel('CX-90', _u),
    CarModel('BT-50', _l),
  ],
  'mitsubishi': [
    CarModel('Mirage', _s),
    CarModel('Attrage', _d),
    CarModel('Lancer', _d),
    CarModel('ASX', _u),
    CarModel('Eclipse Cross', _u),
    CarModel('Xpander', _u),
    CarModel('Outlander', _u),
    CarModel('Montero Sport', _u),
    CarModel('Pajero', _u),
    CarModel('L200', _l),
  ],
  'isuzu': [CarModel('MU-X', _u), CarModel('D-Max', _l)],
  'changan': [
    CarModel('Alsvin', _d),
    CarModel('Eado', _d),
    CarModel('UNI-V', _d),
    CarModel('CS35 Plus', _u),
    CarModel('CS75 Plus', _u),
    CarModel('CS85', _u),
    CarModel('CS95', _u),
    CarModel('UNI-K', _u),
    CarModel('UNI-T', _u),
    CarModel('Hunter', _l),
  ],
  'geely': [
    CarModel('Emgrand', _d),
    CarModel('Preface', _d),
    CarModel('GX3 Pro', _u),
    CarModel('Coolray', _u),
    CarModel('Azkarra', _u),
    CarModel('Starray', _u),
    CarModel('Tugella', _u),
    CarModel('Okavango', _u),
    CarModel('Monjaro', _u),
  ],
  'mg': [
    CarModel('MG3', _s),
    CarModel('MG4', _s),
    CarModel('MG5', _d),
    CarModel('MG GT', _d),
    CarModel('MG6', _d),
    CarModel('MG7', _d),
    CarModel('ZS', _u),
    CarModel('HS', _u),
    CarModel('RX5', _u),
    CarModel('RX8', _u),
  ],
  'chery': [
    CarModel('Arrizo 5', _d),
    CarModel('Arrizo 6', _d),
    CarModel('Arrizo 8', _d),
    CarModel('Tiggo 2', _u),
    CarModel('Tiggo 4 Pro', _u),
    CarModel('Tiggo 7 Pro', _u),
    CarModel('Tiggo 8 Pro', _u),
    CarModel('Tiggo 9', _u),
  ],
  'haval': [
    CarModel('Jolion', _u),
    CarModel('H6', _u),
    CarModel('Dargo', _u),
    CarModel('H9', _u),
  ],
  'jetour': [
    CarModel('X50', _u),
    CarModel('Dashing', _u),
    CarModel('X70', _u),
    CarModel('T2', _u),
    CarModel('X90', _u),
  ],
  'byd': [
    CarModel('Seagull', _s),
    CarModel('Dolphin', _s),
    CarModel('Qin Plus', _d),
    CarModel('Seal', _d),
    CarModel('Han', _d),
    CarModel('Atto 3', _u),
    CarModel('Song Plus', _u),
    CarModel('Tang', _u),
    CarModel('Shark', _l),
  ],
  'mercedes': [
    CarModel('A-Class', _s),
    CarModel('CLA', _d),
    CarModel('C-Class', _d),
    CarModel('E-Class', _d),
    CarModel('S-Class', _d),
    CarModel('AMG GT', _d),
    CarModel('EQS', _d),
    CarModel('GLA', _u),
    CarModel('GLB', _u),
    CarModel('GLC', _u),
    CarModel('GLE', _u),
    CarModel('GLS', _u),
    CarModel('G-Class', _u),
    CarModel('V-Class', _l),
    CarModel('Sprinter', _l),
  ],
  'bmw': [
    CarModel('1 Series', _s),
    CarModel('2 Series', _d),
    CarModel('3 Series', _d),
    CarModel('4 Series', _d),
    CarModel('5 Series', _d),
    CarModel('7 Series', _d),
    CarModel('8 Series', _d),
    CarModel('i4', _d),
    CarModel('i7', _d),
    CarModel('Z4', _d),
    CarModel('X1', _u),
    CarModel('X2', _u),
    CarModel('X3', _u),
    CarModel('X4', _u),
    CarModel('X5', _u),
    CarModel('X6', _u),
    CarModel('X7', _u),
    CarModel('XM', _u),
    CarModel('iX', _u),
  ],
  'audi': [
    CarModel('A3', _d),
    CarModel('A4', _d),
    CarModel('A5', _d),
    CarModel('A6', _d),
    CarModel('A7', _d),
    CarModel('A8', _d),
    CarModel('e-tron GT', _d),
    CarModel('Q2', _u),
    CarModel('Q3', _u),
    CarModel('Q5', _u),
    CarModel('Q7', _u),
    CarModel('Q8', _u),
    CarModel('Q8 e-tron', _u),
  ],
  'volkswagen': [
    CarModel('Polo', _s),
    CarModel('Golf', _s),
    CarModel('Jetta', _d),
    CarModel('Passat', _d),
    CarModel('Arteon', _d),
    CarModel('T-Roc', _u),
    CarModel('Tiguan', _u),
    CarModel('Teramont', _u),
    CarModel('Touareg', _u),
    CarModel('ID.4', _u),
    CarModel('Amarok', _l),
    CarModel('Multivan', _l),
  ],
  'dodge': [
    CarModel('Charger', _d),
    CarModel('Challenger', _d),
    CarModel('Durango', _u),
  ],
  'jeep': [
    CarModel('Renegade', _u),
    CarModel('Compass', _u),
    CarModel('Cherokee', _u),
    CarModel('Wrangler', _u),
    CarModel('Grand Cherokee', _u),
    CarModel('Wagoneer', _u),
    CarModel('Grand Wagoneer', _u),
    CarModel('Gladiator', _l),
  ],
  'land_rover': [
    CarModel('Range Rover Evoque', _u),
    CarModel('Discovery Sport', _u),
    CarModel('Range Rover Velar', _u),
    CarModel('Defender', _u),
    CarModel('Discovery', _u),
    CarModel('Range Rover Sport', _u),
    CarModel('Range Rover', _u),
  ],
  'cadillac': [
    CarModel('CT4', _d),
    CarModel('CT5', _d),
    CarModel('XT4', _u),
    CarModel('XT5', _u),
    CarModel('XT6', _u),
    CarModel('Lyriq', _u),
    CarModel('Escalade', _u),
  ],
  'genesis': [
    CarModel('G70', _d),
    CarModel('G80', _d),
    CarModel('G90', _d),
    CarModel('GV60', _u),
    CarModel('GV70', _u),
    CarModel('GV80', _u),
  ],
  'infiniti': [
    CarModel('Q50', _d),
    CarModel('QX50', _u),
    CarModel('QX55', _u),
    CarModel('QX60', _u),
    CarModel('QX80', _u),
  ],
};

List<CarModel> modelsFor(String? makeKey) =>
    kCarModels[makeKey] ?? const <CarModel>[];

/// الحجم المقترح لموديل (null لو الموديل مكتوب يدوي أو مش معروف).
VehicleSize? suggestedSize(String? makeKey, String? model) {
  final name = (model ?? '').trim().toLowerCase();
  for (final m in modelsFor(makeKey)) {
    if (m.name.toLowerCase() == name) return m.size;
  }
  return null;
}

/// ألوان السيارة (المفتاح بيتحفظ، والاسم بيتترجم: `vehicles.color_KEY`).
class CarColor {
  const CarColor(this.key, this.color);
  final String key;
  final Color color;
}

const List<CarColor> kCarColors = [
  CarColor('white', Color(0xFFF5F5F5)),
  CarColor('black', Color(0xFF111111)),
  CarColor('silver', Color(0xFFC0C0C8)),
  CarColor('gray', Color(0xFF6E6E78)),
  CarColor('blue', Color(0xFF1E5BC6)),
  CarColor('red', Color(0xFFC62828)),
  CarColor('beige', Color(0xFFD9C6A5)),
  CarColor('brown', Color(0xFF6D4C41)),
  CarColor('green', Color(0xFF2E7D32)),
  CarColor('gold', Color(0xFFC9A227)),
  CarColor('orange', Color(0xFFEF6C00)),
  CarColor('yellow', Color(0xFFF9D71C)),
];

CarColor? carColorByKey(String? key) {
  for (final c in kCarColors) {
    if (c.key == key) return c;
  }
  return null;
}

/// سنين الصنع المتاحة (الأحدث الأول): السنة الجاية لحد 1980.
List<int> carYears([DateTime? now]) {
  final top = (now ?? DateTime.now()).year + 1;
  return [for (var y = top; y >= 1980; y--) y];
}
