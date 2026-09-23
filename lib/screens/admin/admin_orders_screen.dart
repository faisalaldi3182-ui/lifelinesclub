import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

/// القيم يجب أن تطابق حرفياً ما تستخدمه شاشات العميل (quotation_history_screen.dart)
/// حتى تبقى ترجمة الحالة سليمة عند كل الأطراف.
const List<String> kOrderStatuses = [
  'قيد المعالجة',
  'مكتمل',
  'تم التسليم',
  'ملغي',
];

class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  static const Color bgDark = Color(0xFF101015);
  static const Color cardDark = Color(0xFF1A1A24);
  static const Color neonYellow = Color(0xFFD8FA00);
  static const Color textDim = Color(0xFF8E8E93);

  final Stream<QuerySnapshot> _ordersStream = FirebaseFirestore.instance
      .collection('orders')
      .orderBy('created_at', descending: true)
      .snapshots();

  // يُبقي كل مستخدم يُجلب مرة واحدة فقط بدل إعادة الجلب في كل rebuild.
  final Map<String, Future<DocumentSnapshot>> _userCache = {};

  Future<DocumentSnapshot> _userFuture(String uid) {
    return _userCache.putIfAbsent(
      uid,
      () => FirebaseFirestore.instance.collection('users').doc(uid).get(),
    );
  }

  String _translateStatus(String status) {
    switch (status) {
      case 'قيد المعالجة':
        return 'adminOrders.statusProcessing'.tr();
      case 'مكتمل':
        return 'adminOrders.statusCompleted'.tr();
      case 'تم التسليم':
        return 'adminOrders.statusDelivered'.tr();
      case 'ملغي':
        return 'adminOrders.statusCancelled'.tr();
      default:
        return status;
    }
  }

  // بعض الطلبات القديمة خُزِّنت فيها الكمية كـ"15.0" بدل "15" (خطأ برمجي
  // تم إصلاحه من المصدر) — هذا يُطبّع أي قيمة قديمة أو جديدة لعرضها كعدد
  // صحيح دائماً دون التأثير على القيمة المخزَّنة فعلياً في Firestore.
  String _formatQuantity(String raw) {
    final num? parsed = num.tryParse(raw);
    return parsed == null ? raw : parsed.toInt().toString();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'مكتمل':
      case 'تم التسليم':
        return neonYellow;
      case 'ملغي':
        return Colors.redAccent;
      default:
        return Colors.orange;
    }
  }

  Future<void> _changeStatus(String orderId, String currentStatus) async {
    final String? newStatus = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'adminOrders.changeStatusTitle'.tr(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 16),
                ...kOrderStatuses.map((status) {
                  final bool selected = status == currentStatus;
                  return ListTile(
                    onTap: () => Navigator.pop(sheetContext, status),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    tileColor: selected
                        ? neonYellow.withValues(alpha: 0.1)
                        : Colors.transparent,
                    leading: Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: selected ? neonYellow : textDim,
                    ),
                    title: Text(
                      _translateStatus(status),
                      style: TextStyle(
                        color: selected ? neonYellow : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (newStatus == null || newStatus == currentStatus || !mounted) return;

    try {
      await FirebaseFirestore.instance.collection('orders').doc(orderId).update(
        {'status': newStatus},
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('adminOrders.updateError'.tr()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'adminOrders.title'.tr(),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            color: Colors.white,
          ),
        ),
        backgroundColor: bgDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _ordersStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: neonYellow));
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'adminOrders.loadError'.tr(),
                style: const TextStyle(color: Colors.redAccent),
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return Center(
              child: Text(
                'adminOrders.emptyState'.tr(),
                style: const TextStyle(color: textDim),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: docs.length,
            itemBuilder: (context, index) => _buildOrderCard(docs[index]),
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final String userId = data['user_id'] ?? '';
    final String itemsSummary = data['items_summary'] ?? '';
    final String totalAmount = _formatQuantity(
      data['total_amount']?.toString() ?? '0',
    );
    final String status = data['status'] ?? 'قيد المعالجة';
    final Timestamp? createdAt = data['created_at'] as Timestamp?;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: userId.isEmpty
                    ? Text(
                        'adminOrders.unknownCustomer'.tr(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      )
                    : FutureBuilder<DocumentSnapshot>(
                        future: _userFuture(userId),
                        builder: (context, userSnapshot) {
                          final userData =
                              userSnapshot.data?.data()
                                  as Map<String, dynamic>?;
                          final String name =
                              userData?['name'] ??
                              'adminOrders.unknownCustomer'.tr();
                          return Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                            ),
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _statusColor(status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _translateStatus(status),
                  style: TextStyle(
                    color: _statusColor(status),
                    fontWeight: FontWeight.bold,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          if (createdAt != null) ...[
            const SizedBox(height: 4),
            Text(
              DateFormat('yyyy/MM/dd – hh:mm a').format(createdAt.toDate()),
              style: const TextStyle(color: textDim, fontSize: 10.5),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(color: Color(0x1AFFFFFF), height: 1),
          ),
          if (itemsSummary.isNotEmpty)
            Text(
              itemsSummary,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'adminOrders.totalLabel'.tr(namedArgs: {'count': totalAmount}),
                style: const TextStyle(
                  color: neonYellow,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
              OutlinedButton(
                onPressed: () => _changeStatus(doc.id, status),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'adminOrders.changeStatusButton'.tr(),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
