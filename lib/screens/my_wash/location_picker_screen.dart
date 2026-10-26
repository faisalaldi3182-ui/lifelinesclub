import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'wash_ui.dart';

/// اختيار موقع على الخريطة: الدبوس ثابت في النص، والمستخدم يحرّك الخريطة
/// تحته. يرجّع [LatLng] أو `null` لو رجع من غير تأكيد.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key, this.initial});

  final LatLng? initial;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  // الرياض كنقطة بداية لو مفيش موقع سابق ولا صلاحية موقع
  static const _fallback = LatLng(24.7136, 46.6753);

  final _mapController = MapController();
  late LatLng _center = widget.initial ?? _fallback;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    if (widget.initial == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goToMyLocation());
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _goToMyLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('location service off');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('location permission denied');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      final here = LatLng(position.latitude, position.longitude);
      _mapController.move(here, 17);
      setState(() => _center = here);
    } catch (_) {
      if (mounted) {
        WashUi.snack(context, 'carWash.location.unavailable'.tr(), error: true);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WashUi.bg,
      appBar: WashUi.appBar('carWash.location.title'.tr()),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: widget.initial == null ? 12 : 17,
              onPositionChanged: (camera, _) => _center = camera.center,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.lifelinesclub.app',
              ),
            ],
          ),
          // الدبوس في نص الخريطة — طرفه السفلي هو النقطة المختارة
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 44),
                child: Icon(Icons.location_on, color: WashUi.neon, size: 48),
              ),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WashUi.card.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'carWash.location.hint'.tr(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ),
          PositionedDirectional(
            end: 16,
            bottom: 110,
            child: FloatingActionButton(
              heroTag: 'my-location',
              backgroundColor: WashUi.card,
              foregroundColor: WashUi.neon,
              onPressed: _locating ? null : _goToMyLocation,
              child: _locating
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: ElevatedButton.icon(
            style: WashUi.primaryButton(),
            onPressed: () => Navigator.of(context).pop(_center),
            icon: const Icon(Icons.check_rounded),
            label: Text('carWash.location.confirm'.tr()),
          ),
        ),
      ),
    );
  }
}
