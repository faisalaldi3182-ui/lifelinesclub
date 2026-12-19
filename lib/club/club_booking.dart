import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api/api_client.dart';
import '../models/car_wash_models.dart';
import '../services/wash_discovery_service.dart';
import '../widgets/guest_gate.dart';
import 'club_data.dart';
import 'club_theme.dart';
import 'club_widgets.dart';

/// موعد العميل عند مركز.
class ClubAppointment {
  ClubAppointment(this.raw);

  final Map<String, dynamic> raw;

  String get id => '${raw['id']}';
  String get washName => '${raw['wash_name'] ?? ''}';
  String get washLogoUrl => '${raw['wash_logo_url'] ?? ''}';
  String get washPhone => '${raw['wash_phone'] ?? ''}';
  String get branchName => '${raw['branch_name'] ?? ''}';
  String get service => '${raw['service'] ?? ''}';
  String get status => '${raw['status']}';
  String get cancelReason => '${raw['cancel_reason'] ?? ''}';
  DateTime? get startsAt => apiDate(raw['starts_at']);
  double? get latitude => double.tryParse('${raw['latitude']}');
  double? get longitude => double.tryParse('${raw['longitude']}');

  bool isUpcoming(DateTime now) => (status == 'pending' || status == 'confirmed') && (startsAt?.isAfter(now) ?? false);
}

class AppointmentService {
  const AppointmentService();

  /// المواعيد الفاضية ليوم: (وقت البداية، فاضي؟).
  Future<List<(DateTime, bool)>> slots(String washId, String branchId, DateTime day) async {
    final json = await Api.get(
      '/v1/catalog/centers/${Uri.encodeComponent(washId)}/slots',
      query: {'branch': branchId, 'date': DateFormat('yyyy-MM-dd', 'en').format(day)},
    );
    return [
      for (final s in listOf(json, 'slots'))
        if (apiDate(s['startsAt']) case final d?) (d, ((s['free'] as num?) ?? 0) > 0),
    ];
  }

  Future<void> book({
    required String washId,
    required String branchId,
    required DateTime startsAt,
    String service = '',
    String vehicle = '',
    String note = '',
  }) => Api.post('/v1/me/appointments', {
    'washId': washId,
    'branchId': branchId,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'service': service,
    'vehicle': vehicle,
    'note': note,
  });

  Stream<List<ClubAppointment>> watchMine() => liveQuery(() async {
    final json = await Api.get('/v1/me/appointments');
    return [for (final a in listOf(json, 'appointments')) ClubAppointment(a)];
  }, every: const Duration(minutes: 1));

  Future<void> cancel(String id) => Api.post('/v1/me/appointments/${Uri.encodeComponent(id)}/cancel');
}

/// اليوم بتوقيت الرياض (مواعيد المركز كلها بتوقيته).
DateTime riyadhToday() {
  final n = DateTime.now().toUtc().add(const Duration(hours: 3));
  return DateTime(n.year, n.month, n.day);
}

/// وقت الموعد بتوقيت الرياض مهما كان توقيت الجهاز.
DateTime riyadhTime(DateTime d) {
  final u = d.toUtc().add(const Duration(hours: 3));
  return DateTime(u.year, u.month, u.day, u.hour, u.minute);
}

/// حجز موعد في فرع: اليوم ← الوقت ← تأكيد.
class ClubBookingScreen extends StatefulWidget {
  const ClubBookingScreen({
    super.key,
    required this.wash,
    required this.branch,
    this.service = const AppointmentService(),
  });

  final NearbyWash wash;
  final WashBranch branch;
  final AppointmentService service;

  @override
  State<ClubBookingScreen> createState() => _ClubBookingScreenState();
}

class _ClubBookingScreenState extends State<ClubBookingScreen> {
  late DateTime _day = riyadhToday();
  DateTime? _slot;
  String? _what;
  final _note = TextEditingController();
  bool _saving = false;
  late Future<List<(DateTime, bool)>> _slots = _load();

  Future<List<(DateTime, bool)>> _load() => widget.service.slots(widget.wash.wash.id, widget.branch.id, _day);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _pickDay(DateTime d) => setState(() {
    _day = d;
    _slot = null;
    _slots = _load();
  });

