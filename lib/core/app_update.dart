import 'dart:io' show Platform;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../club/club_theme.dart';
import '../club/club_widgets.dart';
import 'api/api_client.dart';

/// نتيجة فحص النسخة على شاشة البداية.
enum UpdateNeed { none, optional, forced }

/// إعداد `settings/app_update` اللي بيرجع من `/v1/app/config`.
class AppUpdateConfig {
  const AppUpdateConfig({
    this.minBuild = 0,
    this.latestBuild = 0,
    this.androidUrl = '',
    this.iosUrl = '',
    this.messageAr = '',
    this.messageEn = '',
  });

  factory AppUpdateConfig.fromJson(Map<String, dynamic> j) {
    int n(Object? v) => v is num && v > 0 ? v.toInt() : 0;
    return AppUpdateConfig(
      minBuild: n(j['min_build']),
      latestBuild: n(j['latest_build']),
      androidUrl: '${j['android_url'] ?? ''}',
      iosUrl: '${j['ios_url'] ?? ''}',
      messageAr: '${j['message_ar'] ?? ''}',
      messageEn: '${j['message_en'] ?? ''}',
    );
  }

  final int minBuild;
  final int latestBuild;
  final String androidUrl;
  final String iosUrl;
  final String messageAr;
  final String messageEn;

  UpdateNeed needFor(int build) {
    if (build <= 0) return UpdateNeed.none; // ما قدرنا نعرف النسخة: ما نقفلش على حد غلط
    if (minBuild > 0 && build < minBuild) return UpdateNeed.forced;
    if (latestBuild > 0 && build < latestBuild) return UpdateNeed.optional;
    return UpdateNeed.none;
  }

  String storeUrl({required bool ios}) => ios ? iosUrl : androidUrl;

  String message(String lang) => lang == 'ar' ? messageAr : messageEn;
}

abstract final class AppUpdate {
  static const _cacheKey = 'app_update_min_build';
  static const _skipKey = 'app_update_skipped_build';

  /// يفحص النسخة. من غير شبكة بيستخدم آخر "أقل نسخة" محفوظة، عشان
  /// ما يتفتحش التطبيق القديم لمجرد إن النت فاصل.
  static Future<(UpdateNeed, AppUpdateConfig)> check() async {
    if (kIsWeb) return (UpdateNeed.none, const AppUpdateConfig());
    int build = 0;
    try {
      build = int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
    } catch (_) {}
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    try {
      final json = await Api.get('/v1/app/config').timeout(const Duration(seconds: 6));
      final config = AppUpdateConfig.fromJson(json);
      await prefs?.setInt(_cacheKey, config.minBuild);
      var need = config.needFor(build);
      if (need == UpdateNeed.optional && prefs?.getInt(_skipKey) == config.latestBuild) {
        need = UpdateNeed.none; // تخطّاها قبل كده
      }
      return (need, config);
    } catch (e) {
      debugPrint('⚠️ [AppUpdate] $e');
      final cached = AppUpdateConfig(minBuild: prefs?.getInt(_cacheKey) ?? 0);
      return (cached.needFor(build) == UpdateNeed.forced ? UpdateNeed.forced : UpdateNeed.none, cached);
    }
  }

  static Future<void> skip(AppUpdateConfig config) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_skipKey, config.latestBuild);
    } catch (_) {}
  }

  static bool get _ios => !kIsWeb && Platform.isIOS;

  static Future<void> openStore(AppUpdateConfig config) async {
    final url = config.storeUrl(ios: _ios);
    if (url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  /// تنبيه التحديث الاختياري.
  static Future<void> showOptional(BuildContext context, AppUpdateConfig config) {
    final custom = config.message(context.locale.languageCode);
    return showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('appUpdate.optionalTitle'.tr()),
        content: Text(custom.isNotEmpty ? custom : 'appUpdate.optionalBody'.tr()),
        actions: [
          TextButton(
            onPressed: () {
              skip(config);
              Navigator.pop(c);
            },
            child: Text('appUpdate.later'.tr()),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              openStore(config);
            },
            child: Text('appUpdate.update'.tr()),
          ),
        ],
      ),
    );
  }
}

/// شاشة "لازم تحدّث": من غير رجوع ولا طريق للتطبيق.
class ForceUpdateScreen extends StatelessWidget {
  const ForceUpdateScreen({super.key, required this.config});

  final AppUpdateConfig config;

  @override
  Widget build(BuildContext context) {
    final custom = config.message(context.locale.languageCode);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Club.ink,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(color: Club.lime, shape: BoxShape.circle),
                  child: const Icon(Icons.system_update_rounded, size: 48, color: Club.ink),
                ),
                const SizedBox(height: 28),
                Text(
                  'appUpdate.forcedTitle'.tr(),
                  textAlign: TextAlign.center,
                  style: ClubText.h1.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  custom.isNotEmpty ? custom : 'appUpdate.forcedBody'.tr(),
                  textAlign: TextAlign.center,
                  style: ClubText.body.copyWith(color: Colors.white70, height: 1.7),
                ),
                const Spacer(),
                if (config.storeUrl(ios: AppUpdate._ios).isNotEmpty)
                  ClubPrimaryButton(
                    icon: Icons.open_in_new_rounded,
                    label: 'appUpdate.update'.tr(),
                    onPressed: () => AppUpdate.openStore(config),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
