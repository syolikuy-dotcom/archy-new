import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/archys_network_client.dart';
import '../../services/device_permissions_service.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/ios_control_center.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/lunarellys_logo.dart';
import '../widgets/permissions_sheet.dart';
import '../widgets/subscreen_mini_player.dart';
import 'detail_screens.dart' show EqualizerScreen;

Future<bool> showArchysServerDiagnosticsSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  var running = true;
  ArchysServerDiagnosticReport? report;
  var started = false;
  var urlChanged = false;

  await showLiquidGlassSheet<void>(
    context: context,
    maxHeightFactor: 0.78,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (sctx, setModalState) {
          Future<void> runProbe() async {
            setModalState(() => running = true);
            final target = ref.read(settingsProvider).effectiveBaseUrl;
            final res = await ArchysNetworkClient.runDiagnostics(
              target,
              apiKey: AppConfig.defaultApiKey,
            );
            if (!sctx.mounted) return;
            setModalState(() {
              report = res;
              running = false;
            });
          }

          if (!started) {
            started = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              runProbe();
            });
          }

          final ink = AppColors.inkOf(sctx);
          final sub = AppColors.subOf(sctx);
          final isDark = AppColors.isDark(sctx);
          final curUrl = ref.read(settingsProvider).effectiveBaseUrl;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Diagnostik Server Archys',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    curUrl,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 12.5,
                      color: sub,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (running)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CupertinoActivityIndicator()),
                    )
                  else if (report != null)
                    IosGroupedListCard(
                      radius: 18,
                      dividerIndent: 16,
                      children: [
                        ListTile(
                          leading: Icon(
                            report!.reachable
                                ? CupertinoIcons.checkmark_seal_fill
                                : CupertinoIcons.xmark_octagon_fill,
                            color: report!.reachable
                                ? AppColors.iosGreen
                                : AppColors.iosRed,
                          ),
                          title: Text(
                            report!.reachable
                                ? 'Server Terhubung'
                                : 'Koneksi Gagal',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          subtitle: Text(
                            report!.summaryLine,
                            style: TextStyle(fontSize: 13, color: sub),
                          ),
                          trailing: report!.serverVersion != null
                              ? Text(
                                  'v${report!.serverVersion}',
                                  style: GoogleFonts.jetBrainsMono(
                                    fontSize: 12,
                                    color: sub,
                                  ),
                                )
                              : null,
                        ),
                        ListTile(
                          leading: Icon(
                            CupertinoIcons.globe,
                            color: ink,
                            size: 20,
                          ),
                          title: const Text('DNS Perangkat (IPv4)'),
                          subtitle: Text(
                            report!.osIpv4.isNotEmpty
                                ? report!.osIpv4.join(', ')
                                : (report!.osDnsError ?? 'Tidak tersedia'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: sub),
                          ),
                        ),
                        ListTile(
                          leading: Icon(
                            CupertinoIcons.lock_shield,
                            color: ink,
                            size: 20,
                          ),
                          title: const Text('DNS-over-HTTPS (1.1.1.1)'),
                          subtitle: Text(
                            report!.dohIpv4.isNotEmpty
                                ? report!.dohIpv4.join(', ')
                                : (report!.dohError ?? 'Tidak tersedia'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: sub),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(46),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: running
                              ? null
                              : () async {
                                  final ctrl = TextEditingController(
                                    text: curUrl,
                                  );
                                  final next = await showArchysGlassDialog<String>(
                                    context: sctx,
                                    title: const Text('Alamat Server Archys'),
                                    content: TextField(
                                      controller: ctrl,
                                      keyboardType: TextInputType.url,
                                      decoration: const InputDecoration(
                                        hintText: AppConfig.fallbackNodeUrl,
                                      ),
                                    ),
                                    actionsBuilder: (dctx) => [
                                      TextButton(
                                        onPressed: () => Navigator.pop(
                                          dctx,
                                          AppConfig.fallbackNodeUrl,
                                        ),
                                        child: const Text('Reset Default'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.pop(
                                          dctx,
                                          ctrl.text.trim(),
                                        ),
                                        child: const Text('Simpan'),
                                      ),
                                    ],
                                  );
                                  ctrl.dispose();
                                  if (next != null) {
                                    await ref
                                        .read(settingsProvider.notifier)
                                        .setCustomServerUrl(
                                          next == AppConfig.fallbackNodeUrl
                                              ? ''
                                              : next,
                                        );
                                    urlChanged = true;
                                    await runProbe();
                                  }
                                },
                          icon: const Icon(CupertinoIcons.pencil, size: 17),
                          label: const Text('Ubah URL'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: isDark
                                ? Colors.white
                                : const Color(0xFF101216),
                            foregroundColor: isDark
                                ? const Color(0xFF101216)
                                : Colors.white,
                            minimumSize: const Size.fromHeight(46),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: running ? null : runProbe,
                          icon: const Icon(CupertinoIcons.refresh, size: 17),
                          label: const Text('Uji Lagi'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  return urlChanged || (report?.reachable == true);
}

Future<T?> showAuvalysOptionPicker<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label, String? subtitle})> options,
  required T current,
}) {
  return showLiquidGlassSheet<T>(
    context: context,
    builder: (ctx) {
      final ink = AppColors.inkOf(ctx);
      final sub = AppColors.subOf(ctx);
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: sub),
            ),
            const SizedBox(height: 12),
            IosGroupedListCard(
              radius: 20,
              dividerIndent: 16,
              children: options
                  .map(
                    (o) => ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                      title: Text(
                        o.label,
                        textAlign: o.subtitle == null ? TextAlign.center : TextAlign.start,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: o.value == current ? FontWeight.w800 : FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      subtitle: o.subtitle != null
                          ? Text(o.subtitle!, style: TextStyle(fontSize: 13, color: sub))
                          : null,
                      trailing: o.value == current
                          ? Icon(CupertinoIcons.checkmark_alt, color: ink, size: 19)
                          : null,
                      onTap: () => Navigator.pop(ctx, o.value),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.cardOf(ctx),
                  foregroundColor: ink,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      );
    },
  );
}

void showAppIconPickerModalSheet(BuildContext context) {
  showLiquidGlassSheet<void>(
    context: context,
    builder: (ctx) => Consumer(
      builder: (ctx, modalRef, _) {
        final currentKey = modalRef.watch(settingsProvider.select((s) => s.appIconKey));
        final ink = AppColors.inkOf(ctx);
        final sub = AppColors.subOf(ctx);
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Gaya ikon aplikasi', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Pilih dari 20 ikon ${AppConfig.appName}', style: TextStyle(fontSize: 13, color: sub)),
              const SizedBox(height: 14),
              SizedBox(
                height: 350,
                child: GridView.builder(
                  itemCount: AppIconStyle.presets.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (_, i) {
                    final style = AppIconStyle.presets[i];
                    final selected = currentKey == style.key;
                    return GestureDetector(
                      onTap: () async {
                        HapticFeedback.selectionClick();
                        await modalRef.read(settingsProvider.notifier).setAppIconKey(style.key);
                        await modalRef.read(devicePermissionsProvider.notifier).setAppIcon(style.key);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ArchysAppIconTile(style: style, size: 58, selected: selected),
                          const SizedBox(height: 6),
                          Text(
                            style.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Widget _settingsLeadingIcon(BuildContext context, IconData icon) {
  return Icon(icon, size: 21, color: AppColors.inkOf(context));
}

Widget _settingsNavTile(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? subtitle,
  String? trailingValue,
  VoidCallback? onTap,
}) {
  final ink = AppColors.inkOf(context);
  final sub = AppColors.subOf(context);
  return ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    leading: _settingsLeadingIcon(context, icon),
    title: Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
    subtitle: subtitle != null ? Text(subtitle, style: TextStyle(fontSize: 13, color: sub)) : null,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (trailingValue != null) ...[
          Text(trailingValue, style: TextStyle(fontSize: 13.5, color: sub)),
          const SizedBox(width: 4),
        ],
        Icon(CupertinoIcons.chevron_forward, size: 16, color: sub.withAlpha(180)),
      ],
    ),
    onTap: onTap,
  );
}

Widget _settingsSectionCard(
  BuildContext context, {
  required String header,
  required List<Widget> children,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IosSectionHeader(title: header, padding: const EdgeInsets.fromLTRB(6, 0, 6, 8)),
      IosGroupedListCard(radius: 20, dividerIndent: 52, children: children),
      const SizedBox(height: 18),
    ],
  );
}

// ---------------------------------------------------------------------------
// 1. UMUM
// ---------------------------------------------------------------------------
class GeneralSettingsScreen extends ConsumerWidget {
  const GeneralSettingsScreen({super.key});

  String _langLabel(String code) => switch (code) {
        'id' => 'Indonesia',
        'en' => 'English',
        'ja' => 'Jepang',
        'ko' => 'Korea',
        _ => 'Bawaan sistem',
      };

  String _regionLabel(String code) => switch (code) {
        'ID' => 'Indonesia',
        'US' => 'Amerika Serikat',
        'JP' => 'Jepang',
        'KR' => 'Korea Selatan',
        _ => 'Bawaan sistem',
      };

  String _tabLabel(String k) => switch (k) {
        'search' => 'Cari',
        'library' => 'Pustaka',
        'you' => 'Kamu',
        _ => 'Beranda',
      };

  String _libTabLabel(String k) => switch (k) {
        'playlists' => 'Playlist',
        'albums' => 'Album',
        'artists' => 'Artis',
        'downloads' => 'Unduhan',
        _ => 'Pustaka',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Umum')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            _settingsSectionCard(
              context,
              header: 'Bahasa',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.globe,
                  title: 'Bahasa aplikasi',
                  trailingValue: st.appLanguage.label,
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<AppLanguageOption>(
                      context,
                      title: 'Bahasa aplikasi',
                      current: st.appLanguage,
                      options: AppLanguageOption.values
                          .map((l) => (value: l, label: l.label, subtitle: l.subtitle))
                          .toList(),
                    );
                    if (picked != null) await n.setAppLanguage(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.globe,
                  title: 'Bahasa konten',
                  trailingValue: _langLabel(st.contentLanguage),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Bahasa konten',
                      current: st.contentLanguage,
                      options: const [
                        (value: 'sys', label: 'Bawaan sistem', subtitle: null),
                        (value: 'id', label: 'Indonesia', subtitle: null),
                        (value: 'en', label: 'English', subtitle: null),
                        (value: 'ja', label: 'Jepang', subtitle: null),
                        (value: 'ko', label: 'Korea', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setContentLanguage(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.location,
                  title: 'Negara konten',
                  trailingValue: _regionLabel(st.contentRegion),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Negara konten',
                      current: st.contentRegion,
                      options: const [
                        (value: 'sys', label: 'Bawaan sistem', subtitle: null),
                        (value: 'ID', label: 'Indonesia', subtitle: null),
                        (value: 'US', label: 'Amerika Serikat', subtitle: null),
                        (value: 'JP', label: 'Jepang', subtitle: null),
                        (value: 'KR', label: 'Korea Selatan', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setContentRegion(picked);
                  },
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Konten',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, Icons.explicit_outlined),
                  title: const Text('Sembunyikan konten eksplisit'),
                  value: st.hideExplicitContent,
                  onChanged: n.setHideExplicitContent,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.play_circle),
                  title: const Text('Sembunyikan video musik'),
                  value: st.hideMusicVideos,
                  onChanged: n.setHideMusicVideos,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.search),
                  title: const Text('Sembunyikan video di pencarian'),
                  value: st.hideVideosInSearch,
                  onChanged: n.setHideVideosInSearch,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.music_note),
                  title: const Text('Utamakan versi audio'),
                  value: st.preferAudioVersion,
                  onChanged: n.setPreferAudioVersion,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.photo),
                  title: const Text('Sembunyikan YouTube Shorts'),
                  value: st.hideYouTubeShorts,
                  onChanged: n.setHideYouTubeShorts,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Beranda',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.rectangle,
                  title: 'Tab awal',
                  trailingValue: _tabLabel(st.startTab),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Tab awal',
                      current: st.startTab,
                      options: const [
                        (value: 'home', label: 'Beranda', subtitle: null),
                        (value: 'search', label: 'Cari', subtitle: null),
                        (value: 'library', label: 'Pustaka', subtitle: null),
                        (value: 'you', label: 'Kamu', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setStartTab(picked);
                  },
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Pustaka dan playlist',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.rectangle_stack,
                  title: 'Tab awal Pustaka',
                  trailingValue: _libTabLabel(st.libraryStartTab),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Tab awal Pustaka',
                      current: st.libraryStartTab,
                      options: const [
                        (value: 'all', label: 'Pustaka', subtitle: null),
                        (value: 'playlists', label: 'Playlist', subtitle: null),
                        (value: 'albums', label: 'Album', subtitle: null),
                        (value: 'artists', label: 'Artis', subtitle: null),
                        (value: 'downloads', label: 'Unduhan', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setLibraryStartTab(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.text_badge_plus,
                  title: 'Posisi lagu baru di playlist',
                  trailingValue: st.playlistInsertPosition == 'bottom'
                      ? 'Akhir playlist'
                      : 'Awal playlist',
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Posisi lagu baru di playlist',
                      current: st.playlistInsertPosition,
                      options: const [
                        (value: 'top', label: 'Awal playlist', subtitle: null),
                        (value: 'bottom', label: 'Akhir playlist', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setPlaylistInsertPosition(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.chart_bar_alt_fill,
                  title: 'Jumlah lagu di Top kamu',
                  trailingValue: '${st.topSongsCount}',
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<int>(
                      context,
                      title: 'Jumlah lagu di Top kamu',
                      current: st.topSongsCount,
                      options: const [
                        (value: 10, label: '10 lagu', subtitle: null),
                        (value: 25, label: '25 lagu', subtitle: null),
                        (value: 50, label: '50 lagu', subtitle: null),
                        (value: 100, label: '100 lagu', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setTopSongsCount(picked);
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.chart_bar),
                  title: const Text('Playlist lagu teratas'),
                  subtitle: const Text('Minggu ini dan bulan ini, di Pustaka dan Statistik'),
                  value: st.topSongsPlaylistEnabled,
                  onChanged: n.setTopSongsPlaylistEnabled,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.hand_raised),
                  title: const Text('Gestur geser pada lagu'),
                  value: st.trackSwipeGesture,
                  onChanged: n.setTrackSwipeGesture,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.hand_raised),
                  title: const Text('Geser untuk menghapus dari playlist'),
                  value: st.swipeToRemoveFromPlaylist,
                  onChanged: n.setSwipeToRemoveFromPlaylist,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Halaman artis',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.info_circle),
                  title: const Text('Tampilkan deskripsi artis'),
                  value: st.showArtistDescription,
                  onChanged: n.setShowArtistDescription,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Tautan',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.link,
                  title: 'Buka tautan YouTube Music di ${AppConfig.appName}',
                  trailingValue: st.openYtLinksInApp ? 'Aktif' : 'Nonaktif',
                  onTap: () => n.setOpenYtLinksInApp(!st.openYtLinksInApp),
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Server & Dengar Bersama',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.antenna_radiowaves_left_right,
                  title: 'Server Archys & Diagnostik',
                  subtitle: st.effectiveBaseUrl,
                  onTap: () => showArchysServerDiagnosticsSheet(context, ref),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. PEMUTARAN
// ---------------------------------------------------------------------------
class PlaybackSettingsScreen extends ConsumerStatefulWidget {
  const PlaybackSettingsScreen({super.key});

  @override
  ConsumerState<PlaybackSettingsScreen> createState() => _PlaybackSettingsScreenState();
}

class _PlaybackSettingsScreenState extends ConsumerState<PlaybackSettingsScreen> {
  String _qualityLabel(AudioQuality q) => switch (q) {
        AudioQuality.hires => 'Hi-Res',
        AudioQuality.high => 'Tinggi',
        AudioQuality.medium => 'Sedang',
        AudioQuality.low => 'Hemat',
      };

  String _lufsLabel(String mode) => switch (mode) {
        'aggressive' => 'Agresif (-7 LUFS)',
        'soft' => 'Halus (-18 LUFS)',
        _ => 'Normal (-14 LUFS)',
      };

  String _precisionLabel(String p) => switch (p) {
        '24bit' => '24-bit',
        '32bit' => '32-bit float',
        _ => '16-bit (standar)',
      };

  Future<void> _pickQuality(String title, AudioQuality current, Future<void> Function(AudioQuality) setter) async {
    final picked = await showAuvalysOptionPicker<AudioQuality>(
      context,
      title: title,
      current: current,
      options: AudioQuality.values
          .map((q) => (value: q, label: _qualityLabel(q), subtitle: q.label))
          .toList(),
    );
    if (picked != null) await setter(picked);
  }

  List<Map<String, dynamic>> _parseAlarms(String raw) {
    try {
      final dec = jsonDecode(raw);
      if (dec is List) {
        return dec.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _addAlarm(AppSettingsState st, SettingsNotifier n) async {
    final tod = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 6, minute: 30),
    );
    if (tod == null || !mounted) return;
    final list = _parseAlarms(st.scheduledAlarmsJson);
    list.add({
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'hour': tod.hour,
      'minute': tod.minute,
      'enabled': true,
      'label': 'Bangun dengan musik',
    });
    await n.setScheduledAlarmsJson(jsonEncode(list));
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final alarms = _parseAlarms(st.scheduledAlarmsJson);

    return Scaffold(
      appBar: AppBar(title: const Text('Pemutaran')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            _settingsSectionCard(
              context,
              header: 'Audio',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.speaker_2),
                  title: const Text('Kualitas Hi-Fi'),
                  subtitle: const Text('Putar audio dari Archys (MP3 / FLAC)'),
                  value: st.audioQuality == AudioQuality.hires,
                  onChanged: (v) => n.setAudioQuality(v ? AudioQuality.hires : AudioQuality.high),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.wifi,
                  title: 'Kualitas di Wi-Fi',
                  subtitle: _qualityLabel(st.audioQuality),
                  onTap: () => _pickQuality('Kualitas di Wi-Fi', st.audioQuality, n.setAudioQuality),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.square_grid_2x2,
                  title: 'Kualitas di data seluler',
                  subtitle: _qualityLabel(st.cellularAudioQuality),
                  onTap: () => _pickQuality(
                    'Kualitas di data seluler',
                    st.cellularAudioQuality,
                    n.setCellularAudioQuality,
                  ),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.arrow_down_to_line,
                  title: 'Kualitas unduhan',
                  subtitle: _qualityLabel(st.downloadAudioQuality),
                  onTap: () => _pickQuality(
                    'Kualitas unduhan',
                    st.downloadAudioQuality,
                    n.setDownloadAudioQuality,
                  ),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.circle_grid_3x3),
                  title: const Text('Hemat data'),
                  subtitle: const Text('Kualitas Hemat dan tanpa sampul animasi. Lagu unduhan tidak berubah.'),
                  value: st.dataSaverMode,
                  onChanged: n.setDataSaverMode,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.speaker_2),
                  title: const Text('Normalisasi volume'),
                  value: st.normalizeVolume,
                  onChanged: n.setNormalizeVolume,
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.speaker_2,
                  title: 'Tingkat volume',
                  subtitle: _lufsLabel(st.normalizeTargetLufs),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Tingkat volume',
                      current: st.normalizeTargetLufs,
                      options: const [
                        (value: 'aggressive', label: 'Agresif (-7 LUFS)', subtitle: null),
                        (value: 'normal', label: 'Normal (-14 LUFS)', subtitle: null),
                        (value: 'soft', label: 'Halus (-18 LUFS)', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setNormalizeTargetLufs(picked);
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.device_phone_portrait),
                  title: const Text('Matikan di speaker ponsel'),
                  value: st.disableEqOnPhoneSpeaker,
                  onChanged: n.setDisableEqOnPhoneSpeaker,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.forward_fill),
                  title: const Text('Lewati bagian hening'),
                  value: st.skipSilence,
                  onChanged: n.setSkipSilence,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.waveform_path),
                  title: const Text('Crossfade'),
                  value: st.crossfadeSeconds > 0.1,
                  onChanged: (v) => n.setCrossfadeSeconds(v ? 4.0 : 0.0),
                ),
                if (st.crossfadeSeconds > 0.1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(52, 0, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Durasi crossfade: ${st.crossfadeSeconds.round()} dtk',
                          style: TextStyle(fontSize: 12.5, color: sub),
                        ),
                        LiquidGlassRangeSlider(
                          min: 1,
                          max: 12,
                          compact: true,
                          value: st.crossfadeSeconds.clamp(1, 12),
                          onChanged: (v) => n.setCrossfadeSeconds(v.roundToDouble()),
                        ),
                      ],
                    ),
                  ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.infinite),
                  title: const Text('Gapless playback'),
                  value: st.gaplessPlayback,
                  onChanged: n.setGaplessPlayback,
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.slider_horizontal_3,
                  title: 'Ekualiser',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const EqualizerScreen()),
                  ),
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Keluaran audio',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.waveform,
                  title: 'Presisi keluaran',
                  subtitle: _precisionLabel(st.audioOutputPrecision),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Presisi keluaran',
                      current: st.audioOutputPrecision,
                      options: const [
                        (value: '16bit', label: '16-bit (standar)', subtitle: null),
                        (value: '24bit', label: '24-bit', subtitle: null),
                        (value: '32bit', label: '32-bit float', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setAudioOutputPrecision(picked);
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.link),
                  title: const Text('Utamakan DAC USB'),
                  subtitle: const Text('Suara lewat DAC USB jika tersambung.'),
                  value: st.bitPerfectUsbDac,
                  onChanged: (v) => ref.read(playerProvider.notifier).setBitPerfectUsbDac(v),
                ),
                Consumer(
                  builder: (_, pRef, __) {
                    final outputName = pRef.watch(playerProvider.select((p) => p.outputDeviceName));
                    final bitPerfect = pRef.watch(playerProvider.select((p) => p.bitPerfectActive));
                    return FutureBuilder<AudioOutputSnapshot>(
                      key: ValueKey('$outputName:$bitPerfect:${st.audioOutputPrecision}'),
                      future: ref.read(devicePermissionsProvider.notifier).getAudioOutputInfo(),
                      builder: (_, snap) {
                        final d = snap.data;
                        final precisionTag = st.audioOutputPrecision == '32bit'
                            ? '32-bit float'
                            : (st.audioOutputPrecision == '24bit' ? '24-bit' : '16-bit');
                        final label = d == null
                            ? '$outputName · $precisionTag'
                            : '${d.activeDeviceName} · ${d.maxBitDepth}-bit (${(d.maxSampleRateHz / 1000).toStringAsFixed(0)} kHz)${d.bitPerfectActive ? ' · Bit-Perfect' : ''}';
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                          leading: _settingsLeadingIcon(context, CupertinoIcons.info_circle),
                          title: Text('Keluaran sekarang', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                          subtitle: Text(label, style: TextStyle(fontSize: 13, color: sub)),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Antrean',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.music_note_list),
                  title: const Text('Ingat antrean'),
                  value: st.persistentQueue,
                  onChanged: n.setPersistentQueue,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.text_badge_plus),
                  title: const Text('Tambah lagu otomatis'),
                  value: st.autoAddQueueTracks,
                  onChanged: n.setAutoAddQueueTracks,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.antenna_radiowaves_left_right),
                  title: const Text('Radio otomatis'),
                  subtitle: const Text('Lagu dari Cari dan Beranda disusul lagu serupa'),
                  value: st.autoRadio,
                  onChanged: n.setAutoRadio,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.forward_fill),
                  title: const Text('Putar otomatis'),
                  value: st.automixEnabled,
                  onChanged: n.setAutomixEnabled,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.repeat),
                  title: const Text('Putar otomatis tanpa lagu berulang'),
                  value: st.noRepeatsInAutoplay,
                  onChanged: n.setNoRepeatsInAutoplay,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.shuffle),
                  title: const Text('Acak tetap aktif'),
                  subtitle: const Text('Saat memutar lagu atau playlist lain'),
                  value: st.shufflePersists,
                  onChanged: n.setShufflePersists,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.music_note_list),
                  title: const Text('Tanpa lagu ganda di antrean'),
                  subtitle: const Text('Lagu yang sudah ada dipindahkan, tidak ditambah lagi'),
                  value: st.noDuplicatesInQueue,
                  onChanged: n.setNoDuplicatesInQueue,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.forward_fill),
                  title: const Text('Lewati lagu yang gagal diputar'),
                  value: st.autoSkipOnError,
                  onChanged: n.setAutoSkipOnError,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Timer tidur',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.alarm),
                  title: const Text('Timer tidur otomatis'),
                  value: st.autoSleepEnabled,
                  onChanged: n.setAutoSleepEnabled,
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.calendar,
                  title: 'Jadwal',
                  subtitle: 'Setiap hari, ${st.autoSleepSchedule}',
                  onTap: () async {
                    final s = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 22, minute: 0));
                    if (s == null || !context.mounted) return;
                    final e = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 6, minute: 0));
                    if (e == null) return;
                    String fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                    await n.setAutoSleepSchedule('${fmt(s)} - ${fmt(e)}');
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.time),
                  title: const Text('Tunggu lagu selesai'),
                  value: st.sleepWaitTrackEnd,
                  onChanged: n.setSleepWaitTrackEnd,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.hourglass),
                  title: const Text('Pelankan suara sebelum berhenti'),
                  value: st.sleepFadeOut,
                  onChanged: n.setSleepFadeOut,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Alarm',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.plus_circle,
                  title: 'Tambah alarm',
                  onTap: () => _addAlarm(st, n),
                ),
                if (alarms.isEmpty)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: _settingsLeadingIcon(context, CupertinoIcons.moon),
                    title: Text(
                      'Belum ada alarm. Bangun dengan playlist kamu.',
                      style: TextStyle(fontSize: 14.5, color: ink),
                    ),
                  )
                else
                  ...alarms.asMap().entries.map((e) {
                    final a = e.value;
                    final h = (a['hour'] as num?)?.toInt() ?? 6;
                    final m = (a['minute'] as num?)?.toInt() ?? 0;
                    final on = a['enabled'] == true;
                    return LiquidGlassSwitchTile(
                      secondary: _settingsLeadingIcon(context, CupertinoIcons.alarm),
                      title: Text('${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}'),
                      subtitle: Text((a['label'] ?? 'Bangun dengan musik').toString()),
                      value: on,
                      onChanged: (v) {
                        final next = [...alarms];
                        next[e.key] = {...a, 'enabled': v};
                        n.setScheduledAlarmsJson(jsonEncode(next));
                      },
                    );
                  }),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Izinkan alarm tepat waktu',
                  onTap: () => ref.read(devicePermissionsProvider.notifier).openAppSettings(),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: 'Optimalisasi baterai',
                  subtitle: 'Matikan agar alarm berbunyi tepat waktu',
                  onTap: () => ref.read(devicePermissionsProvider.notifier).requestBatteryOptimizationExemption(),
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Lainnya',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.bluetooth),
                  title: const Text('Lanjutkan saat Bluetooth tersambung'),
                  value: st.resumeOnBluetooth,
                  onChanged: n.setResumeOnBluetooth,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.text_alignleft),
                  title: const Text('Hentikan musik saat aplikasi ditutup'),
                  value: st.stopOnAppClose,
                  onChanged: n.setStopOnAppClose,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.speaker_slash),
                  title: const Text('Jeda saat volume nol'),
                  value: st.pauseAtZeroVolume,
                  onChanged: n.setPauseAtZeroVolume,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.play_fill),
                  title: const Text('Tetap putar saat bermain game'),
                  value: st.keepPlayingWhileGaming,
                  onChanged: n.setKeepPlayingWhileGaming,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.viewfinder),
                  title: const Text('Layar tetap menyala di pemutar'),
                  value: st.keepScreenOn,
                  onChanged: n.setKeepScreenOn,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.play_circle),
                  title: const Text('Mode video'),
                  value: st.videoModeDefault,
                  onChanged: n.setVideoModeDefault,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.play_circle),
                  title: const Text('Putar hasil Video sebagai video'),
                  value: st.playVideoResultsAsVideo,
                  onChanged: n.setPlayVideoResultsAsVideo,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. TAMPILAN
