import 'dart:io';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/api/api_client.dart';
import '../../core/image_limits.dart';

import '../../models/car_wash_models.dart';
import '../../models/wash_offer.dart';
import '../../services/car_wash_repository.dart';
import '../../services/wash_discovery_service.dart' show formatPrice;
import '../../services/wash_offer_service.dart';
import '../../widgets/info_tip.dart';
import '../../widgets/offer_widgets.dart';
import 'wash_ui.dart';

const _segments = ['all', 'active', 'low', 'ended', 'inactive', 'manual'];
const _validityDays = [3, 7, 14, 30];

String _money(double v) => '${formatPrice(v)} ${'carWash.currency'.tr()}';

String _date(BuildContext context, DateTime? d, {bool time = false}) {
  if (d == null) return '';
  final f = DateFormat.MMMd(context.locale.languageCode);
  return time ? f.add_jm().format(d.toLocal()) : f.format(d.toLocal());
}

String _statusLabel(WashOffer o) {
  if (o.isScheduled) return 'washOffers.statusScheduled'.tr();
  if (o.isStopped) return 'washOffers.statusStopped'.tr();
  if (o.status == 'empty') return 'washOffers.statusEmpty'.tr();
  if (o.soldOut) return 'washOffers.statusSoldOut'.tr();
  if (o.isExpired) return 'washOffers.statusExpired'.tr();
  return 'washOffers.statusLive'.tr();
}

Color _statusColor(WashOffer o) => o.isScheduled
    ? const Color(0xFF60A5FA)
    : o.isLive
    ? WashUi.success
    : WashUi.dim;

/// "عروض لعملائي": الحصة، الحملات التلقائية، والعروض المرسلة بنتايجها.
class WashOffersScreen extends StatefulWidget {
  const WashOffersScreen({super.key, this.service});

  final WashOfferService? service;

  @override
  State<WashOffersScreen> createState() => _WashOffersScreenState();
}

class _WashOffersScreenState extends State<WashOffersScreen> {
  late final _service = widget.service ?? WashOfferService();
  final String _washId = FirebaseAuth.instance.currentUser!.uid;
  late final _offers = _service.watchWashOffers(_washId);
  late Future<OfferSetup> _setup = _service.loadSetup();

  void _reloadSetup() => setState(() => _setup = _service.loadSetup());

