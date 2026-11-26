import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/vehicle.dart';
import '../../models/wash_card.dart';
import '../../services/customer_profile_service.dart';
import '../../services/vehicle_service.dart';
import '../../services/wash_card_service.dart';
import '../../widgets/loyalty_title_badge.dart';
import '../my_wash/wash_ui.dart';
import 'customer_ui.dart';
import 'my_details_screen.dart';
import 'profile_avatar.dart';
import 'vehicles.dart';

/// هيدر بروفايل العميل: الصورة والاسم والجوال الموثّق و"عضو منذ" واللقب،
/// وأرقام باقاته، وبعدها كارت "اكمل ملفك" لحد ما الملف يكمل.
class CustomerProfileHeader extends StatefulWidget {
  const CustomerProfileHeader({
    super.key,
    required this.uid,
    required this.fallbackName,
    required this.completedOrders,
  });

  final String uid;

  /// الاسم اللي جاي من الشاشة الرئيسية (لحد ما مستند العميل يوصل).
  final String fallbackName;
  final int completedOrders;

  @override
  State<CustomerProfileHeader> createState() => _CustomerProfileHeaderState();
}

class _CustomerProfileHeaderState extends State<CustomerProfileHeader> {
  late final _profile = CustomerProfileService().watch(widget.uid);
  late final _cards = WashCardService().watchMyCards(widget.uid);
  late final _vehicles = VehicleService().watch(widget.uid);

  void _openDetails() => Navigator.of(context).push(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/my_details'),
      builder: (_) => const MyDetailsScreen(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<CustomerProfile>(
      stream: _profile,
      builder: (context, profileSnap) {
        final p = profileSnap.data;
        final name = (p?.name.isNotEmpty ?? false)
            ? p!.name
            : widget.fallbackName;
        return StreamBuilder<List<Vehicle>>(
          stream: _vehicles,
          builder: (context, vehiclesSnap) {
            final completion = ProfileCompletion(
              hasName: name.trim().isNotEmpty,
              hasEmail: p?.email.isNotEmpty ?? false,
              hasPhoto: p?.photoUrl.isNotEmpty ?? false,
              hasVehicle: (vehiclesSnap.data ?? const []).isNotEmpty,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCard(name, p),
                // بيظهر بعد ما البيانات توصل، ولحد ما الملف يكمل
                if (p != null &&
                    vehiclesSnap.hasData &&
                    !completion.isComplete) ...[
                  const SizedBox(height: 12),
                  _CompletionCard(
                    completion: completion,
                    onDetails: _openDetails,
                    onAddVehicle: () => showVehicleSheet(context),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCard(String name, CustomerProfile? p) {
    final joined = FirebaseAuth.instance.currentUser?.metadata.creationTime;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [WashUi.card, WashUi.neon.withValues(alpha: 0.08)],
        ),
        border: Border.all(color: WashUi.neon.withValues(alpha: 0.18)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _openDetails,
                child: ProfileAvatar(
                  name: name,
                  photoUrl: p?.photoUrl ?? '',
                  radius: 32,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    if ((p?.phone ?? '').isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(p!.phone, style: CText.caption),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: WashUi.success,
                          ),
                        ],
                      ),
                    ],
                    if (joined != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'customerProfile.memberSince'.tr(
                          namedArgs: {
                            'date': DateFormat.yMMMM(
                              context.locale.languageCode,
                            ).format(joined),
                          },
                        ),
                        style: CText.micro,
                      ),
                    ],
                    const SizedBox(height: 8),
                    LoyaltyTitleBadge(
                      completedOrders: widget.completedOrders,
                      color: WashUi.neon,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'myDetails.title'.tr(),
                onPressed: _openDetails,
                icon: const Icon(Icons.edit_outlined, color: WashUi.dim),
              ),
            ],
          ),
          const Divider(height: 26, color: CUi.line),
          StreamBuilder<List<WashCard>>(
            stream: _cards,
            builder: (context, snap) {
              final cards = snap.data ?? const <WashCard>[];
              final now = DateTime.now();
              final active = [
                for (final c in cards)
                  if (c.statusAt(now) == WashCardStatus.active) c,
              ];
              final remaining = active.fold<int>(
                0,
                (sum, c) => sum + c.washesRemaining,
              );
              final used = cards.fold<int>(
                0,
                (sum, c) => sum + (c.washesTotal - c.washesRemaining),
              );
              return Row(
                children: [
                  _Stat('${active.length}', 'customerProfile.activeCards'.tr()),
                  _divider(),
                  _Stat('$remaining', 'customerProfile.remainingWashes'.tr()),
                  _divider(),
                  _Stat('$used', 'customerProfile.usedWashes'.tr()),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 30, color: CUi.line);
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: WashUi.neon,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: CText.micro,
        ),
      ],
    ),
  );
}

/// "ملفك مكتمل 50%" + الخطوات الناقصة (كل واحدة بتفتح مكانها).
class _CompletionCard extends StatelessWidget {
  const _CompletionCard({
    required this.completion,
    required this.onDetails,
    required this.onAddVehicle,
  });

  final ProfileCompletion completion;
  final VoidCallback onDetails;
  final VoidCallback onAddVehicle;

  @override
  Widget build(BuildContext context) {
    final steps = [
      if (!completion.hasName)
        (Icons.person_outline_rounded, 'customerProfile.stepName', onDetails),
      if (!completion.hasEmail)
        (Icons.alternate_email_rounded, 'customerProfile.stepEmail', onDetails),
      if (!completion.hasPhoto)
        (Icons.photo_camera_outlined, 'customerProfile.stepPhoto', onDetails),
      if (!completion.hasVehicle)
        (
          Icons.directions_car_outlined,
          'customerProfile.stepVehicle',
          onAddVehicle,
        ),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: CUi.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'customerProfile.completion'.tr(
                    namedArgs: {'percent': '${completion.percent}'},
                  ),
                  style: CText.title,
                ),
              ),
              Text(
                '${completion.percent}%',
                style: const TextStyle(
                  color: WashUi.neon,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: completion.percent / 100,
              minHeight: 6,
              color: WashUi.neon,
              backgroundColor: WashUi.field,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (icon, key, onTap) in steps)
                ActionChip(
                  avatar: Icon(icon, size: 16, color: WashUi.neon),
                  label: Text(key.tr()),
                  onPressed: onTap,
                  backgroundColor: WashUi.field,
                  labelStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                  side: BorderSide.none,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
