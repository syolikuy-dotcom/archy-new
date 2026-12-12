import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../services/archys_network_client.dart';
import '../../state/settings_provider.dart';
import 'liquid_glass.dart';

List<String> _parseReleaseBullets(String raw) {
  final lines = raw
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  return lines.map((l) {
    if (l.startsWith('•') || l.startsWith('-') || l.startsWith('*')) {
      return l.substring(1).trim();
    }
    return l;
  }).toList();
}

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
  final bullets = _parseReleaseBullets(
    hasUpdate
        ? (info.message.isNotEmpty
            ? info.message
            : 'Peningkatan stabilitas, notifikasi real-time, dan performa pemutar.')
        : info.announcementMessage,
  );

  await showDialog<void>(
    context: context,
    barrierDismissible: !isForced,
    builder: (dctx) {
      final isDark = AppColors.isDark(dctx);
      final bg = isDark ? const Color(0xF022252D) : const Color(0xF5F4F4F6);
      final hairline =
          isDark ? Colors.white.withAlpha(38) : const Color(0xFFCFD2D8);
      final ink = AppColors.inkOf(dctx);
      final sub = AppColors.subOf(dctx);

      return PopScope(
        canPop: !isForced,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 26),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: hairline, width: 0.7),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(dctx).height * 0.62,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              hasUpdate
                                  ? (info.title.isNotEmpty
                                      ? info.title
                                      : 'Pembaruan tersedia')
                                  : (info.announcementTitle.isNotEmpty
                                      ? info.announcementTitle
                                      : 'Info ${AppConfig.appName}'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18.5,
                                fontWeight: FontWeight.w800,
                                color: ink,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              hasUpdate
                                  ? '${info.latestVersion} · Build ${info.latestBuildCode}'
                                  : 'Pengumuman ${AppConfig.appName}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                            ),
                            if (hasAnnouncement && hasUpdate) ...[
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: ink.withAlpha(10),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  info.announcementMessage.isNotEmpty
                                      ? info.announcementMessage
                                      : info.announcementTitle,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: ink,
                                    height: 1.38,
                                  ),
                                ),
                              ),
                            ],
                            if (bullets.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Text(
                                hasUpdate ? 'Yang baru:' : 'Info terbaru:',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              for (final line in bullets)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '• ',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: ink,
                                          height: 1.38,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          line,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: ink,
                                            height: 1.38,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            if (hasUpdate) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Jika unduhan dalam aplikasi tidak berhasil, kamu bisa mengunduh langsung dari situs resmi.',
                                style: TextStyle(
                                  fontSize: 12.8,
                                  color: sub,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Container(height: 0.7, color: hairline),
                    SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          if (!isForced) ...[
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  if (hasUpdate) {
                                    await ref
                                        .read(settingsProvider.notifier)
                                        .setDismissedUpdateBuildCode(
                                          info.latestBuildCode,
                                        );
                                  }
                                  if (dctx.mounted) Navigator.pop(dctx);
                                },
                                child: Center(
                                  child: Text(
                                    'Nanti',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Container(width: 0.7, height: 48, color: hairline),
                          ],
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                if (!isForced && dctx.mounted) {
                                  Navigator.pop(dctx);
                                }
                                if (hasUpdate && info.hasSafeApkUrl && context.mounted) {
                                  await showUpdateInfoDownloadSheet(
                                    context,
                                    info,
                                  );
                                }
                              },
                              child: Center(
                                child: Text(
                                  hasUpdate ? 'Perbarui' : 'Mengerti',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Frosted "Info" modal matching reference download progress sheet with Nanti saja / Mengerti.
Future<void> showUpdateInfoDownloadSheet(
  BuildContext context,
  AppUpdateInfo info,
) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: !info.forceUpdate,
    builder: (_) => _UpdateInfoDownloadDialog(info: info),
  );
}

class _UpdateInfoDownloadDialog extends StatefulWidget {
  final AppUpdateInfo info;
  const _UpdateInfoDownloadDialog({required this.info});

  @override
  State<_UpdateInfoDownloadDialog> createState() =>
      _UpdateInfoDownloadDialogState();
}

class _UpdateInfoDownloadDialogState extends State<_UpdateInfoDownloadDialog> {
  final CancelToken _cancelToken = CancelToken();
  double _progress = 0.08;
  bool _completed = false;
  bool _openingExternal = false;
  String _statusText = '';

  @override
  void initState() {
    super.initState();
    _statusText =
        'Mengunduh versi ${widget.info.latestVersion} (Build ${widget.info.latestBuildCode})...';
    unawaited(_startDownload());
  }

  @override
  void dispose() {
    if (!_cancelToken.isCancelled) {
      _cancelToken.cancel('closed');
    }
    super.dispose();
  }

  Future<void> _startDownload() async {
    final uri = Uri.tryParse(widget.info.apkUrl);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _completed = true;
        _statusText = 'Tautan pembaruan tidak tersedia.';
      });
      return;
    }

    final isDirectApk = uri.path.toLowerCase().endsWith('.apk');
    if (!isDirectApk) {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _completed = true;
        _openingExternal = true;
        _statusText = 'Membuka halaman unduhan resmi...';
      });
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }

    try {
      final dir = await getTemporaryDirectory();
      final outPath =
          '${dir.path}/archys_${widget.info.latestBuildCode}.apk';
      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(minutes: 4),
          headers: {'User-Agent': ArchysNetworkClient.userAgent},
        ),
      );
      ArchysNetworkClient.configureDio(
        dio,
        connectTimeout: const Duration(seconds: 12),
      );
      await dio.download(
        widget.info.apkUrl,
        outPath,
        cancelToken: _cancelToken,
        onReceiveProgress: (received, total) {
          if (!mounted) return;
          if (total > 0) {
            setState(() {
              _progress = (received / total).clamp(0.05, 1.0);
              final mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
              final mbTotal = (total / (1024 * 1024)).toStringAsFixed(1);
              _statusText = 'Mengunduh APK ($mbDone / $mbTotal MB)...';
            });
          }
        },
      );
      if (!mounted) return;
      final sizeBytes = await File(outPath).length().catchError((_) => 0);
      setState(() {
        _progress = 1.0;
        _completed = true;
        _statusText = sizeBytes > 0
            ? 'Unduhan siap! Tekan Mengerti untuk membuka penginstal.'
            : 'Unduhan selesai.';
      });
    } catch (_) {
      if (!mounted || _cancelToken.isCancelled) return;
      setState(() {
        _progress = 1.0;
        _completed = true;
        _openingExternal = true;
        _statusText = 'Unduhan akan dilanjutkan lewat browser perangkat.';
      });
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final surface = isDark ? const Color(0xF21E2129) : const Color(0xFCFFFFFF);
    final hairline = AppColors.hairlineOf(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 30),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: hairline, width: 0.7),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.pillOf(context),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        CupertinoIcons.cloud_download,
                        size: 22,
                        color: AppColors.horizonBlue,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Info',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _statusText,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: sub),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  height: 18,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppColors.pillOf(context),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: hairline, width: 0.6),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 220),
                      widthFactor: _progress.clamp(0.06, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: LinearGradient(
                            colors: [
                              AppColors.horizonBlue,
                              isDark
                                  ? const Color(0xFF60A5FA)
                                  : const Color(0xFF1E293B),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!widget.info.forceUpdate)
                      TextButton(
                        onPressed: () {
                          if (!_cancelToken.isCancelled) {
                            _cancelToken.cancel('later');
                          }
                          Navigator.pop(context);
                        },
                        child: Text(
                          'Nanti saja',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDark ? Colors.white : const Color(0xFF101216),
                        foregroundColor:
                            isDark ? Colors.black : Colors.white,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () async {
                        if (!_completed && !_openingExternal) {
                          final uri = Uri.tryParse(widget.info.apkUrl);
                          if (uri != null &&
                              (uri.scheme == 'https' ||
                                  uri.scheme == 'http')) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        } else if (_completed && !_openingExternal) {
                          final uri = Uri.tryParse(widget.info.apkUrl);
                          if (uri != null &&
                              (uri.scheme == 'https' ||
                                  uri.scheme == 'http')) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        }
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text(
                        'Mengerti',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
