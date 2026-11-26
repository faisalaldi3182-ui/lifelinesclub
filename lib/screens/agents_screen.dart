import '../core/api/api_client.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/home_layout.dart';
import '../models/agent_model.dart';
import '../widgets/load_error_view.dart';
import '../core/contact_info.dart';

// ==========================================
// الثوابت والألوان (Constants & Colors)
// ==========================================
const LatLng _defaultMapCenter = LatLng(24.7136, 46.6753);

class _AgentColors {
  static const Color bgColor = Color(0xFF0A0710);
  static const Color cardColor = Color(0xFF1A1A24);
  static const Color neonColor = Color(0xFFCFF700);
  static const Color textGrey = Color(0xFF9E9CA7);
  static const Color whatsappColor = Color(0xFF25D366);
}

// ==========================================
// الشاشة الرئيسية
// ==========================================
class AgentsScreen extends StatefulWidget {
  /// `true` عند عرضها كتبويب داخل الشاشة الرئيسية: بدون AppBar خاص، ويبدأ
  /// المحتوى أسفل الهيدر الرئيسي. `false` كصفحة مستقلة (من شاشة حسابي) مع
  /// AppBar وزر رجوع.
  final bool isHomeTab;

  const AgentsScreen({super.key, this.isHomeTab = false});

  @override
  State<AgentsScreen> createState() => _AgentsScreenState();
}

class _AgentsScreenState extends State<AgentsScreen> {
  bool _isMapView = true;
  String _selectedType = 'all';
  String _selectedCity = 'all';
  bool _hasFitBounds = false;
  Position? _userPosition;

  final MapController _mapController = MapController();
  static const Distance _distanceCalculator = Distance();

  final Stream<List<AgentModel>> _agentsStream =
      watchDocs('/v1/agents', 'items', every: const Duration(minutes: 5)).map(
        (docs) => docs
            .where((d) => d.data()?['is_active'] != false)
            .map(AgentModel.fromFirestore)
            .toList(),
      );