  Future<void> _book() async {
    if (ClubScope.read(context).isGuest && !ensureSignedIn(context)) return;
    final slot = _slot;
    if (slot == null) return;
    final car = ClubScope.read(context).primaryVehicle;
    setState(() => _saving = true);
    try {
      await widget.service.book(
        washId: widget.wash.wash.id,
        branchId: widget.branch.id,
        startsAt: slot,
        service: _what ?? '',
        vehicle: [car?.plate ?? ''].where((s) => s.isNotEmpty).join(' '),
        note: _note.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('club.bookingSent'.tr())));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      // الموعد ممكن يكون انحجز: نحدّث القايمة
      setState(() {
        _slot = null;
        _slots = _load();
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final today = riyadhToday();
    final names = {for (final i in widget.wash.items) i.name(lang)}.take(12).toList();
    return ClubInkScaffold(
      top: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        child: Row(
          children: [
            const ClubBackButton(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('club.bookTitle'.tr(), style: ClubText.h1.copyWith(color: Colors.white, fontSize: 22)),
                  Text(
                    '${widget.wash.wash.name} — ${widget.branch.name}',
                    style: ClubText.small.copyWith(color: Club.onInkDim, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          Text('club.bookDay'.tr(), style: ClubText.bodyBold),
          const SizedBox(height: 8),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 14,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final d = DateTime(today.year, today.month, today.day + i);
                final on = d == _day;
                return InkWell(
                  onTap: () => _pickDay(d),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? Club.strong : Club.bg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat.E(lang).format(d),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ClubText.small.copyWith(fontSize: 11, color: on ? Club.onStrong : Club.muted),
                        ),
                        Text(
                          DateFormat.MMMd(lang).format(d),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ClubText.bodyBold.copyWith(fontSize: 12, color: on ? Club.onStrong : Club.text),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
          Text('club.bookTime'.tr(), style: ClubText.bodyBold),
          const SizedBox(height: 8),
          FutureBuilder<List<(DateTime, bool)>>(
            future: _slots,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) return Text('${snap.error}', style: ClubText.small.copyWith(color: Club.danger));
              final slots = snap.data ?? const [];
              if (slots.isEmpty) return Text('club.bookNoSlots'.tr(), style: ClubText.small);
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (t, free) in slots)
                    ChoiceChip(
                      label: Text(DateFormat.jm(lang).format(riyadhTime(t))),
                      selected: _slot == t,
                      onSelected: free ? (_) => setState(() => _slot = t) : null,
                    ),
                ],
              );
            },
          ),
          if (names.isNotEmpty) ...[
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _what,
              decoration: InputDecoration(labelText: 'club.bookService'.tr()),
              items: [
                for (final n in names)
                  DropdownMenuItem(
                    value: n,
                    child: Text(n, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => _what = v,
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLength: 300,
            decoration: InputDecoration(labelText: 'club.bookNote'.tr()),
          ),
          Text('club.bookHint'.tr(), style: ClubText.small.copyWith(height: 1.6)),
        ],
      ),
      bottom: ClubPrimaryButton(
        label: 'club.bookConfirm'.tr(),
        loading: _saving,
        onPressed: _slot == null ? null : _book,
      ),
    );
  }
}

/// مواعيدي: القادمة ثم السابقة.
class ClubAppointmentsScreen extends StatefulWidget {
  const ClubAppointmentsScreen({super.key, this.service = const AppointmentService()});

  final AppointmentService service;

  @override
  State<ClubAppointmentsScreen> createState() => _ClubAppointmentsScreenState();
}

class _ClubAppointmentsScreenState extends State<ClubAppointmentsScreen> {
  late final _stream = widget.service.watchMine();

  @override
  Widget build(BuildContext context) {
    return ClubInkScaffold(
      top: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        child: Row(
          children: [
            const ClubBackButton(),
            const SizedBox(width: 12),
            Text('club.appointments'.tr(), style: ClubText.h1.copyWith(color: Colors.white, fontSize: 22)),
          ],
        ),
      ),
      body: StreamBuilder<List<ClubAppointment>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError && !snap.hasData) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final now = DateTime.now();
          final all = snap.data!;
          final list = [
            ...all.where((a) => a.isUpcoming(now)).toList().reversed,
            ...all.where((a) => !a.isUpcoming(now)),
          ];
          if (list.isEmpty) {
            return ClubEmpty(
              icon: Icons.event_outlined,
              title: 'club.noAppointments'.tr(),
              body: 'club.noAppointmentsBody'.tr(),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 20),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) =>
                ClubAppointmentCard(appointment: list[i], service: widget.service, border: true),
          );
        },
      ),
    );
  }
}

