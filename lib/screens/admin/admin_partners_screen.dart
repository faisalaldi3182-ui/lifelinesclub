import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';

import '../../widgets/document_viewer_screen.dart';

enum _PartnerFilter { all, pending, verified }

class AdminPartnersScreen extends StatefulWidget {
  const AdminPartnersScreen({super.key});

  @override
  State<AdminPartnersScreen> createState() => _AdminPartnersScreenState();
}

class _AdminPartnersScreenState extends State<AdminPartnersScreen> {
  static const Color bgDark = Color(0xFF101015);
  static const Color cardDark = Color(0xFF1A1A24);
  static const Color neonYellow = Color(0xFFD8FA00);
  static const Color textDim = Color(0xFF8E8E93);

  _PartnerFilter _filter = _PartnerFilter.all;
  final Set<String> _updatingIds = {};

  final Stream<QuerySnapshot> _partnersStream = FirebaseFirestore.instance
      .collection('users')
      .where('role', isEqualTo: 'car_wash')
      .snapshots();

  Future<void> _toggleVerified(String uid, bool currentlyVerified) async {
    setState(() => _updatingIds.add(uid));
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'business_details.is_verified': !currentlyVerified,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('adminPartners.updateError'.tr()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingIds.remove(uid));
    }
  }

  List<QueryDocumentSnapshot> _filterAndSort(List<QueryDocumentSnapshot> docs) {
    bool isVerified(QueryDocumentSnapshot doc) {
      final data = doc.data() as Map<String, dynamic>;
      final business = data['business_details'] as Map<String, dynamic>?;
      return business?['is_verified'] == true;
    }

    final filtered = docs.where((doc) {
      switch (_filter) {
        case _PartnerFilter.pending:
          return !isVerified(doc);
        case _PartnerFilter.verified:
          return isVerified(doc);
        case _PartnerFilter.all:
          return true;
      }
    }).toList();

    // غير المعتمدين أولاً حتى تظهر الطلبات المعلقة في الأعلى دائماً.
    filtered.sort((a, b) {
      final aVerified = isVerified(a);
      final bVerified = isVerified(b);
      if (aVerified == bVerified) return 0;
      return aVerified ? 1 : -1;
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgDark,
      appBar: AppBar(
        title: Text(
          'adminPartners.title'.tr(),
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Row(
              children: [
                _buildFilterChip(
                  _PartnerFilter.all,
                  'adminPartners.filterAll'.tr(),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  _PartnerFilter.pending,
                  'adminPartners.filterPending'.tr(),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  _PartnerFilter.verified,
                  'adminPartners.filterVerified'.tr(),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _partnersStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator(color: neonYellow),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'adminPartners.loadError'.tr(),
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  );
                }

                final docs = _filterAndSort(snapshot.data?.docs ?? []);

                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'adminPartners.emptyState'.tr(),
                      style: const TextStyle(color: textDim),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  itemCount: docs.length,
                  itemBuilder: (context, index) =>
                      _buildPartnerCard(docs[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(_PartnerFilter value, String label) {
    final bool selected = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? neonYellow : cardDark,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? neonYellow : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildPartnerCard(QueryDocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final business = data['business_details'] as Map<String, dynamic>?;
    final String name = data['name'] ?? 'adminPartners.unnamedPartner'.tr();
    final String phone = data['phone'] ?? '';
    final bool isVerified = business?['is_verified'] == true;
    final bool isUpdating = _updatingIds.contains(doc.id);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardDark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isVerified
              ? neonYellow.withValues(alpha: 0.3)
              : Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: bgDark,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: neonYellow,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.5,
                      ),
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        phone,
                        style: const TextStyle(color: textDim, fontSize: 12),
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ],
                ),
              ),
              _buildStatusBadge(isVerified),
            ],
          ),
          if (business == null) ...[
            const SizedBox(height: 16),
            Text(
              'adminPartners.profileIncomplete'.tr(),
              style: const TextStyle(color: textDim, fontSize: 12.5),
            ),
          ] else ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatChip(
                    Icons.people_alt_rounded,
                    'adminPartners.workersLabel'.tr(
                      namedArgs: {
                        'count': business['workers_count']?.toString() ?? '-',
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildStatChip(
                    Icons.speed_rounded,
                    'adminPartners.capacityLabel'.tr(
                      namedArgs: {
                        'count': business['capacity']?.toString() ?? '-',
                      },
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildDocumentRow(
              'adminPartners.crDocument'.tr(),
              business['cr_file_url'],
            ),
            const SizedBox(height: 8),
            _buildDocumentRow(
              'adminPartners.taxDocument'.tr(),
              business['tax_file_url'],
            ),
            const SizedBox(height: 8),
            _buildDocumentRow(
              'adminPartners.addressDocument'.tr(),
              business['address_file_url'],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isUpdating
                    ? null
                    : () => _toggleVerified(doc.id, isVerified),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isVerified
                      ? Colors.redAccent.withValues(alpha: 0.15)
                      : neonYellow,
                  foregroundColor: isVerified ? Colors.redAccent : Colors.black,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isUpdating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.black,
                        ),
                      )
                    : Text(
                        isVerified
                            ? 'adminPartners.revokeButton'.tr()
                            : 'adminPartners.verifyButton'.tr(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(bool isVerified) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isVerified
            ? neonYellow.withValues(alpha: 0.12)
            : Colors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        isVerified
            ? 'adminPartners.verified'.tr()
            : 'adminPartners.pending'.tr(),
        style: TextStyle(
          color: isVerified ? neonYellow : Colors.orange,
          fontWeight: FontWeight.bold,
          fontSize: 10.5,
        ),
      ),
    );
  }

  Widget _buildStatChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgDark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: textDim),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentRow(String label, String? url) {
    final bool hasFile = url != null && url.isNotEmpty;
    return Row(
      children: [
        Icon(
          hasFile ? Icons.description_rounded : Icons.description_outlined,
          size: 16,
          color: hasFile ? neonYellow : textDim,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: hasFile ? Colors.white : textDim,
              fontSize: 12.5,
            ),
          ),
        ),
        if (hasFile)
          GestureDetector(
            onTap: () => DocumentViewerScreen.open(
              context,
              title: label,
              remoteUrl: url,
            ),
            child: Text(
              'adminPartners.view'.tr(),
              style: const TextStyle(
                color: neonYellow,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          )
        else
          Text(
            'adminPartners.notUploaded'.tr(),
            style: const TextStyle(color: textDim, fontSize: 11),
          ),
      ],
    );
  }
}