  Future<void> _newOffer(OfferSetup setup, {WashOffer? repeat}) async {
    final navigator = Navigator.of(context);
    final template = repeat == null
        ? await navigator.push<OfferTemplate>(
            MaterialPageRoute(
              settings: const RouteSettings(name: '/wash_offer_templates'),
              builder: (_) => WashOfferTemplatesScreen(quota: setup.quota),
            ),
          )
        : OfferTemplate.of(repeat.template);
    if (template == null || !mounted) return;
    final result = await navigator.push<String>(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/new_wash_offer'),
        builder: (_) => NewWashOfferScreen(
          service: _service,
          setup: setup,
          template: template,
          repeat: repeat,
        ),
      ),
    );
    if (result != null && mounted) {
      WashUi.snack(context, result);
      _reloadSetup();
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
      body: FutureBuilder<OfferSetup>(
        future: _setup,
        builder: (context, setupSnap) {
          final setup = setupSnap.data;
          if (setupSnap.hasError) {
            return _Centered('washOffers.loadError'.tr());
          }
          if (setup == null) {
            return const Center(
              child: CircularProgressIndicator(color: WashUi.neon),
            );
          }
          if (!setup.quota.enabled) {
            return _Centered('washOffers.disabled'.tr());
          }
          return StreamBuilder<List<WashOffer>>(
            stream: _offers,
            builder: (context, snap) {
              final list = snap.data ?? const <WashOffer>[];
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                children: [
                  QuotaBar(quota: setup.quota),
                  if (setup.permissions.automationsAllowed) ...[
                    const SizedBox(height: 10),
                    _Tile(
                      icon: Icons.autorenew_rounded,
                      title: 'washOffers.autoTitle'.tr(),
                      subtitle: 'washOffers.autoActive'.tr(
                        namedArgs: {
                          'n':
                              '${setup.automations.values.where((a) => a.enabled).length}',
                        },
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            settings: const RouteSettings(name: '/wash_automations'),
                            builder: (_) => WashAutomationsScreen(
                              service: _service,
                              setup: setup,
                            ),
                          ),
                        );
                        _reloadSetup();
                      },
                    ),
                  ],
                  const SizedBox(height: 18),
                  WashSectionTitle('washOffers.sentTitle'.tr()),
                  if (snap.hasError)
                    Text(
                      'washOffers.loadError'.tr(),
                      style: const TextStyle(color: WashUi.dim),
                    )
                  else if (snap.data == null)
                    const Center(
                      child: CircularProgressIndicator(color: WashUi.neon),
                    )
                  else if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'washOffers.empty'.tr(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: WashUi.dim, height: 1.6),
                      ),
                    )
                  else
                    for (final o in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _SentOfferRow(
                          offer: o,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              settings: const RouteSettings(name: '/wash_offer_report'),
                              builder: (_) => WashOfferReportScreen(
                                offerId: o.id,
                                service: _service,
                                history: list,
                                onRepeat: setup.quota.left > 0 && !o.isAuto
                                    ? (offer) => _newOffer(setup, repeat: offer)
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: FutureBuilder<OfferSetup>(
        future: _setup,
        builder: (context, snap) {
          final setup = snap.data;
          if (setup == null || !setup.quota.enabled || setup.quota.left <= 0) {
            return const SizedBox.shrink();
          }
          return FloatingActionButton.extended(
            backgroundColor: WashUi.neon,
            foregroundColor: Colors.black,
            onPressed: () => _newOffer(setup),
            icon: const Icon(Icons.campaign_rounded),
            label: Text('washOffers.new'.tr()),
          );
        },
      ),
    );
  }
}

/// "متبقٍ لك هذا الأسبوع: 1 من 2" بنقاط.
class QuotaBar extends StatelessWidget {
  const QuotaBar({super.key, required this.quota});

  final OfferQuota quota;

  @override
  Widget build(BuildContext context) {
    final full = quota.left <= 0;
    final color = full ? WashUi.warning : WashUi.neon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              full
                  ? 'washOffers.quotaFull'.tr()
                  : quota.period == 'month'
                  ? 'washOffers.leftMonth'.tr()
                  : 'washOffers.leftWeek'.tr(),
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          for (var i = 0; i < quota.limit && i < 10; i++)
            Container(
              width: 18,
              height: 8,
              margin: const EdgeInsetsDirectional.only(start: 4),
              decoration: BoxDecoration(
                color: i < quota.left ? color : const Color(0xFF33333F),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          const SizedBox(width: 8),
          Text(
            'washOffers.leftOf'.tr(
              namedArgs: {'left': '${quota.left}', 'limit': '${quota.limit}'},
            ),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WashUi.card,
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: WashUi.neon.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: WashUi.neon),
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: WashUi.dim, fontSize: 12),
        ),
        trailing: const Icon(Icons.chevron_right_rounded, color: WashUi.dim),
      ),
    );
  }
}

class _SentOfferRow extends StatelessWidget {
  const _SentOfferRow({required this.offer, required this.onTap});