/// يتأكد من العميل وبعدها يلغي الموعد.
Future<void> clubCancelAppointment(BuildContext context, AppointmentService service, ClubAppointment a) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('club.apptCancelTitle'.tr()),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text('club.apptKeep'.tr())),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text('club.apptCancel'.tr())),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await service.cancel(a.id);
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
  }
}

(String, Color, Color) clubAppointmentLook(ClubAppointment a) => switch (a.status) {
  'confirmed' => ('club.apptConfirmed'.tr(), Club.okBg, Club.okText),
  'completed' => ('club.apptCompleted'.tr(), Club.surfaceAlt, Club.text),
  'cancelled' => ('club.apptCancelled'.tr(), Club.dangerBg, Club.danger),
  'no_show' => ('club.apptNoShow'.tr(), Club.dangerBg, Club.danger),
  _ => ('club.apptPending'.tr(), Club.warnBg, Club.warnText),
};

/// كارت موعد: الخدمة والوقت، خطواته، والاتجاهات والإلغاء للقادم.
class ClubAppointmentCard extends StatelessWidget {
  const ClubAppointmentCard({
    super.key,
    required this.appointment,
    this.service = const AppointmentService(),
    this.border = false,
  });

  final ClubAppointment appointment;
  final AppointmentService service;

  /// فوق سطح أبيض لازم حد يفصل الكارت.
  final bool border;

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final a = appointment;
    final (label, bg, fg) = clubAppointmentLook(a);
    final at = a.startsAt == null ? null : riyadhTime(a.startsAt!);
    final upcoming = a.isUpcoming(DateTime.now());
    final lat = a.latitude, lng = a.longitude;
    return ClubCard(
      border: border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClubLogo(name: a.washName, url: a.washLogoUrl, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.washName, style: ClubText.bodyBold.copyWith(fontSize: 15)),
                    if (at != null)
                      Text(
                        (at.year == DateTime.now().year ? DateFormat.MMMEd(lang) : DateFormat.yMMMEd(lang))
                            .add_jm()
                            .format(at),
                        style: ClubText.body.copyWith(fontSize: 13),
                      ),
                    if (a.service.isNotEmpty || a.branchName.isNotEmpty)
                      Text(
                        [a.service, a.branchName].where((s) => s.isNotEmpty).join(' • '),
                        style: ClubText.small.copyWith(fontSize: 13),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ClubPill(label, background: bg, color: fg),
            ],
          ),
          if (a.status == 'cancelled' && a.cancelReason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(a.cancelReason, style: ClubText.small.copyWith(color: Club.danger)),
          ],
          if (upcoming) ...[
            const SizedBox(height: 14),
            ClubSteps(
              icons: const [Icons.check_rounded, Icons.storefront_rounded, Icons.auto_awesome_rounded],
              labels: ['club.apptStepSent'.tr(), 'club.apptStepConfirmed'.tr(), 'club.apptStepDone'.tr()],
              done: a.status == 'confirmed' ? 1 : 0,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (lat != null && lng != null) ...[
                  Expanded(
                    child: ClubSmallButton(
                      label: 'club.directions'.tr(),
                      icon: Icons.near_me_outlined,
                      onPressed: () => launchUrl(
                        Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: ClubOutlineButton(
                    height: 46,
                    label: 'club.apptCancel'.tr(),
                    onPressed: () => clubCancelAppointment(context, service, a),
                  ),
                ),
                if (a.washPhone.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  ClubCircleButton(
                    icon: Icons.call_outlined,
                    tooltip: 'club.call'.tr(),
                    background: Club.surfaceAlt,
                    onTap: () => launchUrl(Uri(scheme: 'tel', path: a.washPhone)),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