// ---------------------------------------------------------------------------
class AppearanceSettingsScreen extends ConsumerWidget {
  const AppearanceSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final soundStyle = ref.watch(playerProvider.select((s) => s.soundStyle));
    final perms = ref.watch(devicePermissionsProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Tampilan')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            _settingsSectionCard(
              context,
              header: 'Tema dan gaya',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.paintbrush,
                  title: 'Tema aplikasi',
                  trailingValue: st.themePreference.label,
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<AppThemePreference>(
                      context,
                      title: 'Tema aplikasi',
                      current: st.themePreference,
                      options: AppThemePreference.values
                          .map((t) => (value: t, label: t.label, subtitle: t.description))
                          .toList(),
                    );
                    if (picked != null) await n.setThemePreference(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.sparkles,
                  title: 'Gaya tampilan',
                  trailingValue: st.appearanceStyle.label,
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<AppAppearanceStyle>(
                      context,
                      title: 'Gaya tampilan',
                      current: st.appearanceStyle,
                      options: AppAppearanceStyle.values
                          .map((a) => (value: a, label: a.label, subtitle: a.description))
                          .toList(),
                    );
                    if (picked != null) await n.setAppearanceStyle(picked);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Intensitas Kaca Cair', style: TextStyle(fontWeight: FontWeight.w600, color: ink)),
                          const Spacer(),
                          Text('${(st.liquidGlassOpacity * 100).round()}%', style: GoogleFonts.jetBrainsMono(fontSize: 12.5, color: sub)),
                        ],
                      ),
                      LiquidGlassRangeSlider(
                        value: st.liquidGlassOpacity,
                        min: 0.0,
                        max: 1.0,
                        compact: true,
                        onChanged: n.setLiquidGlassOpacity,
                      ),
                    ],
                  ),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: ArchysAppIconTile(style: AppIconStyle.byKey(st.appIconKey), size: 38),
                  title: Text('Gaya ikon aplikasi', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                  trailing: Text(AppIconStyle.byKey(st.appIconKey).label, style: TextStyle(fontSize: 13.5, color: sub)),
                  onTap: () => showAppIconPickerModalSheet(context),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.color_filter),
                  title: const Text('Warna adaptif sampul album'),
                  value: st.dynamicAlbumColors,
                  onChanged: n.setDynamicColors,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.flame),
                  title: const Text('Streak di Beranda'),
                  value: st.showStreakOnHome,
                  onChanged: n.setShowStreakOnHome,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.rectangle_dock),
                  title: const Text('Ciutkan bilah navigasi saat menggulir'),
                  value: st.collapseNavOnScroll,
                  onChanged: n.setCollapseNavOnScroll,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.hand_draw),
                  title: const Text('Umpan balik haptik'),
                  value: st.hapticsEnabled,
                  onChanged: n.setHapticsEnabled,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Pemutar dan kontrol',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.photo_on_rectangle,
                  title: 'Gaya latar pemutar',
                  trailingValue: st.playerBackgroundStyle.label,
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<PlayerBackgroundStyle>(
                      context,
                      title: 'Gaya latar pemutar',
                      current: st.playerBackgroundStyle,
                      options: PlayerBackgroundStyle.values
                          .map((p) => (value: p, label: p.label, subtitle: null))
                          .toList(),
                    );
                    if (picked != null) await n.setPlayerBackgroundStyle(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.rectangle_stack_fill,
                  title: 'Gaya latar Mini Player',
                  trailingValue: st.miniPlayerBackgroundStyle.name,
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<MiniPlayerBackgroundStyle>(
                      context,
                      title: 'Gaya latar Mini Player',
                      current: st.miniPlayerBackgroundStyle,
                      options: const [
                        (value: MiniPlayerBackgroundStyle.blur, label: 'Buram', subtitle: null),
                        (value: MiniPlayerBackgroundStyle.dynamic, label: 'Dinamis', subtitle: null),
                        (value: MiniPlayerBackgroundStyle.glowAnimated, label: 'Glow', subtitle: null),
                        (value: MiniPlayerBackgroundStyle.liveMesh, label: 'Mesh', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setMiniPlayerBackgroundStyle(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.slider_horizontal_3,
                  title: 'Pusat Kontrol',
                  trailingValue: soundStyle.label,
                  onTap: () => showIosControlCenter(
                    context,
                    ref,
                    onOpenEqualizer: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const EqualizerScreen()),
                    ),
                  ),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.bell,
                  title: 'Perizinan & Latar Belakang',
                  trailingValue: perms.backgroundReady ? 'Siap' : 'Perlu Izin',
                  onTap: () => showPermissionsAndBackgroundSheet(context, ref),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.car),
                  title: const Text('Android Auto'),
                  value: st.androidAutoEnabled,
                  onChanged: n.setAndroidAutoEnabled,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 4. PERFORMA
// ---------------------------------------------------------------------------
class PerformanceSettingsScreen extends ConsumerStatefulWidget {
  const PerformanceSettingsScreen({super.key});

  @override
  ConsumerState<PerformanceSettingsScreen> createState() => _PerformanceSettingsScreenState();
}

class _PerformanceSettingsScreenState extends ConsumerState<PerformanceSettingsScreen> {
  bool _runningBench = false;

  String _modeLabel(String m) => switch (m) {
        'economy' => 'Hemat',
        'balanced' => 'Seimbang',
        'max' => 'Maksimal',
        'custom' => 'Kustom',
        _ => 'Otomatis',
      };

  Future<void> _runBenchmark() async {
    if (_runningBench) return;
    setState(() => _runningBench = true);
    final frameDurations = <Duration>[];
    void cb(List<FrameTiming> timings) {
      for (final t in timings) {
        frameDurations.add(t.totalSpan);
      }
    }

    SchedulerBinding.instance.addTimingsCallback(cb);
    await Future<void>.delayed(const Duration(seconds: 3));
    SchedulerBinding.instance.removeTimingsCallback(cb);

    double fps = 60.0;
    if (frameDurations.isNotEmpty) {
      final avgMs = frameDurations.fold<int>(0, (s, d) => s + d.inMicroseconds) /
          frameDurations.length /
          1000.0;
      if (avgMs > 0.1) fps = (1000.0 / avgMs).clamp(24.0, 120.0);
    }
    final summary = fps >= 55 ? 'Sangat lancar (${fps.toStringAsFixed(0)} FPS)' : 'Stabil (${fps.toStringAsFixed(0)} FPS)';
    await ref.read(settingsProvider.notifier).saveBenchmarkResult(fps, summary);
    if (!mounted) return;
    setState(() => _runningBench = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hasil tes: $summary')));
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);
    final isCustom = st.performanceMode == 'custom';
    final count = st.activePerformanceFeaturesCount;

    final icons = const [
      CupertinoIcons.drop,
      CupertinoIcons.layers,
      CupertinoIcons.chat_bubble,
      CupertinoIcons.sparkles,
      CupertinoIcons.waveform,
      CupertinoIcons.speedometer,
      CupertinoIcons.photo,
      CupertinoIcons.bolt,
      CupertinoIcons.videocam,
    ];
    final states = [
      st.glassBlurEnabled,
      st.glassLensEnabled,
      st.lyricsBlurOtherLines,
      st.perfVinylSpinEnabled,
      st.iosAnimationsEnabled,
      st.highRefreshRate,
      st.perfCoverPreloadEnabled,
      st.perfMeshPlayerEnabled,
      st.perfSparklesEnabled,
    ];

    void warnCustom() {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih Mode performa Kustom untuk mengubah rincian.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Performa')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            LiquidGlassCard(
              radius: 26,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _modeLabel(st.performanceMode).toUpperCase(),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.0, color: sub),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              st.performanceMode == 'auto' ? 'Seimbang' : _modeLabel(st.performanceMode),
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ink),
                            ),
                            Text('Dipilih untuk ponsel ini.', style: TextStyle(fontSize: 13.5, color: sub)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: '$count',
                                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: ink),
                                ),
                                TextSpan(
                                  text: ' /9',
                                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: sub),
                                ),
                              ],
                            ),
                          ),
                          Text('efek', style: TextStyle(fontSize: 13, color: sub)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(9, (i) {
                      final active = states[i];
                      final h = 36.0 + i * 5.2;
                      return Column(
                        children: [
                          Container(
                            width: 24,
                            height: h,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              gradient: active
                                  ? const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0xFF3E6CE3), Color(0xFF69BCEB)],
                                    )
                                  : null,
                              color: active ? null : (isDark ? Colors.white24 : Colors.black12),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Icon(icons[i], size: 15, color: active ? ink : sub.withAlpha(140)),
                        ],
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Text('$count dari 9 efek aktif', style: TextStyle(fontSize: 13, color: sub)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _settingsSectionCard(
              context,
              header: 'Mode',
              children: [
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.slider_horizontal_3,
                  title: 'Mode performa',
                  trailingValue: st.performanceMode == 'auto'
                      ? 'Otomatis · Seimbang'
                      : _modeLabel(st.performanceMode),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Mode performa',
                      current: st.performanceMode,
                      options: const [
                        (value: 'auto', label: 'Otomatis', subtitle: 'Sesuai kemampuan ponsel.'),
                        (value: 'economy', label: 'Hemat', subtitle: 'Paling ringan, untuk ponsel dengan RAM kecil.'),
                        (value: 'balanced', label: 'Seimbang', subtitle: 'Efek lengkap dengan batas aman.'),
                        (value: 'max', label: 'Maksimal', subtitle: 'Semua efek aktif.'),
                        (value: 'custom', label: 'Kustom', subtitle: 'Atur sendiri setiap pilihan.'),
                      ],
                    );
                    if (picked != null) await n.applyPerformancePreset(picked);
                  },
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.speedometer,
                  title: 'Tes ponsel',
                  subtitle: _runningBench
                      ? 'Mengukur kelancaran frame...'
                      : (st.perfLastBenchmarkSummary.isNotEmpty
                          ? st.perfLastBenchmarkSummary
                          : 'Ukur kelancaran dalam 3 detik'),
                  onTap: _runningBench ? null : _runBenchmark,
                ),
              ],
            ),
            _settingsSectionCard(
              context,
              header: 'Rincian',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.drop),
                  title: const Text('Efek kaca (blur)'),
                  value: st.glassBlurEnabled,
                  onChanged: isCustom ? n.setGlassBlurEnabled : (_) => warnCustom(),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.layers),
                  title: const Text('Lensa kaca'),
                  value: st.glassLensEnabled,
                  onChanged: isCustom ? n.setGlassLensEnabled : (_) => warnCustom(),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.chat_bubble),
                  title: const Text('Blur baris lirik'),
                  value: st.lyricsBlurOtherLines,
                  onChanged: isCustom ? n.setLyricsBlurOtherLines : (_) => warnCustom(),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.sparkles),
                  title: const Text('Sampul animasi'),
                  value: st.perfVinylSpinEnabled,
                  onChanged: isCustom ? n.setPerfVinylSpinEnabled : (_) => warnCustom(),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.waveform),
                  title: const Text('Animasi halus'),
                  value: st.iosAnimationsEnabled,
                  onChanged: isCustom ? n.setIosAnimationsEnabled : (_) => warnCustom(),
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.speedometer),
                  title: const Text('Refresh rate tinggi'),
                  value: st.highRefreshRate,
                  onChanged: isCustom ? n.setHighRefreshRate : (_) => warnCustom(),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.photo,
                  title: 'Kualitas gambar',
                  trailingValue: st.perfCoverPreloadEnabled ? 'Normal' : 'Hemat',
                  onTap: isCustom ? () => n.setPerfCoverPreloadEnabled(!st.perfCoverPreloadEnabled) : warnCustom,
                ),
                LiquidGlassSwitchTile(
                  secondary: _settingsLeadingIcon(context, CupertinoIcons.bolt),
                  title: const Text('Siapkan layar di latar'),
                  subtitle: const Text('Pemutar dan lirik terbuka lebih cepat'),
                  value: st.perfMeshPlayerEnabled,
                  onChanged: isCustom ? n.setPerfMeshPlayerEnabled : (_) => warnCustom(),
                ),
                _settingsNavTile(
                  context,
                  icon: CupertinoIcons.videocam,
                  title: 'Kualitas video yang dibagikan',
                  trailingValue: st.perfSparklesEnabled ? '1080p' : '720p',
                  onTap: isCustom ? () => n.setPerfSparklesEnabled(!st.perfSparklesEnabled) : warnCustom,
                ),
              ],
            ),
            if (!isCustom)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text('Pilih Kustom untuk mengubahnya.', style: TextStyle(fontSize: 13, color: sub)),
              ),
          ],
        ),
      ),
    );
  }
}