  final WashOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final template = OfferTemplate.of(offer.template);
    final rate = offer.recipientsCount == 0
        ? 0
        : (offer.usesCount * 100 / offer.recipientsCount).round();
    return Material(
      color: WashUi.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: template.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: offer.hasBenefit
                    ? Text(
                        offerHeadlineOf(offer),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: template.accent,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      )
                    : Icon(template.icon, color: template.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      offer.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (offer.isAuto) 'washOffers.autoBadge'.tr(),
                        offer.isScheduled
                            ? _date(context, offer.sendAt, time: true)
                            : 'washOffers.rowStats'.tr(
                                namedArgs: {
                                  'sent': '${offer.recipientsCount}',
                                  'rate': '$rate',
                                },
                              ),
                      ].join(' • '),
                      style: const TextStyle(color: WashUi.dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _statusLabel(offer),
                    style: TextStyle(
                      color: _statusColor(offer),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (offer.revenue > 0)
                    Text(
                      _money(offer.revenue),
                      style: const TextStyle(
                        color: WashUi.neon,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// اختيار القالب
// =====================================================================

class WashOfferTemplatesScreen extends StatelessWidget {
  const WashOfferTemplatesScreen({super.key, required this.quota});

  final OfferQuota quota;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('washOffers.new'.tr()),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          QuotaBar(quota: quota),
          const SizedBox(height: 18),
          WashSectionTitle('washOffers.pickTemplate'.tr()),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.95,
            children: [
              for (final t in OfferTemplate.all)
                _TemplateCard(
                  template: t,
                  onTap: () => Navigator.of(context).pop(t),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'washOffers.templateHint'.tr(),
            textAlign: TextAlign.center,
            style: const TextStyle(color: WashUi.dim, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.onTap});

  final OfferTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sample = switch (template.key) {
      'renewal' => '+2',
      'weekend' => '20%',
      'winback' => 'washOffers.tpl.winbackShort'.tr(),
      'limited' => 'washOffers.tpl.limitedShort'.tr(),
      'size' => 'SUV',
      _ => '',
    };
    return Material(
      color: WashUi.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: OfferBackground(
                template: template,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Align(
                    alignment: AlignmentDirectional.bottomStart,
                    child: sample.isEmpty
                        ? Icon(template.icon, color: template.accent, size: 28)
                        : Text(
                            sample,
                            style: TextStyle(
                              color: template.accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'washOffers.tpl.${template.key}'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    'washOffers.tpl.${template.key}Hint'.tr(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: WashUi.dim, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// تجهيز العرض + المعاينة
// =====================================================================

class NewWashOfferScreen extends StatefulWidget {
  const NewWashOfferScreen({
    super.key,
    required this.service,
    required this.setup,
    required this.template,
    this.repeat,
  });

  final WashOfferService service;
  final OfferSetup setup;
  final OfferTemplate template;

  /// "كرّر العرض": نفس الإعدادات تتملّى.
  final WashOffer? repeat;

  @override
  State<NewWashOfferScreen> createState() => _NewWashOfferScreenState();
}

class _NewWashOfferScreenState extends State<NewWashOfferScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _value = TextEditingController(text: '20');
  final _seats = TextEditingController(text: '20');
  final String _washId = FirebaseAuth.instance.currentUser!.uid;
  late final Stream<List<WashPackage>> _packages = CarWashRepository()
      .watchPackages(_washId);
  late final Stream<CarWashProfile?> _profile = CarWashRepository()
      .watchProfile(_washId);

  late String _type = widget.template.type;
  String _kind = 'percent';
  int _bonus = 2;
  String? _packageId;
  VehicleSize? _size;
  int _days = 7;
  String _segment = 'all';
  final Set<String> _chosen = {};
  DateTime? _sendAt;
  File? _image;
  bool _copyEdited = false;
  bool _sending = false;

  bool get _limited => widget.template.key == 'limited';
  bool get _sized => widget.template.key == 'size';

  @override
  void initState() {
    super.initState();
    final r = widget.repeat;
    if (r != null) {
      _type = r.type;
      _kind = r.discountKind ?? 'percent';
      _bonus = r.bonusWashes ?? 2;
      if (r.discountValue != null) _value.text = formatPrice(r.discountValue!);
      if (r.maxUses != null) _seats.text = '${r.maxUses}';
      _packageId = r.packageId;
      _size = VehicleSizeX.fromKey(r.size);
      _days = r.validityDays;
      _segment = r.segment.startsWith('auto_') ? 'all' : r.segment;
      _title.text = r.title;
      _body.text = r.body;
      _copyEdited = true;
    } else {
      if (widget.template.key == 'winback') _segment = 'ended';
      if (widget.template.key == 'renewal') _segment = 'low';
      if (_sized) _size = VehicleSize.suv;
      _fillCopy();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    _value.dispose();
    _seats.dispose();
    super.dispose();
  }

  String get _gift => offerGiftLabel(
    _type,
    bonus: _bonus,
    kind: _kind,
    value: double.tryParse(_value.text.trim()) ?? 0,
  );

  /// الصياغة الجاهزة بتتحدّث مع الهدية والمدة، لحد ما المغسلة تعدّلها.
  void _fillCopy() {
    if (_copyEdited || _type == 'announcement') return;
    final copy = widget.template.defaultCopy(gift: _gift, days: _days);
    _title.text = copy.title;
    _body.text = copy.body;
  }

  void _update(VoidCallback fn) => setState(() {
    fn();
    _fillCopy();
  });

  int _audience() => _segment == 'manual'
      ? _chosen.length
      : widget.setup.counts[_segment] ?? 0;

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 14)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );
    if (time == null) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    setState(() => _sendAt = at.isBefore(now) ? null : at);
  }

  Future<void> _pickImage() async {
    final picked = await pickImageForUpload(maxSide: 1200);
    if (picked != null) setState(() => _image = picked);
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final count = _audience();
    if (count == 0) {
      WashUi.snack(context, 'washOffers.noAudience'.tr(), error: true);
      return;
    }
    if (_sized && _size == null) {
      WashUi.snack(context, 'washOffers.sizeRequired'.tr(), error: true);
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
          _sendAt == null
              ? 'washOffers.confirmBody'.tr(namedArgs: {'n': '$count'})
              : 'washOffers.confirmScheduled'.tr(
                  namedArgs: {
                    'n': '$count',
                    'at': _date(context, _sendAt, time: true),
                  },
                ),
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
      String? imageUrl;
      if (_image != null) {
        imageUrl = await widget.service.uploadImage(_washId, _image!);
      }
      final result = await widget.service.send(
        template: widget.template.key,
        type: _type,
        title: _title.text.trim(),
        body: _body.text.trim(),
        discountKind: _kind,
        discountValue: double.tryParse(_value.text.trim()),
        bonusWashes: _bonus,
        packageId: _packageId,
        size: _size?.key,
        maxUses: _limited ? int.tryParse(_seats.text.trim()) : null,
        imageUrl: imageUrl,
        validityDays: _days,
        segment: _segment,
        customerIds: _chosen.toList(),
        sendAt: _sendAt,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        result.recipients != null
            ? 'washOffers.sentDone'.tr(namedArgs: {'n': '${result.recipients}'})
            : 'washOffers.scheduledDone'.tr(
                namedArgs: {
                  'at': _date(context, result.scheduledAt, time: true),
                },
              ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      WashUi.snack(
        context,
        (e.message.isEmpty ? 'washOffers.sendError'.tr() : e.message),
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
    final perms = widget.setup.permissions;
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('washOffers.tpl.${widget.template.key}'.tr()),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            // ---------- المعاينة ----------
            Text(
              'washOffers.preview'.tr(),
              style: const TextStyle(color: WashUi.dim, fontSize: 12),
            ),
            const SizedBox(height: 8),
            StreamBuilder<CarWashProfile?>(
              stream: _profile,
              builder: (context, snap) => _Preview(
                template: widget.template,
                washName: snap.data?.name ?? '',
                washLogoUrl: snap.data?.logoUrl ?? '',
                type: _type,
                headline: offerHeadline(
                  _type,
                  bonus: _bonus,
                  kind: _kind,
                  value: double.tryParse(_value.text.trim()) ?? 0,
                ),
                gift: _gift,
                title: _title.text,
                body: _body.text,
                image: _image,
                seats: _limited ? int.tryParse(_seats.text.trim()) : null,
                days: _days,
              ),
            ),
            const SizedBox(height: 18),

            // ---------- الهدية ----------
            if (widget.template.type != 'announcement') ...[
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'bonus',
                    icon: const Icon(Icons.card_giftcard_rounded),
                    label: Text('washOffers.typeBonus'.tr()),
                  ),
                  ButtonSegment(
                    value: 'discount',
                    icon: const Icon(Icons.percent_rounded),
                    label: Text('washOffers.typeDiscount'.tr()),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (s) => _update(() => _type = s.first),
                style: _segmentStyle(),
              ),
              const SizedBox(height: 14),
              if (_type == 'bonus')
                _Stepper(
                  label: 'washOffers.bonusField'.tr(),
                  value: _bonus,
                  min: 1,
                  max: 10,
                  onChanged: (v) => _update(() => _bonus = v),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _value,
                        style: const TextStyle(color: Colors.white),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => _update(() {}),
                        decoration: WashUi.input(
                          'washOffers.valueField'.tr(),
                          suffix: _kind == 'percent'
                              ? '%'
                              : 'carWash.currency'.tr(),
                        ),
                        validator: (v) {
                          final n = double.tryParse((v ?? '').trim());
                          if (n == null || n <= 0) {
                            return 'washOffers.valueRequired'.tr();
                          }
                          if (_kind == 'percent' &&
                              (n > perms.maxDiscountPercent ||
                                  n != n.roundToDouble())) {
                            return 'washOffers.percentRange'.tr(
                              namedArgs: {'max': '${perms.maxDiscountPercent}'},
                            );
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
                      onSelectionChanged: (s) => _update(() => _kind = s.first),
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
                    style: const TextStyle(color: Colors.white),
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
              if (_sized) ...[
                const SizedBox(height: 14),
                WashSectionTitle('washOffers.sizeField'.tr()),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in VehicleSizeX.carSizes)
                      _Chip(
                        label: s.labelKey.tr(),
                        selected: _size == s,
                        onTap: () => setState(() => _size = s),
                      ),
                  ],
                ),
              ],
              if (_limited) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _seats,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: WashUi.input(
                    'washOffers.seatsField'.tr(),
                    icon: Icons.event_seat_outlined,
                  ),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    return n == null || n < 1 || n > 1000
                        ? 'washOffers.seatsRange'.tr()
                        : null;
                  },
                ),
              ],
              const SizedBox(height: 18),
            ],

            // ---------- النص ----------
            TextFormField(
              controller: _title,
              style: const TextStyle(color: Colors.white),
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              onChanged: (_) => setState(() => _copyEdited = true),
              decoration: WashUi.input(
                'washOffers.titleField'.tr(),
                icon: Icons.title_rounded,
              ),
              validator: (v) => (v ?? '').trim().length < 3
                  ? 'washOffers.titleRequired'.tr()
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _body,
              style: const TextStyle(color: Colors.white),
              minLines: 3,
              maxLines: 5,
              inputFormatters: [LengthLimitingTextInputFormatter(300)],
              onChanged: (_) => setState(() => _copyEdited = true),
              decoration: WashUi.input(
                'washOffers.bodyField'.tr(),
                hint: 'washOffers.bodyHint'.tr(),
              ),
              validator: (v) => (v ?? '').trim().length < 5
                  ? 'washOffers.bodyRequired'.tr()
                  : null,
            ),
            const SizedBox(height: 6),
            Text(
              'washOffers.noContacts'.tr(),
              style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
            ),
            if (perms.customImageAllowed) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickImage,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white24),
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.image_outlined, color: WashUi.neon),
                label: Text(
                  _image == null
                      ? 'washOffers.addImage'.tr()
                      : 'washOffers.changeImage'.tr(),
                ),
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
                    onTap: () => _update(() => _days = d),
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
                        : '${'washOffers.segment.$seg'.tr()} (${widget.setup.counts[seg] ?? 0})',
                    selected: _segment == seg,
                    onTap: () => setState(() => _segment = seg),
                  ),
              ],
            ),
            if (_segment == 'manual') ...[
              const SizedBox(height: 10),
              _ManualPicker(
                customers: widget.setup.customers,
                chosen: _chosen,
                onChanged: () => setState(() {}),
              ),
            ],

            // ---------- الموعد ----------
            const SizedBox(height: 18),
            WashSectionTitle('washOffers.when'.tr()),
            Row(
              children: [
                Expanded(
                  child: _Chip(
                    label: 'washOffers.now'.tr(),
                    selected: _sendAt == null,
                    onTap: () => setState(() => _sendAt = null),
                    expand: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Chip(
                    label: _sendAt == null
                        ? 'washOffers.later'.tr()
                        : _date(context, _sendAt, time: true),
                    selected: _sendAt != null,
                    onTap: _pickSchedule,
                    expand: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'washOffers.quietNote'.tr(),
              style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
            ),
          ],
        ),
      ),
      bottomNavigationBar: WashSaveBar(
        label: _sendAt == null
            ? 'washOffers.sendTo'.tr(namedArgs: {'n': '${_audience()}'})
            : 'washOffers.scheduleTo'.tr(namedArgs: {'n': '${_audience()}'}),
        saving: _sending,
        onPressed: _send,
      ),
    );
  }
}

/// معاينة: الإشعار + كارت العرض زي ما العميل هيشوفهم بالظبط.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.template,
    required this.washName,
    required this.washLogoUrl,
    required this.type,
    required this.headline,
    required this.gift,
    required this.title,
    required this.body,
    required this.image,
    required this.seats,
    required this.days,
  });

  final OfferTemplate template;
  final String washName;
  final String washLogoUrl;
  final String type;
  final String headline;
  final String gift;
  final String title;
  final String body;
  final File? image;
  final int? seats;
  final int days;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xF52A2A36),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WashUi.neon,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Text(
                  'LL',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🎁 $title',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '$washName: $body',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFC9C9D1),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Stack(
          children: [
            OfferCard(
              template: template,
              washName: washName,
              washLogoUrl: washLogoUrl,
              headline: headline,
              gift: gift,
              title: title,
              expiresAt: DateTime.now().add(Duration(days: days)),
              seatsLeft: seats,
              badge: 'washOffer.forYou'.tr(),
            ),
            if (image != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 132,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: Opacity(
                    opacity: 0.55,
                    child: Image.file(image!, fit: BoxFit.cover),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ManualPicker extends StatelessWidget {
  const _ManualPicker({
    required this.customers,
    required this.chosen,
    required this.onChanged,
  });

  final List<OfferCustomer> customers;
  final Set<String> chosen;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    if (customers.isEmpty) {
      return Text(
        'washOffers.noCustomers'.tr(),
        style: const TextStyle(color: WashUi.dim),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (final c in customers)
            CheckboxListTile(
              value: chosen.contains(c.id),
              onChanged: (v) {
                v == true ? chosen.add(c.id) : chosen.remove(c.id);
                onChanged();
              },
              activeColor: WashUi.neon,
              checkColor: Colors.black,
              title: Text(
                c.name.isEmpty ? 'washOffers.unnamed'.tr() : c.name,
                style: const TextStyle(color: Colors.white),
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
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: WashUi.field,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: WashUi.dim)),
          ),
          IconButton(
            tooltip: '-',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_rounded, color: Colors.white),
          ),
          Text(
            '+$value',
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              color: WashUi.neon,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          IconButton(
            tooltip: '+',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_rounded, color: Colors.white),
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
    this.expand = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final chip = ChoiceChip(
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
    return expand ? SizedBox(width: double.infinity, child: chip) : chip;
  }
}

ButtonStyle _segmentStyle() => SegmentedButton.styleFrom(
  backgroundColor: WashUi.field,
  foregroundColor: Colors.white,
  selectedBackgroundColor: WashUi.neon,
  selectedForegroundColor: Colors.black,
  side: BorderSide.none,
);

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

// =====================================================================
// نتائج العرض
// =====================================================================

class WashOfferReportScreen extends StatelessWidget {
  const WashOfferReportScreen({
    super.key,
    required this.offerId,
    required this.service,
    required this.history,
    this.onRepeat,
  });

  final String offerId;
  final WashOfferService service;
  final List<WashOffer> history;
  final void Function(WashOffer offer)? onRepeat;

  Future<void> _stop(BuildContext context, WashOffer offer) async {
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
      await service.stop(offer.id);
    } catch (_) {
      if (context.mounted) {
        WashUi.snack(context, 'washOffers.saveError'.tr(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<WashOffer?>(
      stream: service.watchOffer(offerId),
      builder: (context, snap) {
        final o = snap.data;
        return Scaffold(
          backgroundColor: WashUi.bg,
          appBar: WashUi.appBar(o?.title ?? ''),
          body: o == null
              ? const Center(
                  child: CircularProgressIndicator(color: WashUi.neon),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    Text(
                      [
                        _statusLabel(o),
                        if (o.isScheduled)
                          _date(context, o.sendAt, time: true)
                        else if (o.isLive && o.expiresAt != null)
                          'washOffers.endsOn'.tr(
                            namedArgs: {'date': _date(context, o.expiresAt)},
                          ),
                      ].join(' • '),
                      style: TextStyle(color: _statusColor(o), fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    _RevenueCard(offer: o),
                    const SizedBox(height: 18),
                    WashSectionTitle('washOffers.funnel'.tr()),
                    _Funnel(offer: o),
                    if (history.length > 1) ...[
                      const SizedBox(height: 18),
                      WashSectionTitle('washOffers.compare'.tr()),
                      _Comparison(current: o, history: history),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        if (onRepeat != null)
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.of(context).pop();
                                onRepeat!(o);
                              },
                              style: _outline(Colors.white24, Colors.white),
                              child: Text('washOffers.repeat'.tr()),
                            ),
                          ),
                        if (onRepeat != null && (o.isLive || o.isScheduled))
                          const SizedBox(width: 10),
                        if (o.isLive || o.isScheduled)
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _stop(context, o),
                              style: _outline(
                                WashUi.danger.withValues(alpha: 0.5),
                                WashUi.danger,
                              ),
                              child: Text('washOffers.stop'.tr()),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }

  ButtonStyle _outline(Color border, Color fg) => OutlinedButton.styleFrom(
    foregroundColor: fg,
    side: BorderSide(color: border),
    minimumSize: const Size.fromHeight(48),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );
}

class _RevenueCard extends StatelessWidget {
  const _RevenueCard({required this.offer});

  final WashOffer offer;

  @override
  Widget build(BuildContext context) {
    final cost = offer.isBonus
        ? 'washOffers.costBonus'.plural(offer.bonusTotal)
        : offer.isDiscount
        ? 'washOffers.costDiscount'.tr(
            namedArgs: {'amount': _money(offer.discountTotal)},
          )
        : '';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'washOffers.revenue'.tr(),
            style: const TextStyle(color: WashUi.dim, fontSize: 12),
          ),
          Text(
            _money(offer.revenue),
            style: const TextStyle(
              color: WashUi.neon,
              fontSize: 32,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            [
              'washOffers.purchases'.plural(offer.usesCount),
              if (cost.isNotEmpty) cost,
            ].join(' • '),
            style: const TextStyle(color: Color(0xFFC9C9D1), fontSize: 12),
          ),
          if (offer.skippedCount > 0) ...[
            const SizedBox(height: 6),
            Text(
              'washOffers.skipped'.tr(
                namedArgs: {'n': '${offer.skippedCount}'},
              ),
              style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _Funnel extends StatelessWidget {
  const _Funnel({required this.offer});

  final WashOffer offer;

  @override
  Widget build(BuildContext context) {
    final base = offer.recipientsCount;
    Widget bar(String label, int n, Color color) {
      final pct = base == 0 ? 0.0 : (n / base).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                Text(
                  base == 0 || n == base
                      ? '$n'
                      : '$n (${(pct * 100).round()}%)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 10,
                backgroundColor: WashUi.field,
                color: color,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          bar('washOffers.statSent'.tr(), base, const Color(0xFF60A5FA)),
          bar(
            'washOffers.statOpened'.tr(),
            offer.opensCount,
            const Color(0xFF60A5FA),
          ),
          if (offer.hasBenefit)
            bar('washOffers.statBought'.tr(), offer.usesCount, WashUi.neon),
        ],
      ),
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison({required this.current, required this.history});

  final WashOffer current;
  final List<WashOffer> history;

  @override
  Widget build(BuildContext context) {
    final rows = history
        .where((o) => o.hasBenefit && o.recipientsCount > 0)
        .take(6)
        .toList();
    const head = TextStyle(color: WashUi.dim, fontSize: 11.5);
    return Container(
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text('washOffers.colOffer'.tr(), style: head),
                ),
                Expanded(child: Text('washOffers.colRate'.tr(), style: head)),
                Expanded(
                  child: Text('washOffers.colRevenue'.tr(), style: head),
                ),
              ],
            ),
          ),
          for (final o in rows)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: WashUi.field)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      o.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: o.id == current.id
                            ? FontWeight.w700
                            : FontWeight.w400,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${(o.usesCount * 100 / o.recipientsCount).round()}%',
                      style: TextStyle(
                        color: o.id == current.id ? WashUi.neon : Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      formatPrice(o.revenue),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// =====================================================================
// الحملات التلقائية
// =====================================================================

class WashAutomationsScreen extends StatefulWidget {
  const WashAutomationsScreen({
    super.key,
    required this.service,
    required this.setup,
  });

  final WashOfferService service;
  final OfferSetup setup;

  @override
  State<WashAutomationsScreen> createState() => _WashAutomationsScreenState();
}

class _WashAutomationsScreenState extends State<WashAutomationsScreen> {
  late final Map<String, OfferAutomation> _autos = Map.of(
    widget.setup.automations,
  );
  bool _saving = false;

  static const _icons = {
    'renewal': (Icons.autorenew_rounded, WashUi.neon),
    'winback': (Icons.favorite_border_rounded, Color(0xFFFBBF24)),
    'inactive': (Icons.schedule_rounded, Color(0xFF60A5FA)),
  };

  Future<void> _save() async {
    final max = widget.setup.permissions.maxDiscountPercent;
    for (final a in _autos.values) {
      if (a.enabled &&
          a.type == 'discount' &&
          a.discountKind == 'percent' &&
          a.discountValue > max) {
        WashUi.snack(
          context,
          'washOffers.percentRange'.tr(namedArgs: {'max': '$max'}),
          error: true,
        );
        return;
      }
    }
    setState(() => _saving = true);
    try {
      await widget.service.saveAutomations(_autos);
      if (!mounted) return;
      WashUi.snack(context, 'washOffers.autoSaved'.tr());
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(
        context,
        (e.message.isEmpty ? 'washOffers.saveError'.tr() : e.message),
        error: true,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      WashUi.snack(context, 'washOffers.saveError'.tr(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('washOffers.autoTitle'.tr()),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(
            'washOffers.autoIntro'.tr(),
            style: const TextStyle(color: Color(0xFFC9C9D1), height: 1.6),
          ),
          const SizedBox(height: 14),
          for (final kind in OfferAutomation.kinds) ...[
            _AutomationCard(
              kind: kind,
              icon: _icons[kind]!.$1,
              color: _icons[kind]!.$2,
              value: _autos[kind]!,
              onChanged: (a) => setState(() => _autos[kind] = a),
            ),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF60A5FA).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF60A5FA).withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              'washOffers.autoNote'.tr(),
              style: const TextStyle(
                color: Color(0xFFC9C9D1),
                fontSize: 12,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: WashSaveBar(
        label: 'washOffers.autoSave'.tr(),
        saving: _saving,
        onPressed: _save,
      ),
    );
  }
}

class _AutomationCard extends StatelessWidget {
  const _AutomationCard({
    required this.kind,
    required this.icon,
    required this.color,
    required this.value,
    required this.onChanged,
  });

  final String kind;
  final IconData icon;
  final Color color;
  final OfferAutomation value;
  final ValueChanged<OfferAutomation> onChanged;

  @override
  Widget build(BuildContext context) {
    final a = value;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WashUi.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: a.enabled
              ? WashUi.neon.withValues(alpha: 0.35)
              : Colors.transparent,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'washOffers.auto.$kind'.tr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'washOffers.auto.${kind}Hint'.tr(),
                      style: const TextStyle(color: WashUi.dim, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Switch(
                value: a.enabled,
                activeThumbColor: Colors.black,
                activeTrackColor: WashUi.neon,
                onChanged: (v) => onChanged(a.copyWith(enabled: v)),
              ),
            ],
          ),
          if (a.enabled) ...[
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'bonus',
                  label: Text('washOffers.typeBonus'.tr()),
                ),
                ButtonSegment(
                  value: 'discount',
                  label: Text('washOffers.typeDiscount'.tr()),
                ),
              ],
              selected: {a.type},
              onSelectionChanged: (s) => onChanged(a.copyWith(type: s.first)),
              style: _segmentStyle(),
            ),
            const SizedBox(height: 10),
            if (a.type == 'bonus')
              _Stepper(
                label: 'washOffers.bonusField'.tr(),
                value: a.bonusWashes,
                min: 1,
                max: 10,
                onChanged: (v) => onChanged(a.copyWith(bonusWashes: v)),
              )
            else
              _Stepper(
                label: 'washOffers.percentField'.tr(),
                value: a.discountValue.round(),
                min: 5,
                max: 90,
                onChanged: (v) => onChanged(
                  a.copyWith(discountKind: 'percent', discountValue: v / 1),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final d in _validityDays)
                  _Chip(
                    label: 'washOffers.days'.tr(namedArgs: {'n': '$d'}),
                    selected: a.validityDays == d,
                    onTap: () => onChanged(a.copyWith(validityDays: d)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
