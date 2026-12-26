import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// معلومات آخر إصدار منشور في Supabase.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.downloadUrl,
    this.releaseNotes,
    this.isRequired = false,
  });

  final String version;
  final String downloadUrl;
  final String? releaseNotes;
  final bool isRequired;

  factory AppRelease.fromMap(Map<String, dynamic> map) => AppRelease(
        version: (map['version'] as String? ?? '').trim(),
        downloadUrl: (map['download_url'] as String? ?? '').trim(),
        releaseNotes: (map['release_notes'] as String?)?.trim(),
        isRequired: map['is_required'] == true,
      );
}

/// يجلب أحدث إصدار فعال من Supabase ويقارنه بإصدار التطبيق المثبت.
class AppUpdateService {
  const AppUpdateService();

  Future<({String currentVersion, AppRelease? latest})> checkForUpdate() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final currentVersion = packageInfo.version.trim();

    final rows = await Supabase.instance.client
        .from('app_releases')
        .select('version, download_url, release_notes, is_required')
        .eq('is_active', true)
        .order('published_at', ascending: false)
        .limit(1);

    if (rows.isEmpty) {
      return (currentVersion: currentVersion, latest: null);
    }

    final latest = AppRelease.fromMap(
      Map<String, dynamic>.from(rows.first as Map),
    );
    if (latest.version.isEmpty || latest.downloadUrl.isEmpty) {
      return (currentVersion: currentVersion, latest: null);
    }

    return (
      currentVersion: currentVersion,
      latest: _compareVersions(latest.version, currentVersion) > 0
          ? latest
          : null,
    );
  }

  /// يعرض حوار التحديث عند توفر إصدار أحدث.
  Future<void> showUpdateIfAvailable(BuildContext context) async {
    try {
      final result = await checkForUpdate();
      final latest = result.latest;
      if (!context.mounted || latest == null) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: !latest.isRequired,
        builder: (dialogContext) => AlertDialog(
          title: Row(
            children: [
              Icon(
                Icons.system_update_outlined,
                color: Theme.of(dialogContext).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              const Expanded(child: Text('يتوفر تحديث جديد')),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('الإصدار الحالي: ${result.currentVersion}'),
              const SizedBox(height: 4),
              Text('الإصدار الجديد: ${latest.version}'),
              if (latest.releaseNotes?.isNotEmpty == true) ...[
                const SizedBox(height: 14),
                const Text(
                  'أهم التعديلات:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(latest.releaseNotes!),
              ],
              if (latest.isRequired) ...[
                const SizedBox(height: 14),
                Text(
                  'يجب تثبيت هذا التحديث للمتابعة.',
                  style: TextStyle(
                    color: Theme.of(dialogContext).colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            if (!latest.isRequired)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('لاحقًا'),
              ),
            FilledButton.icon(
              onPressed: () async {
                final uri = Uri.tryParse(latest.downloadUrl);
                if (uri == null || !uri.hasScheme) return;
                final opened = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (opened && dialogContext.mounted && !latest.isRequired) {
                  Navigator.of(dialogContext).pop();
                }
              },
              icon: const Icon(Icons.download_outlined),
              label: const Text('تحميل التحديث'),
            ),
          ],
        ),
      );
    } on PostgrestException {
      // عدم توفر جدول الإصدارات أو عدم توفر الشبكة لا يمنع تشغيل التطبيق.
    } catch (_) {
      // فحص التحديث ميزة اختيارية ولا يجب أن يعطل تصفح العقارات.
    }
  }

  static int _compareVersions(String left, String right) {
    final a = _versionParts(left);
    final b = _versionParts(right);
    final length = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < length; i++) {
      final ai = i < a.length ? a[i] : 0;
      final bi = i < b.length ? b[i] : 0;
      if (ai != bi) return ai.compareTo(bi);
    }
    return 0;
  }

  static List<int> _versionParts(String version) => version
      .split(RegExp(r'[.+-]'))
      .map((part) => int.tryParse(part) ?? 0)
      .toList();
}
