import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/guest_session.dart';
import '../core/home_layout.dart';
import '../models/offer_rule_model.dart';
import '../models/product_model.dart';
import '../widgets/dynamic_banner_slider.dart';
import '../widgets/guest_gate.dart';
import '../widgets/load_error_view.dart';
import '../core/contact_info.dart';

class ProductsScreen extends StatefulWidget {
  final String userName;
  final String userPhone;
  final String userRole;
  final String? initialProductId;

  /// `true` عند عرضها كتبويب داخل الشاشة الرئيسية: بدون AppBar خاص (الهيدر
  /// الرئيسي يغطي مكانه) وزر السلة ينتقل لصف البحث. `false` كصفحة مستقلة.
  final bool isHomeTab;

  const ProductsScreen({
    super.key,
    this.userName = 'عميل لايف لاينز',
    this.userPhone = 'رقم غير مسجل',
    this.userRole = 'customer',
    this.initialProductId,
    this.isHomeTab = false,
  });

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  static const String _kAllCategory = 'all';

  String _searchQuery = '';
  String _selectedCategory = _kAllCategory;
  final Map<String, int> _cart = {};

  late Stream<QuerySnapshot> _productsStream;
  late Stream<QuerySnapshot> _offerRulesStream;
  late bool _initialProductHandled = widget.initialProductId == null;

  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _productsStream = FirebaseFirestore.instance
        .collection('products')
        .snapshots();
    _offerRulesStream = FirebaseFirestore.instance
        .collection('offer_rules')
        .where('is_active', isEqualTo: true)
        .snapshots();
  }

  void _updateCart(String productId, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _cart.remove(productId);
      } else {
        _cart[productId] = quantity;
      }
    });
  }

  /// إشعار "أُضيف للسلة" — يمسح أي إشعار سابق معلّق فوراً قبل عرض
  /// الجديد، حتى لا تتراكم الإشعارات عند الضغط المتكرر السريع على زر
  /// الإضافة (كل ضغطة تستبدل السابقة بدل الانتظار في طابور).
  void _showAddedToCartSnackBar(String name) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'products.addedToCart'.tr(namedArgs: {'name': name}),
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          backgroundColor: neonYellow,
          duration: const Duration(milliseconds: 800),
        ),
      );
  }

  /// للزائر بدل عرض الجملة (اشترِ X واحصل على Y): شارة مقفلة تطلب الدخول.
  Widget _buildLockedWholesaleBadge() {
    return GestureDetector(
      onTap: () =>
          ensureSignedIn(context, messageKey: 'guest.wholesaleLockedMessage'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: neonYellow.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: neonYellow.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded, size: 13, color: neonYellow),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                'guest.wholesaleLockedBadge'.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: neonYellow,
                  fontWeight: FontWeight.bold,
                  fontSize: 10.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openCartScreen(
    List<ProductModel> allProducts,
    List<OfferRuleModel> offerRules,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CartScreen(
          cart: _cart,
          products: allProducts,
          offerRules: offerRules,
          userName: widget.userName,
          userPhone: widget.userPhone,
          onCartUpdated: (updatedCart) {
            setState(() {
              _cart.clear();
              _cart.addAll(updatedCart);
            });
          },
          onOrderCompleted: () {
            setState(() {
              _cart.clear();
            });
          },
        ),
      ),
    );
  }

  void _showProductDetails(BuildContext context, ProductModel product) {
    final String languageCode = context.locale.languageCode;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final int currentQty = _cart[product.id] ?? 0;
            final String name = product.name(languageCode);
            final String category = product.category(languageCode);
            final String description = product.description(languageCode);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.85,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      color: Colors.white.withValues(alpha: 0.02),
                      child: Image.network(
                        product.imageUrl,
                        width: double.infinity,
                        height: 250,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => Container(
                          height: 250,
                          color: bgDark,
                          child: Icon(
                            Icons.image_not_supported,
                            size: 50,
                            color: textDim,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: neonYellow.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  category.isEmpty
                                      ? 'products.categoryGeneral'.tr()
                                      : category,
                                  style: TextStyle(
                                    color: neonYellow,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                name.isEmpty
                                    ? 'products.productNameFallback'.tr()
                                    : name,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                'products.descriptionLabel'.tr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                description.isEmpty
                                    ? 'products.noDescriptionAvailable'.tr()
                                    : description,
                                style: TextStyle(
                                  color: textDim,
                                  fontSize: 14,
                                  height: 1.8,
                                ),
                              ),
                              const SizedBox(height: 40),

                              currentQty == 0
                                  ? SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: () {
                                          if (!ensureSignedIn(
                                            context,
                                            messageKey:
                                                'guest.cartLockedMessage',
                                          )) {
                                            return;
                                          }
                                          _updateCart(product.id, 1);
                                          setModalState(() {});
                                          _showAddedToCartSnackBar(name);
                                        },
                                        icon: const Icon(
                                          Icons.add_shopping_cart_rounded,
                                          color: Colors.black,
                                        ),
                                        label: Text(
                                          'products.addToCart'.tr(),
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: neonYellow,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 16,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                        ),
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            _updateCart(
                                              product.id,
                                              currentQty - 1,
                                            );
                                            setModalState(() {});
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: bgDark,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                              Icons.remove,
                                              size: 24,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          'products.itemsInCart'.tr(
                                            namedArgs: {'count': '$currentQty'},
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                            color: Colors.white,
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () {
                                            _updateCart(
                                              product.id,
                                              currentQty + 1,
                                            );
                                            setModalState(() {});
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: neonYellow,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                              Icons.add,
                                              color: Colors.black,
                                              size: 24,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// زر السلة مع عدّاد المنتجات — يُعرض في الـ AppBar (صفحة مستقلة) أو في
  /// صف البحث (تبويب في الرئيسية).
  Widget _buildCartButton(int totalItems) {
    return StreamBuilder<QuerySnapshot>(
      stream: _productsStream,
      builder: (context, snapshot) {
        // فشل التحميل: الأيقونة تبقى لكن السلة معطّلة — فتحها بلا بيانات
        // المنتجات يعرض أسعاراً خاطئة.
        final bool productsFailed = snapshot.hasError;
        final docs = snapshot.data?.docs ?? [];
        final List<ProductModel> allProducts = docs.map((doc) {
          return ProductModel.fromFirestore(
            doc.id,
            doc.data() as Map<String, dynamic>,
          );
        }).toList();

        return StreamBuilder<QuerySnapshot>(
          stream: _offerRulesStream,
          builder: (context, offerRulesSnapshot) {
            final bool loadFailed =
                productsFailed || offerRulesSnapshot.hasError;
            final List<OfferRuleModel> offerRules =
                (offerRulesSnapshot.data?.docs ?? [])
                    .map(OfferRuleModel.fromFirestore)
                    .toList();

            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.shopping_cart_outlined,
                    color: neonYellow,
                    size: 26,
                  ),
                  onPressed: loadFailed
                      ? null
                      : () {
                          if (!ensureSignedIn(
                            context,
                            messageKey: 'guest.cartLockedMessage',
                          )) {
                            return;
                          }
                          _openCartScreen(allProducts, offerRules);
                        },
                ),
                if (totalItems > 0)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: const BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$totalItems',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    int totalItems = _cart.values.fold(0, (sum, item) => sum + item);
    final String languageCode = context.locale.languageCode;

    return Scaffold(
      backgroundColor: bgDark,
      // كتبويب في الرئيسية: الهيدر الرئيسي يحل محل الـ AppBar
      appBar: widget.isHomeTab
          ? null
          : AppBar(
              title: Text(
                'products.title'.tr(),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                  color: Colors.white,
                ),
              ),
              backgroundColor: bgDark,
              elevation: 0,
              centerTitle: false,
              automaticallyImplyLeading: false,
              actions: [_buildCartButton(totalItems), const SizedBox(width: 8)],
            ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ==========================================
          // Search Bar & Filter (بقت في أعلى الشاشة)
          // ==========================================
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              widget.isHomeTab ? homeTabContentTop(context) : 10,
              20,
              16,
            ),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: TextField(
                      style: const TextStyle(color: Colors.white),
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      decoration: InputDecoration(
                        hintText: 'products.searchHint'.tr(),
                        hintStyle: TextStyle(color: textDim, fontSize: 14),
                        prefixIcon: Icon(Icons.search, color: textDim),
                        filled: true,
                        fillColor: cardDark,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: cardDark,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.tune_rounded, color: Colors.white),
                ),
                // بدون AppBar، زر السلة يظهر هنا بجانب الفلتر وبنفس شكله
                if (widget.isHomeTab) ...[
                  const SizedBox(width: 12),
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: cardDark,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: _buildCartButton(totalItems),
                  ),
                ],
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _productsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return LoadErrorView(error: snapshot.error);
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(color: neonYellow),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                final List<ProductModel> allProducts = docs.map((doc) {
                  return ProductModel.fromFirestore(
                    doc.id,
                    doc.data() as Map<String, dynamic>,
                  );
                }).toList();

                final Set<String> categoriesSet = {_kAllCategory};
                for (final product in allProducts) {
                  final String category = product.category(languageCode);
                  if (category.isNotEmpty) categoriesSet.add(category);
                }

                if (!_initialProductHandled) {
                  _initialProductHandled = true;
                  ProductModel? targetProduct;
                  for (final product in allProducts) {
                    if (product.id == widget.initialProductId) {
                      targetProduct = product;
                      break;
                    }
                  }
                  if (targetProduct != null) {
                    final ProductModel productToOpen = targetProduct;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _showProductDetails(context, productToOpen);
                    });
                  }
                }

                final categories = categoriesSet.toList();
                final effectiveCategory = categories.contains(_selectedCategory)
                    ? _selectedCategory
                    : _kAllCategory;

                final filteredProducts = allProducts.where((product) {
                  final String category = product.category(languageCode);
                  final String name = product.name(languageCode);
                  final String description = product.description(languageCode);
                  final matchesCategory =
                      effectiveCategory == _kAllCategory ||
                      category == effectiveCategory;
                  final matchesSearch =
                      name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                      description.toLowerCase().contains(
                        _searchQuery.toLowerCase(),
                      );
                  return matchesCategory && matchesSearch;
                }).toList();

                return StreamBuilder<QuerySnapshot>(
                  stream: _offerRulesStream,
                  builder: (context, offerRulesSnapshot) {
                    // بدون قواعد العروض تظهر أسعار بلا خصومها — خطأ لا نخفيه.
                    if (offerRulesSnapshot.hasError) {
                      return LoadErrorView(error: offerRulesSnapshot.error);
                    }
                    final Map<String, OfferRuleModel> offerRulesByTarget = {
                      for (final rule
                          in (offerRulesSnapshot.data?.docs ?? []).map(
                            OfferRuleModel.fromFirestore,
                          ))
                        rule.targetProductId: rule,
                    };

                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        // ==========================================
                        // Categories (Chips)
                        // ==========================================
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 40,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              itemCount: categories.length,
                              itemBuilder: (context, index) {
                                final category = categories[index];
                                final isSelected =
                                    category == effectiveCategory;
                                return Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _selectedCategory = category,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? neonYellow
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Center(
                                        child: Text(
                                          category == _kAllCategory
                                              ? 'products.categoryAll'.tr()
                                              : category,
                                          style: TextStyle(
                                            color: isSelected
                                                ? Colors.black
                                                : textDim,
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),

                        // ==========================================
                        // البانر العلوي الديناميكي (بديل للكاروسيل الثابت)
                        // ==========================================
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                            child: DynamicBannerSlider(
                              userRole: widget.userRole,
                              placement:
                                  'products_top', // هيقرا البانرات اللي واخدة التاج ده
                            ),
                          ),
                        ),

                        // ==========================================
                        // Best Sellers Header
                        // ==========================================
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'products.bestSellers'.tr(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // ==========================================
                        // Products List
                        // ==========================================
                        filteredProducts.isEmpty
                            ? SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 40),
                                  child: Center(
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.inventory_2_outlined,
                                          size: 60,
                                          color: textDim,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'products.noProductsFound'.tr(),
                                          style: TextStyle(
                                            color: textDim,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : SliverList(
                                delegate: SliverChildBuilderDelegate((
                                  context,
                                  index,
                                ) {
                                  final product = filteredProducts[index];
                                  final currentQty = _cart[product.id] ?? 0;
                                  final String name = product.name(
                                    languageCode,
                                  );
                                  final String description = product
                                      .description(languageCode);
                                  final OfferRuleModel? offerRule =
                                      offerRulesByTarget[product.id];

                                  return GestureDetector(
                                    onTap: () =>
                                        _showProductDetails(context, product),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 8,
                                      ),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: cardDark,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: offerRule != null
                                              ? neonYellow.withValues(
                                                  alpha: 0.4,
                                                )
                                              : Colors.white.withValues(
                                                  alpha: 0.03,
                                                ),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (offerRule != null) ...[
                                            if (GuestSession.isGuest)
                                              _buildLockedWholesaleBadge()
                                            else
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: neonYellow,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    const Icon(
                                                      Icons
                                                          .card_giftcard_rounded,
                                                      size: 13,
                                                      color: Colors.black,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Flexible(
                                                      child: Text(
                                                        offerRule.title(
                                                          languageCode,
                                                        ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          color: Colors.black,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 10.5,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            const SizedBox(height: 10),
                                          ],
                                          Row(
                                            children: [
                                              Container(
                                                width: 70,
                                                height: 70,
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.05),
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  child: Image.network(
                                                    product.imageUrl,
                                                    fit: BoxFit.contain,
                                                    errorBuilder:
                                                        (
                                                          context,
                                                          error,
                                                          stackTrace,
                                                        ) => Icon(
                                                          Icons.image,
                                                          color: textDim,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 16),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      name,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 13,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 4),
                                                    Text(
                                                      description,
                                                      style: TextStyle(
                                                        color: textDim,
                                                        fontSize: 10,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () {
                                                  if (!ensureSignedIn(
                                                    context,
                                                    messageKey:
                                                        'guest.cartLockedMessage',
                                                  )) {
                                                    return;
                                                  }
                                                  _updateCart(
                                                    product.id,
                                                    currentQty + 1,
                                                  );
                                                  _showAddedToCartSnackBar(
                                                    name,
                                                  );
                                                },
                                                child: Container(
                                                  padding: const EdgeInsets.all(
                                                    8,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: neonYellow,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                  child: const Icon(
                                                    Icons.add,
                                                    color: Colors.black,
                                                    size: 18,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }, childCount: filteredProducts.length),
                              ),

                        // ==========================================
                        // البانر السفلي (الإعلان المربع) في آخر الصفحة
                        // ==========================================
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 16,
                            ),
                            child: DynamicBannerSlider(
                              userRole: widget.userRole,
                              placement:
                                  'products_bottom', // هيقرا البانرات اللي واخدة التاج ده
                            ),
                          ),
                        ),
                        const SliverToBoxAdapter(
                          child: SizedBox(height: 100),
                        ), // مسافة عشان المنيو العائم
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class CartScreen extends StatefulWidget {
  final Map<String, int> cart;
  final List<ProductModel> products;
  final List<OfferRuleModel> offerRules;
  final String userName;
  final String userPhone;
  final Function(Map<String, int>) onCartUpdated;
  final VoidCallback onOrderCompleted;

  const CartScreen({
    super.key,
    required this.cart,
    required this.products,
    required this.offerRules,
    required this.userName,
    required this.userPhone,
    required this.onCartUpdated,
    required this.onOrderCompleted,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late Map<String, int> _localCart;
  bool _isLoading = false;
  final TextEditingController _promoController = TextEditingController();
  bool _promoApplied = false;

  final Color bgDark = const Color(0xFF101015);
  final Color cardDark = const Color(0xFF1A1A24);
  final Color neonYellow = const Color(0xFFD8FA00);
  final Color textDim = const Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _localCart = Map.from(widget.cart);
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _applyPromoCode() {
    final String code = _promoController.text.trim();
    if (code.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() => _promoApplied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'products.promoCodeApplied'.tr(
            namedArgs: {'code': code.toUpperCase()},
          ),
        ),
        backgroundColor: neonYellow,
      ),
    );
  }

  ProductModel? _findProduct(String productId) {
    for (final product in widget.products) {
      if (product.id == productId) return product;
    }
    return null;
  }

  // ==========================================
  // محرك العروض الذكية (Smart Offers Engine)
  // ==========================================

  /// القاعدة النشطة التي تستهدف منتجاً معيناً، إن وُجدت — نفترض قاعدة
  /// واحدة نشطة على الأكثر لكل منتج مستهدف (الحالة الشائعة لهذه الميزة).
  OfferRuleModel? _ruleForTarget(String productId) {
    for (final rule in widget.offerRules) {
      if (rule.targetProductId == productId) return rule;
    }
    return null;
  }

  /// مُعرّف منتج الهدية → إجمالي الكمية المجانية المستحقة منه، مجمّعة
  /// عبر كل القواعد التي تحقق شرطها حالياً في السلة.
  Map<String, int> _computeEarnedGifts() {
    final Map<String, int> gifts = {};
    for (final rule in widget.offerRules) {
      final int cartQty = _localCart[rule.targetProductId] ?? 0;
      if (cartQty <= 0) continue;

      final int earned = rule.rewardEarnedFor(cartQty);
      if (earned <= 0) continue;

      gifts[rule.rewardProductId] = (gifts[rule.rewardProductId] ?? 0) + earned;
    }
    return gifts;
  }

  void _updateLocalCart(String productId, int qty) {
    setState(() {
      if (qty <= 0) {
        _localCart.remove(productId);
      } else {
        _localCart[productId] = qty;
      }
    });
    widget.onCartUpdated(_localCart);
  }

  Future<void> _requestQuotation() async {
    if (_localCart.isEmpty) return;
    setState(() => _isLoading = true);
    final user = FirebaseAuth.instance.currentUser;
    final String languageCode = context.locale.languageCode;

    try {
      String itemsSummary = "";
      int totalItemsCount = 0;

      _localCart.forEach((productId, qty) {
        final product = _findProduct(productId);
        final String name =
            product?.name(languageCode) ?? 'products.unknownProduct'.tr();
        itemsSummary += "$qty × $name\n";
        totalItemsCount += qty;
      });

      final Map<String, int> earnedGifts = _computeEarnedGifts();
      String giftsSummary = "";
      earnedGifts.forEach((productId, qty) {
        final product = _findProduct(productId);
        final String name =
            product?.name(languageCode) ?? 'products.unknownProduct'.tr();
        giftsSummary +=
            "${'products.whatsappGiftLine'.tr(namedArgs: {'qty': '$qty', 'name': name})}\n";
      });

      final String promoCode = _promoController.text.trim();

      if (user != null) {
        await FirebaseFirestore.instance.collection('orders').add({
          'user_id': user.uid,
          'items_summary': itemsSummary.trim(),
          'gifts_summary': giftsSummary.trim(),
          'total_amount': totalItemsCount.toString(),
          'status': 'قيد المعالجة',
          'promo_code': promoCode,
          'created_at': FieldValue.serverTimestamp(),
        });
      }

      String message = "${'products.whatsappRfqIntro'.tr()}\n\n";
      message +=
          "${'products.whatsappNameLabel'.tr(namedArgs: {'name': widget.userName})}\n";
      message +=
          "${'products.whatsappPhoneLabel'.tr(namedArgs: {'phone': widget.userPhone})}\n";
      message += "ـــــــــــــــــــــــــــــــــــــــــــــــــ\n\n";
      message += "${'products.whatsappOrderDetailsLabel'.tr()}\n$itemsSummary";

      if (giftsSummary.isNotEmpty) {
        message += "ـــــــــــــــــــــــــــــــــــــــــــــــــ\n";
        message +=
            "${'products.whatsappGiftsSectionTitle'.tr()}\n$giftsSummary";
      }

      message += "ـــــــــــــــــــــــــــــــــــــــــــــــــ\n";

      if (promoCode.isNotEmpty) {
        message +=
            "${'products.whatsappPromoCodeLine'.tr(namedArgs: {'code': promoCode.toUpperCase()})}\n";
      }

      message += 'products.whatsappClosing'.tr();

      final Uri whatsappUri = LifelinesWhatsapp.sales.uri(message: message);

      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      }

      widget.onOrderCompleted();

      if (mounted) {
        setState(() {
          _localCart.clear();
          _promoController.clear();
          _promoApplied = false;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'products.orderSentSuccess'.tr(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('products.orderSendError'.tr()),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final String languageCode = context.locale.languageCode;
    final cartItems = _localCart.entries.toList();
    final totalProducts = cartItems.length;
    final totalItemsCount = _localCart.values.fold(
      0,
      (sum, item) => sum + item,
    );

    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'products.cartTitle'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: Colors.white,
          ),
        ),
        backgroundColor: bgDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: _localCart.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.remove_shopping_cart_outlined,
                    size: 80,
                    color: textDim,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'products.cartEmptyTitle'.tr(),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'products.cartEmptySubtitle'.tr(),
                    style: TextStyle(color: textDim, fontSize: 14),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'products.orderSummary'.tr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'products.differentProductsCount'.tr(
                                  namedArgs: {'count': '$totalProducts'},
                                ),
                                style: TextStyle(color: textDim, fontSize: 12),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: neonYellow.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'products.totalPackages'.tr(
                                namedArgs: {'count': '$totalItemsCount'},
                              ),
                              style: TextStyle(
                                color: neonYellow,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      ...cartItems.map((entry) {
                        final productId = entry.key;
                        final qty = entry.value;
                        final product = _findProduct(productId);
                        final String name =
                            product?.name(languageCode) ??
                            'products.deletedProduct'.tr();
                        final String imageUrl = product?.imageUrl ?? '';

                        final OfferRuleModel? offerRule = _ruleForTarget(
                          productId,
                        );
                        String? incentiveText;
                        if (offerRule != null &&
                            qty > 0 &&
                            qty < offerRule.requiredQuantity) {
                          final String rewardName =
                              _findProduct(
                                offerRule.rewardProductId,
                              )?.name(languageCode) ??
                              'products.unknownProduct'.tr();
                          incentiveText = 'products.giftIncentiveMessage'.tr(
                            namedArgs: {
                              'remaining':
                                  '${offerRule.requiredQuantity - qty}',
                              'rewardName': rewardName,
                            },
                          );
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardDark,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.05),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 70,
                                    height: 70,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.05,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(
                                        imageUrl,
                                        fit: BoxFit.contain,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Icon(
                                                  Icons.image,
                                                  color: textDim,
                                                ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: Colors.white,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 12),
                                        Row(
                                          children: [
                                            Container(
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: Colors.white24,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Row(
                                                children: [
                                                  InkWell(
                                                    onTap: () =>
                                                        _updateLocalCart(
                                                          productId,
                                                          qty - 1,
                                                        ),
                                                    child: const Padding(
                                                      padding: EdgeInsets.all(
                                                        8.0,
                                                      ),
                                                      child: Icon(
                                                        Icons.remove,
                                                        size: 16,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                        ),
                                                    child: Text(
                                                      '$qty',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                  InkWell(
                                                    onTap: () =>
                                                        _updateLocalCart(
                                                          productId,
                                                          qty + 1,
                                                        ),
                                                    child: const Padding(
                                                      padding: EdgeInsets.all(
                                                        8.0,
                                                      ),
                                                      child: Icon(
                                                        Icons.add,
                                                        size: 16,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Spacer(),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                color: Colors.redAccent,
                                                size: 24,
                                              ),
                                              onPressed: () => _updateLocalCart(
                                                productId,
                                                0,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (incentiveText != null) ...[
                                const SizedBox(height: 10),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: neonYellow.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: neonYellow.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.card_giftcard_rounded,
                                        size: 14,
                                        color: neonYellow,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          incentiveText,
                                          style: TextStyle(
                                            color: neonYellow,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                      if (_computeEarnedGifts().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: neonYellow.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: neonYellow.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'products.earnedGiftsTitle'.tr(),
                                style: TextStyle(
                                  color: neonYellow,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 10),
                              ..._computeEarnedGifts().entries.map((entry) {
                                final String rewardName =
                                    _findProduct(
                                      entry.key,
                                    )?.name(languageCode) ??
                                    'products.unknownProduct'.tr();
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        size: 16,
                                        color: neonYellow,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'products.giftLineLabel'.tr(
                                            namedArgs: {
                                              'qty': '${entry.value}',
                                              'name': rewardName,
                                            },
                                          ),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      const Divider(color: Colors.white12),
                      const SizedBox(height: 16),
                      Text(
                        'products.promoCodeLabel'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _promoController,
                              textCapitalization: TextCapitalization.characters,
                              style: const TextStyle(color: Colors.white),
                              onChanged: (_) {
                                if (_promoApplied)
                                  setState(() => _promoApplied = false);
                              },
                              decoration: InputDecoration(
                                hintText: 'products.promoCodeHint'.tr(),
                                hintStyle: TextStyle(
                                  color: textDim,
                                  fontSize: 12,
                                ),
                                filled: true,
                                fillColor: cardDark,
                                prefixIcon: Icon(
                                  Icons.local_activity_outlined,
                                  color: textDim,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              onPressed: _applyPromoCode,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _promoApplied
                                    ? Colors.green
                                    : neonYellow,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                              ),
                              child: _promoApplied
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.black,
                                    )
                                  : Text(
                                      'products.applyButton'.tr(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: cardDark,
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _requestQuotation,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.black,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.support_agent_rounded,
                              color: Colors.black,
                              size: 24,
                            ),
                      label: Text(
                        _isLoading
                            ? 'products.sending'.tr()
                            : 'products.requestQuoteButton'.tr(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: neonYellow,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