  @override
  void initState() {
    super.initState();
    _fetchUserPosition();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  // ==========================================
  // منطق الموقع والمسافات (Location Logic)
  // ==========================================
  Future<void> _fetchUserPosition() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
        ),
      );
      if (mounted) setState(() => _userPosition = position);
    } catch (_) {}
  }

  double? _distanceToAgent(AgentModel agent) {
    if (_userPosition == null) return null;
    return _distanceCalculator.as(
      LengthUnit.Kilometer,
      LatLng(_userPosition!.latitude, _userPosition!.longitude),
      LatLng(agent.latitude, agent.longitude),
    );
  }

  String _formatDistance(double km) {
    final String formatted = km < 10
        ? km.toStringAsFixed(1)
        : km.round().toString();
    return 'agents.distanceAway'.tr(namedArgs: {'distance': formatted});
  }

  List<AgentModel> _sortByDistance(List<AgentModel> agents) {
    if (_userPosition == null) return agents;
    final List<AgentModel> sorted = List.of(agents);
    sorted.sort(
      (a, b) => (_distanceToAgent(a) ?? double.infinity).compareTo(
        _distanceToAgent(b) ?? double.infinity,
      ),
    );
    return sorted;
  }

  // ==========================================
  // منطق التفاعل (Action Handlers)
  // ==========================================
  Future<void> _callAgent(String phone) async {
    await _tryLaunch(Uri(scheme: 'tel', path: phone));
  }

  Future<void> _whatsappAgent(String phone) async {
    final String normalized = _normalizePhoneForWhatsApp(phone);
    if (normalized.isEmpty) return;
    await _tryLaunch(
      Uri.parse('https://wa.me/$normalized'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _openDirections(AgentModel agent) async {
    final String? mapsLink = agent.mapsLink;
    final Uri uri = (mapsLink != null && mapsLink.isNotEmpty)
        ? Uri.parse(mapsLink)
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${agent.latitude},${agent.longitude}',
          );
    await _tryLaunch(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _shareAgent(AgentModel agent, String languageCode) async {
    final String directionsLink =
        (agent.mapsLink != null && agent.mapsLink!.isNotEmpty)
        ? agent.mapsLink!
        : 'https://www.google.com/maps/search/?api=1&query=${agent.latitude},${agent.longitude}';

    final String text = 'agents.shareText'.tr(
      namedArgs: {'name': agent.name(languageCode), 'link': directionsLink},
    );

    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {}
  }

  Future<void> _openPartnerWhatsApp() async {
    // طلب الانضمام كشريك/موزّع = تواصل تجاري (المبيعات)
    final Uri uri = LifelinesWhatsapp.sales.uri(
      message: 'agents.partnerCtaMessage'.tr(),
    );
    await _tryLaunch(uri, mode: LaunchMode.externalApplication);
  }

  String _normalizePhoneForWhatsApp(String phone) {
    final String digitsOnly = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return '';
    if (digitsOnly.startsWith('00')) return digitsOnly.substring(2);
    if (digitsOnly.startsWith('0')) return '966${digitsOnly.substring(1)}';
    return digitsOnly;
  }

  Future<void> _tryLaunch(
    Uri uri, {
    LaunchMode mode = LaunchMode.platformDefault,
  }) async {
    try {
      await launchUrl(uri, mode: mode);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('agents.actionError'.tr()),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _openAgentSheet(AgentModel agent) {
    final String languageCode = context.locale.languageCode;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => _AgentBottomSheet(
        agent: agent,
        languageCode: languageCode,
        typeLabel: _typeLabel(agent.type),
        typeColor: _typeColor(agent.type),
        distanceKm: _distanceToAgent(agent),
        formatDistance: _formatDistance,
        onCall: () => _callAgent(agent.phone),
        onWhatsapp: () => _whatsappAgent(agent.phone),
        onDirections: () => _openDirections(agent),
        onShare: () => _shareAgent(agent, languageCode),
      ),
    );
  }

  // ==========================================
  // فلاتر ومساعدات التصميم (Helpers)
  // ==========================================
  String _typeLabel(String type) {
    switch (type) {
      case AgentType.distributor:
        return 'agents.typeDistributor'.tr();
      case AgentType.pos:
        return 'agents.typePos'.tr();
      case AgentType.agent:
        return 'agents.typeAgent'.tr();
      default:
        return 'agents.typeAll'.tr();
    }
  }

  Color _typeColor(String type) {
    switch (type) {
      case AgentType.distributor:
        return const Color(0xFF6C22A6);
      case AgentType.pos:
        return const Color(0xFF2E9BF0);
      default:
        return _AgentColors.neonColor;
    }
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case AgentType.distributor:
        return Icons.warehouse_rounded;
      case AgentType.pos:
        return Icons.storefront_rounded;
      default:
        return Icons.verified_rounded;
    }
  }

  List<AgentModel> _applyFilters(List<AgentModel> agents) {
    return agents.where((agent) {
      final matchesType = _selectedType == 'all' || agent.type == _selectedType;
      final matchesCity = _selectedCity == 'all' || agent.city == _selectedCity;
      return matchesType && matchesCity;
    }).toList();
  }

  void _fitMapToAgents(List<AgentModel> agents) {
    if (agents.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (agents.length == 1) {
        _mapController.move(
          LatLng(agents.first.latitude, agents.first.longitude),
          13,
        );
        return;
      }
      final bounds = LatLngBounds.fromPoints(
        agents.map((a) => LatLng(a.latitude, a.longitude)).toList(),
      );
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
      );
    });
  }

  // ==========================================
  // بناء واجهة المستخدم (Build Methods)
  // ==========================================
  @override
  Widget build(BuildContext context) {
    final String languageCode = context.locale.languageCode;

    return Scaffold(
      backgroundColor: _AgentColors.bgColor,
      // كتبويب في الرئيسية: الهيدر الرئيسي يحل محل الـ AppBar
      appBar: widget.isHomeTab
          ? null
          : AppBar(
              backgroundColor: _AgentColors.bgColor,
              elevation: 0,
              centerTitle: true,
              iconTheme: const IconThemeData(color: _AgentColors.neonColor),
              title: Text(
                'agents.title'.tr(),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: Colors.white,
                ),
              ),
            ),
      body: StreamBuilder<List<AgentModel>>(
        stream: _agentsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return LoadErrorView(error: snapshot.error);
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _AgentColors.neonColor),
            );
          }

          final List<AgentModel> allAgents = snapshot.data ?? const [];
          if (allAgents.isEmpty) return _buildEmptyState();

          final List<String> cities =
              allAgents
                  .map((a) => a.city)
                  .where((c) => c.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();
          if (!cities.contains(_selectedCity)) _selectedCity = 'all';

          final List<AgentModel> filtered = _sortByDistance(
            _applyFilters(allAgents),
          );

          return Column(
            children: [
              _buildViewToggle(),
              _buildTypeFilterRow(),
              if (cities.isNotEmpty) _buildCityFilterRow(cities),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? _buildEmptyState()
                    : _isMapView
                    ? _buildMapView(filtered)
                    : _buildListView(filtered, languageCode),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildViewToggle() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        widget.isHomeTab ? homeTabContentTop(context) : 14,
        20,
        10,
      ),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Expanded(
              child: _buildToggleButton(
                true,
                Icons.map_rounded,
                'agents.mapView'.tr(),
              ),
            ),
            Expanded(
              child: _buildToggleButton(
                false,
                Icons.view_list_rounded,
                'agents.listView'.tr(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton(bool isMap, IconData icon, String label) {
    final bool isSelected = _isMapView == isMap;
    return GestureDetector(
      onTap: () => setState(() => _isMapView = isMap),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _AgentColors.neonColor : Colors.transparent,
          borderRadius: BorderRadius.circular(26),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.black : _AgentColors.textGrey,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : _AgentColors.textGrey,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeFilterRow() {
    const types = [
      'all',
      AgentType.agent,
      AgentType.distributor,
      AgentType.pos,
    ];
    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: types.length,
        itemBuilder: (context, index) {
          final type = types[index];
          final isSelected = type == _selectedType;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: GestureDetector(
              onTap: () => setState(() => _selectedType = type),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected
                      ? _AgentColors.neonColor
                      : Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: isSelected
                        ? _AgentColors.neonColor
                        : Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Text(
                  _typeLabel(type),
                  style: TextStyle(
                    color: isSelected ? Colors.black : _AgentColors.textGrey,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCityFilterRow(List<String> cities) {
    final List<String> options = ['all', ...cities];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 36,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: options.length,
          itemBuilder: (context, index) {
            final city = options[index];
            final isSelected = city == _selectedCity;
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: GestureDetector(
                onTap: () => setState(() => _selectedCity = city),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? _AgentColors.neonColor
                          : Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: isSelected
                            ? _AgentColors.neonColor
                            : _AgentColors.textGrey,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        city == 'all' ? 'agents.allCities'.tr() : city,
                        style: TextStyle(
                          color: isSelected
                              ? _AgentColors.neonColor
                              : _AgentColors.textGrey,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMapView(List<AgentModel> agents) {
    if (!_hasFitBounds) {
      _hasFitBounds = true;
      _fitMapToAgents(agents);
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: agents.isEmpty
            ? _defaultMapCenter
            : LatLng(agents.first.latitude, agents.first.longitude),
        initialZoom: 6,
      ),
      children: [
        ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            -0.2126,
            -0.7152,
            -0.0722,
            0,
            255,
            -0.2126,
            -0.7152,
            -0.0722,
            0,
            255,
            -0.2126,
            -0.7152,
            -0.0722,
            0,
            255,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.lifelinesclub.app',
          ),
        ),
        MarkerLayer(
          markers: [
            for (final agent in agents)
              Marker(
                point: LatLng(agent.latitude, agent.longitude),
                width: 46,
                height: 46,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => _openAgentSheet(agent),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _typeColor(agent.type),
                      boxShadow: [
                        BoxShadow(
                          color: _typeColor(agent.type).withValues(alpha: 0.6),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      _typeIcon(agent.type),
                      color: Colors.black,
                      size: 18,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SimpleAttributionWidget(
          source: Text('OpenStreetMap contributors'),
        ),
      ],
    );
  }

  Widget _buildListView(List<AgentModel> agents, String languageCode) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _buildAgentCard(agents[index], languageCode),
              childCount: agents.length,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            // تم زيادة المسافة السفلية هنا لتكون 100 لتجنب التغطية بالمنيو العائم
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
            child: _PartnerCtaBanner(onTap: _openPartnerWhatsApp),
          ),
        ),
      ],
    );
  }

  Widget _buildAgentCard(AgentModel agent, String languageCode) {
    final Color typeColor = _typeColor(agent.type);
    final String? workingHours = agent.workingHours(languageCode);
    final double? distanceKm = _distanceToAgent(agent);
    final List<String> tags = agent.servicesTags(languageCode);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AgentAvatar(
                logoUrl: agent.logoUrl,
                name: agent.name(languageCode),
                color: typeColor,
                size: 50,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      agent.name(languageCode),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // دمج نوع الوكيل والمسافة في سطر واحد منظم
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: typeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _typeLabel(agent.type),
                            style: TextStyle(
                              color: typeColor,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (distanceKm != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.route_rounded,
                                  size: 12,
                                  color: _AgentColors.neonColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatDistance(distanceKm),
                                  style: const TextStyle(
                                    color: _AgentColors.neonColor,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 15,
                color: _AgentColors.textGrey,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  agent.address(languageCode),
                  style: const TextStyle(
                    color: _AgentColors.textGrey,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (workingHours != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 15,
                  color: _AgentColors.neonColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    workingHours,
                    style: const TextStyle(
                      color: _AgentColors.textGrey,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ServicesTagsRow(tags: tags),
          ],
          const SizedBox(height: 16),
          _AgentQuickActionsRow(
            onCall: () => _callAgent(agent.phone),
            onWhatsapp: () => _whatsappAgent(agent.phone),
            onDirections: () => _openDirections(agent),
            onShare: () => _shareAgent(agent, languageCode),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.storefront_outlined,
              size: 60,
              color: _AgentColors.textGrey,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'agents.emptyTitle'.tr(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'agents.emptySubtitle'.tr(),
            style: const TextStyle(color: _AgentColors.textGrey, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// الويدجتس المساعدة (Helper Widgets)
// ==========================================

class _AgentBottomSheet extends StatelessWidget {
  const _AgentBottomSheet({
    required this.agent,
    required this.languageCode,
    required this.typeLabel,
    required this.typeColor,
    required this.distanceKm,
    required this.formatDistance,
    required this.onCall,
    required this.onWhatsapp,
    required this.onDirections,
    required this.onShare,
  });

  final AgentModel agent;
  final String languageCode;
  final String typeLabel;
  final Color typeColor;
  final double? distanceKm;
  final String Function(double km) formatDistance;
  final VoidCallback onCall;
  final VoidCallback onWhatsapp;
  final VoidCallback onDirections;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _AgentColors.cardColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: typeColor.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(
              color: typeColor.withValues(alpha: 0.15),
              blurRadius: 30,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                _AgentAvatar(
                  logoUrl: agent.logoUrl,
                  name: agent.name(languageCode),
                  color: typeColor,
                  size: 52,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        agent.name(languageCode),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              typeLabel,
                              style: TextStyle(
                                color: typeColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (distanceKm != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.route_rounded,
                                    size: 12,
                                    color: _AgentColors.neonColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    formatDistance(distanceKm!),
                                    style: const TextStyle(
                                      color: _AgentColors.neonColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: _AgentColors.textGrey,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    agent.address(languageCode),
                    style: const TextStyle(
                      color: _AgentColors.textGrey,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            if (agent.workingHours(languageCode) != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.access_time_rounded,
                    size: 15,
                    color: _AgentColors.neonColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      agent.workingHours(languageCode)!,
                      style: const TextStyle(
                        color: _AgentColors.textGrey,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (agent.servicesTags(languageCode).isNotEmpty) ...[
              const SizedBox(height: 12),
              _ServicesTagsRow(tags: agent.servicesTags(languageCode)),
            ],
            const SizedBox(height: 20),
            _AgentQuickActionsRow(
              onCall: onCall,
              onWhatsapp: onWhatsapp,
              onDirections: onDirections,
              onShare: onShare,
            ),
          ],
        ),
      ),
    );
  }
}

class _AgentQuickActionsRow extends StatelessWidget {
  const _AgentQuickActionsRow({
    required this.onCall,
    required this.onWhatsapp,
    required this.onDirections,
    required this.onShare,
  });

  final VoidCallback onCall;
  final VoidCallback onWhatsapp;
  final VoidCallback onDirections;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _QuickActionButton(
            icon: Icons.call_rounded,
            label: 'agents.callAction'.tr(),
            color: _AgentColors.neonColor,
            filled: true,
            onTap: onCall,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.chat_rounded,
            label: 'agents.whatsappAction'.tr(),
            color: _AgentColors.whatsappColor,
            filled: false,
            onTap: onWhatsapp,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.directions_rounded,
            label: 'agents.directionsAction'.tr(),
            color: Colors.white,
            filled: false,
            onTap: onDirections,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.share_rounded,
            label: 'agents.shareAction'.tr(),
            color: Colors.white,
            filled: false,
            onTap: onShare,
          ),
        ),
      ],
    );
  }
}

class _AgentAvatar extends StatelessWidget {
  const _AgentAvatar({
    required this.logoUrl,
    required this.name,
    required this.color,
    required this.size,
  });

  final String? logoUrl;
  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bool hasLogo = logoUrl != null && logoUrl!.isNotEmpty;
    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: color.withValues(alpha: 0.12),
        alignment: Alignment.center,
        child: hasLogo
            ? Image.network(
                logoUrl!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => _buildFallback(),
              )
            : _buildFallback(),
      ),
    );
  }

  Widget _buildFallback() {
    final String initial = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return Text(
      initial,
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.w900,
        fontSize: size * 0.4,
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: filled
              ? null
              : Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: filled ? Colors.black : color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: filled ? Colors.black : color,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServicesTagsRow extends StatelessWidget {
  const _ServicesTagsRow({required this.tags});
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in tags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _AgentColors.neonColor.withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              tag,
              style: const TextStyle(
                color: _AgentColors.neonColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _PartnerCtaBanner extends StatelessWidget {
  const _PartnerCtaBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _AgentColors.neonColor.withValues(alpha: 0.16),
              const Color(0xFF6C22A6).withValues(alpha: 0.16),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _AgentColors.neonColor.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _AgentColors.neonColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.handshake_rounded,
                color: _AgentColors.neonColor,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'agents.partnerCtaTitle'.tr(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'agents.partnerCtaSubtitle'.tr(),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              context.locale.languageCode == 'ar'
                  ? Icons.arrow_back_ios_new_rounded
                  : Icons.arrow_forward_ios_rounded,
              color: _AgentColors.neonColor,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}
