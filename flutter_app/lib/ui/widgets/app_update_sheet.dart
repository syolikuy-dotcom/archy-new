import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../state/settings_provider.dart';
import 'liquid_glass.dart';

Future<void> showAppUpdateModal(
  BuildContext context,
  WidgetRef ref,
  AppUpdateInfo info,
) async {
  final hasUpdate = info.isUpdateAvailable(
    AppConfig.appBuildCode,
    AppConfig.appVersion,
  );
  final hasAnnouncement = info.announcementEnabled &&
      (info.announcementTitle.isNotEmpty || info.announcementMessage.isNotEmpty);
  if (!hasUpdate && !hasAnnouncement) return;

  final isForced = hasUpdate && info.forceUpdate;
  await showDialog<void>(
    context: context,
    barrierDismissible: !isForced,
    builder: (dctx) {
      final isDark = AppColors.isDark(dctx);
      final ink = AppColors.inkOf(dctx);
      final sub = AppColors.subOf(dctx);
      return PopScope(
        canPop: !isForced,
        child: AlertDialog(
          backgroundColor: AppColors.cardOf(dctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
          contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
          actionsPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.horizonBlue.withAlpha(28),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  CupertinoIcons.cloud_download,
                  color: AppColors.horizonBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasUpdate
                          ? (info.title.isNotEmpty
                              ? info.title
                              : 'Pembaruan ${info.latestVersion}')
                          : (info.announcementTitle.isNotEmpty
                              ? info.announcementTitle
                              : 'Info Archys'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    if (hasUpdate)
                      Text(
                        'v${info.latestVersion} · Build ${info.latestBuildCode}',
                        style: GoogleFonts.jetBrainsMono(
                          fontSize: 11.5,
                          color: AppColors.horizonBlue,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasAnnouncement)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.horizonBlue.withAlpha(20),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.horizonBlue.withAlpha(64),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (info.announcementTitle.isNotEmpty && hasUpdate)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              info.announcementTitle,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                          ),
                        if (info.announcementMessage.isNotEmpty)
                          Text(
                            info.announcementMessage,
                            style: TextStyle(fontSize: 13, height: 1.4, color: sub),
                          ),
                      ],
                    ),
                  ),
                if (hasUpdate) ...[
                  Text(
                    info.message.isNotEmpty
                        ? info.message
                        : 'Versi terbaru Archys Music sudah siap diunduh.',
                    style: TextStyle(fontSize: 14, height: 1.45, color: ink),
                  ),
                  if (isForced) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Pembaruan wajib diperlukan agar semua fitur tetap sinkron.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.iosRed,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          actions: [
            if (!isForced)
              TextButton(
                onPressed: () async {
                  if (hasUpdate) {
                    await ref
                        .read(settingsProvider.notifier)
                        .setDismissedUpdateBuildCode(info.latestBuildCode);
                  }
                  if (dctx.mounted) Navigator.pop(dctx);
                },
                child: const Text('Nanti saja'),
              ),
            if (hasUpdate && info.hasSafeApkUrl)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                  foregroundColor: isDark ? Colors.black : Colors.white,
                ),
                onPressed: () async {
                  final uri = Uri.tryParse(info.apkUrl);
                  if (uri != null &&
                      (uri.scheme == 'https' || uri.scheme == 'http')) {
                    final opened = await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                    );
                    if (!opened && dctx.mounted) {
                      showIosCenterHudToast(
                        dctx,
                        message: 'Tidak dapat membuka tautan unduhan',
                        icon: CupertinoIcons.exclamationmark_circle,
                      );
                    }
                  }
                  if (!isForced && dctx.mounted) Navigator.pop(dctx);
                },
                icon: const Icon(CupertinoIcons.arrow_down_circle_fill, size: 17),
                label: const Text('Unduh APK'),
              )
            else if (!isForced)
              FilledButton(
                onPressed: () => Navigator.pop(dctx),
                child: const Text('Mengerti'),
              ),
          ],
        ),
      );
    },
  );
}
