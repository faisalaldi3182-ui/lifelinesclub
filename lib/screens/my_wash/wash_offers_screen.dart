import 'package:cloud_functions/cloud_functions.dart';
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/car_wash_models.dart';
import '../../models/wash_offer.dart';
import '../../services/car_wash_repository.dart';
import '../../services/wash_offer_service.dart';
import '../../widgets/info_tip.dart';
import '../customer/offer_screens.dart' show offerDiscountLabel;
import 'wash_ui.dart';

const _segments = ['all', 'active', 'low', 'ended', 'inactive', 'manual'];
const _validityDays = [3, 7, 14, 30];

/// "عروض لعملائي": العروض اللي المغسلة بعتتها + إحصائياتها + عرض جديد.
/// الميزة بتتفعّل لكل مغسلة من لوحة التحكم، والحد الأقصى من الإدارة.
class WashOffersScreen extends StatefulWidget {
  const WashOffersScreen({super.key});

  @override
  State<WashOffersScreen> createState() => _WashOffersScreenState();
}

class _WashOffersScreenState extends State<WashOffersScreen> {
  final _service = WashOfferService();
  final String _washId = FirebaseAuth.instance.currentUser!.uid;
  late final _offers = _service.watchWashOffers(_washId);

  Future<void> _newOffer() async {
    final sent = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => NewWashOfferScreen(service: _service)),
    );
    if (sent != null && mounted) {
      WashUi.snack(
        context,
        'washOffers.sentDone'.tr(namedArgs: {'n': '$sent'}),
      );
    }
  }

  Future<void> _stop(WashOffer offer) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: WashUi.card,
        title: Text(
          'washOffers.stopTitle'.tr(),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          'washOffers.stopBody'.tr(),
          style: const TextStyle(color: WashUi.dim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('common.cancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'washOffers.stop'.tr(),
              style: const TextStyle(color: WashUi.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.stop(offer.id);
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'washOffers.saveError'.tr(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar(
        'washOffers.title'.tr(),
        actions: [
          InfoTip('washOffers.info'.tr(), title: 'washOffers.title'.tr()),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: WashUi.neon,
        foregroundColor: Colors.black,
        onPressed: _newOffer,
        icon: const Icon(Icons.campaign_rounded),
        label: Text('washOffers.new'.tr()),
      ),
      body: StreamBuilder<List<WashOffer>>(
        stream: _offers,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(
                'washOffers.loadError'.tr(),
                style: const TextStyle(color: WashUi.dim),
              ),
            );
          }
          final list = snap.data;
          if (list == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'washOffers.empty'.tr(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: WashUi.dim, height: 1.6),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _SentOfferCard(
              offer: list[i],
              service: _service,
              onStop: () => _stop(list[i]),
            ),
          );
        },
      ),
    );
  }
}

class _SentOfferCard extends StatefulWidget {
  const _SentOfferCard({
    required this.offer,
    required this.service,
    required this.onStop,
  });

  final WashOffer offer;
  final WashOfferService service;
  final VoidCallback onStop;

  @override
  State<_SentOfferCard> createState() => _SentOfferCardState();
}

class _SentOfferCardState extends State<_SentOfferCard> {
  late final Future<OfferStats> _stats = widget.service.stats(widget.offer.id);

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final status = offer.isStopped
        ? 'washOffers.statusStopped'.tr()
        : offer.isExpired
        ? 'washOffers.statusExpired'.tr()
        : 'washOffers.statusLive'.tr();
    final date = offer.createdAt == null
        ? ''
        : DateFormat.yMMMd(
            context.locale.languageCode,
          ).format(offer.createdAt!.toLocal());
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: offer.isLive
              ? WashUi.neon.withValues(alpha: 0.4)
              : Colors.transparent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  offer.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  color: offer.isLive ? WashUi.success : WashUi.dim,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              date,
              'washOffers.segment.${offer.segment}'.tr(),
              if (offer.isDiscount)
                'washOffers.discountOn'.tr(
                  namedArgs: {
                    'value': offerDiscountLabel(offer),
                    'package':
                        offer.packageName ?? 'washOffers.allPackages'.tr(),
                  },
                ),
            ].where((s) => s.isNotEmpty).join(' • '),
            style: const TextStyle(color: WashUi.dim, fontSize: 12),
          ),
          const SizedBox(height: 10),
          FutureBuilder<OfferStats>(
            future: _stats,
            builder: (context, stats) => Row(
              children: [
                _Stat('washOffers.statSent'.tr(), '${offer.recipientsCount}'),
                _Stat(
                  'washOffers.statOpened'.tr(),
                  stats.hasData ? '${stats.data!.opens}' : '—',
                ),
                if (offer.isDiscount)
                  _Stat(
                    'washOffers.statBought'.tr(),
                    stats.hasData ? '${stats.data!.purchases}' : '—',
                  ),
              ],
            ),
          ),
          if (offer.isLive)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: widget.onStop,
                icon: const Icon(
                  Icons.stop_circle_outlined,
                  color: WashUi.danger,
                  size: 18,
                ),
                label: Text(
                  'washOffers.stop'.tr(),
                  style: const TextStyle(color: WashUi.danger),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: WashUi.neon,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          Text(label, style: const TextStyle(color: WashUi.dim, fontSize: 11)),
        ],
      ),
    );
  }
}

