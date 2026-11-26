import 'package:flutter/material.dart';

import '../../services/customer_profile_service.dart';
import '../my_wash/wash_ui.dart';

/// صورة العميل، وإلا أول حرف من اسمه (إطار نيون). الصورة ملف خاص، فبتتعرض
/// برابط موقّع مؤقت (بيتجاب مرة لكل رابط).
class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    required this.photoUrl,
    this.radius = 32,
  });

  final String name;
  final String photoUrl;
  final double radius;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  static final Map<String, Future<String>> _signed = {};

  Future<String>? _url;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(ProfileAvatar old) {
    super.didUpdateWidget(old);
    if (old.photoUrl != widget.photoUrl) _resolve();
  }

  void _resolve() {
    final url = widget.photoUrl;
    _url = url.isEmpty
        ? null
        : _signed.putIfAbsent(url, () => CustomerProfileService.signedPhotoUrl(url).catchError((Object _) {
            _signed.remove(url);
            return '';
          }));
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius;
    final initial = widget.name.trim().isEmpty
        ? 'L'
        : widget.name.trim().characters.first.toUpperCase();
    return FutureBuilder<String>(
      future: _url,
      builder: (context, snap) {
        final url = snap.data ?? '';
        return Container(
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: WashUi.neon,
          ),
          child: CircleAvatar(
            radius: radius,
            backgroundColor: Colors.white,
            foregroundImage: url.isEmpty ? null : NetworkImage(url),
            child: Text(
              initial,
              style: TextStyle(
                color: Colors.black,
                fontSize: radius * 0.75,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      },
    );
  }
}