/// عرض جديد: النوع، النص، الخصم، المدة، والعملاء — بيتبعت على طول باسم
/// المغسلة. السيرفر بيتأكد من الحصة ومن إن العملاء عملاء المغسلة فعلاً.
class NewWashOfferScreen extends StatefulWidget {
  const NewWashOfferScreen({super.key, required this.service});

  final WashOfferService service;

  @override
  State<NewWashOfferScreen> createState() => _NewWashOfferScreenState();
}

class _NewWashOfferScreenState extends State<NewWashOfferScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _value = TextEditingController();
  late final Future<OfferSetup> _setup = widget.service.loadSetup();
  late final Stream<List<WashPackage>> _packages = CarWashRepository()
      .watchPackages(FirebaseAuth.instance.currentUser!.uid);

  bool _discount = true;
  String _kind = 'percent';
  String? _packageId;
  int _days = 7;
  String _segment = 'all';
  final Set<String> _chosen = {};
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _value.dispose();
    super.dispose();
  }

  int _audience(OfferSetup setup) =>
      _segment == 'manual' ? _chosen.length : setup.counts[_segment] ?? 0;

  Future<void> _send(OfferSetup setup) async {
    if (!_form.currentState!.validate()) return;
    final count = _audience(setup);
    if (count == 0) {
      WashUi.snack(context, 'washOffers.noAudience'.tr(), error: true);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: WashUi.card,
        title: Text(
          'washOffers.confirmTitle'.tr(),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          'washOffers.confirmBody'.tr(namedArgs: {'n': '$count'}),
          style: const TextStyle(color: WashUi.dim, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('common.cancel'.tr()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('washOffers.send'.tr()),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    try {
      final sent = await widget.service.send(
        title: _title.text.trim(),
        body: _body.text.trim(),
        discount: _discount,
        discountKind: _kind,
        discountValue: double.tryParse(_value.text.trim()),
        packageId: _packageId,
        validityDays: _days,
        segment: _segment,
        customerIds: _chosen.toList(),
      );
      if (mounted) Navigator.of(context).pop(sent);
    } on FirebaseFunctionsException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      WashUi.snack(
        context,
        e.message ?? 'washOffers.sendError'.tr(),
        error: true,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      WashUi.snack(context, 'washOffers.sendError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('washOffers.new'.tr()),
      body: FutureBuilder<OfferSetup>(
        future: _setup,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(
                'washOffers.loadError'.tr(),
                style: const TextStyle(color: WashUi.dim),
              ),
            );
          }
          final setup = snap.data;
          if (setup == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          if (!setup.quota.enabled) {
            return _Centered('washOffers.disabled'.tr());
          }
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              children: [
                _QuotaBanner(quota: setup.quota),
                const SizedBox(height: 16),
                if (setup.quota.left > 0) ..._fields(setup),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: FutureBuilder<OfferSetup>(
        future: _setup,
        builder: (context, snap) {
          final setup = snap.data;
          if (setup == null || !setup.quota.enabled || setup.quota.left <= 0) {
            return const SizedBox.shrink();
          }
          return WashSaveBar(
            label: 'washOffers.sendTo'.tr(
              namedArgs: {'n': '${_audience(setup)}'},
            ),
            saving: _sending,
            onPressed: () => _send(setup),
          );
        },
      ),
    );
  }

  List<Widget> _fields(OfferSetup setup) {
    const white = TextStyle(color: Colors.white);
    return [
      // ---------- النوع ----------
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.percent_rounded),
            label: Text('washOffers.typeDiscount'.tr()),
          ),
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.campaign_outlined),
            label: Text('washOffers.typeAnnouncement'.tr()),
          ),
        ],
        selected: {_discount},
        onSelectionChanged: (s) => setState(() => _discount = s.first),
        style: _segmentStyle(),
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _title,
        style: white,
        inputFormatters: [LengthLimitingTextInputFormatter(60)],
        decoration: WashUi.input(
          'washOffers.titleField'.tr(),
          hint: 'washOffers.titleHint'.tr(),
          icon: Icons.title_rounded,
        ),
        validator: (v) => (v ?? '').trim().length < 3
            ? 'washOffers.titleRequired'.tr()
            : null,
      ),
      const SizedBox(height: 12),
      TextFormField(
        controller: _body,
        style: white,
        minLines: 3,
        maxLines: 5,
        inputFormatters: [LengthLimitingTextInputFormatter(300)],
        decoration: WashUi.input(
          'washOffers.bodyField'.tr(),
          hint: 'washOffers.bodyHint'.tr(),
        ),
        validator: (v) =>
            (v ?? '').trim().length < 5 ? 'washOffers.bodyRequired'.tr() : null,
      ),

      // ---------- الخصم ----------
      if (_discount) ...[
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _value,
                style: white,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: WashUi.input(
                  'washOffers.valueField'.tr(),
                  suffix: _kind == 'percent' ? '%' : 'carWash.currency'.tr(),
                ),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) {
                    return 'washOffers.valueRequired'.tr();
                  }
                  if (_kind == 'percent' &&
                      (n > 90 || n != n.roundToDouble())) {
                    return 'washOffers.percentRange'.tr();
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 10),
            SegmentedButton<String>(
              segments: [
                const ButtonSegment(value: 'percent', label: Text('%')),
                ButtonSegment(
                  value: 'amount',
                  label: Text('carWash.currency'.tr()),
                ),
              ],
              selected: {_kind},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _kind = s.first),
              style: _segmentStyle(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<WashPackage>>(
          stream: _packages,
          builder: (context, snap) {
            final packages = (snap.data ?? const <WashPackage>[])
                .where((p) => p.isActive)
                .toList();
            final languageCode = context.locale.languageCode;
            return DropdownButtonFormField<String?>(
              initialValue: packages.any((p) => p.id == _packageId)
                  ? _packageId
                  : null,
              dropdownColor: WashUi.card,
              style: white,
              decoration: WashUi.input(
                'washOffers.packageField'.tr(),
                icon: Icons.inventory_2_outlined,
              ),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text('washOffers.allPackages'.tr()),
                ),
                for (final p in packages)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(p.name(languageCode)),
                  ),
              ],
              onChanged: (v) => setState(() => _packageId = v),
            );
          },
        ),
      ],

      // ---------- المدة ----------
      const SizedBox(height: 18),
      WashSectionTitle('washOffers.validity'.tr()),
      Wrap(
        spacing: 8,
        children: [
          for (final d in _validityDays)
            _Chip(
              label: 'washOffers.days'.tr(namedArgs: {'n': '$d'}),
              selected: _days == d,
              onTap: () => setState(() => _days = d),
            ),
        ],
      ),

      // ---------- العملاء ----------
      const SizedBox(height: 18),
      WashSectionTitle(
        'washOffers.audience'.tr(),
        action: InfoTip(
          'washOffers.audienceInfo'.tr(),
          title: 'washOffers.audience'.tr(),
        ),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final seg in _segments)
            _Chip(
              label: seg == 'manual'
                  ? 'washOffers.segment.manual'.tr()
                  : '${'washOffers.segment.$seg'.tr()} (${setup.counts[seg] ?? 0})',
              selected: _segment == seg,
              onTap: () => setState(() => _segment = seg),
            ),
        ],
      ),
      if (_segment == 'manual') ...[
        const SizedBox(height: 10),
        if (setup.customers.isEmpty)
          Text(
            'washOffers.noCustomers'.tr(),
            style: const TextStyle(color: WashUi.dim),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: WashUi.card,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final c in setup.customers)
                  CheckboxListTile(
                    value: _chosen.contains(c.id),
                    onChanged: (v) => setState(
                      () =>
                          v == true ? _chosen.add(c.id) : _chosen.remove(c.id),
                    ),
                    activeColor: WashUi.neon,
                    checkColor: Colors.black,
                    title: Text(
                      c.name.isEmpty ? 'washOffers.unnamed'.tr() : c.name,
                      style: white,
                    ),
                    subtitle: Text(
                      c.active
                          ? 'washOffers.remaining'.tr(
                              namedArgs: {'n': '${c.remaining ?? 0}'},
                            )
                          : 'washOffers.noActiveCard'.tr(),
                      style: const TextStyle(color: WashUi.dim, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ];
  }

  ButtonStyle _segmentStyle() => SegmentedButton.styleFrom(
    backgroundColor: WashUi.field,
    foregroundColor: Colors.white,
    selectedBackgroundColor: WashUi.neon,
    selectedForegroundColor: Colors.black,
    side: BorderSide.none,
  );
}

class _QuotaBanner extends StatelessWidget {
  const _QuotaBanner({required this.quota});

  final OfferQuota quota;

  @override
  Widget build(BuildContext context) {
    final period = quota.period == 'month'
        ? 'washOffers.perMonth'.tr()
        : 'washOffers.perWeek'.tr();
    final full = quota.left <= 0;
    final color = full ? WashUi.warning : WashUi.neon;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            full ? Icons.hourglass_bottom_rounded : Icons.campaign_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              full
                  ? 'washOffers.quotaFull'.tr(
                      namedArgs: {'limit': '${quota.limit}', 'period': period},
                    )
                  : 'washOffers.quota'.tr(
                      namedArgs: {
                        'used': '${quota.used}',
                        'limit': '${quota.limit}',
                        'period': period,
                      },
                    ),
              style: const TextStyle(color: Colors.white, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: WashUi.neon,
      backgroundColor: WashUi.field,
      labelStyle: TextStyle(
        color: selected ? Colors.black : Colors.white,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide.none,
      showCheckmark: false,
      onSelected: (_) => onTap(),
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: WashUi.dim, height: 1.6),
        ),
      ),
    );
  }
}
