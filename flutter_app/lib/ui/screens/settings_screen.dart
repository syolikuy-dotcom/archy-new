import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../state/auth_provider.dart';
import '../../state/library_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/app_update_sheet.dart';
import '../widgets/archys_profile_widgets.dart';
import '../widgets/google_logo.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/lunarellys_logo.dart';
import '../widgets/subscreen_mini_player.dart';
import 'auth_screen.dart';
import 'detail_screens.dart' show ListenTogetherScreen, ProfileScreen;
import 'settings_advanced_subscreens.dart';
import 'settings_subscreens.dart';
import 'you_screen.dart' show SpotifyConnectScreen;
import 'ytm_login_screen.dart';

class _SettingSearchEntry {
  final String title;
  final String keywords;
  final String category;
  final IconData icon;
  final Widget Function() screenBuilder;

  const _SettingSearchEntry({
    required this.title,
    required this.keywords,
    required this.category,
    required this.icon,
    required this.screenBuilder,
  });
}

// ---------------------------------------------------------------------------
// SETTINGS SCREEN ("Pengaturan")
// ---------------------------------------------------------------------------
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  static final List<_SettingSearchEntry> _searchIndex = [
    _SettingSearchEntry(
      title: 'Umum · Bahasa & Konten',
      keywords: 'bahasa indonesia inggris konten negara eksplisit shorts tab awal pustaka deskripsi artis',
      category: 'Umum',
      icon: CupertinoIcons.settings,
      screenBuilder: () => const GeneralSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Pemutaran · Audio & Hi-Res',
      keywords: 'audio hifi flac mp3 wifi seluler unduhan hemat data normalisasi lufs crossfade gapless ekualiser',
      category: 'Pemutaran',
      icon: CupertinoIcons.play_fill,
      screenBuilder: () => const PlaybackSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Pemutaran · DAC USB & Keluaran',
      keywords: 'dac usb presisi 16bit 24bit keluaran sekarang bluetooth game layar menyala video',
      category: 'Pemutaran',
      icon: CupertinoIcons.waveform,
      screenBuilder: () => const PlaybackSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Pemutaran · Antrean, Timer & Alarm',
      keywords: 'antrean radio acak ulangi timer tidur jadwal alarm baterai bluetooth',
      category: 'Pemutaran',
      icon: CupertinoIcons.alarm,
      screenBuilder: () => const PlaybackSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Tampilan · Tema, Ikon & Kaca Cair',
      keywords: 'tema terang gelap kaca cair datar intensitas ikon aplikasi warna adaptif haptik pemutar android auto',
      category: 'Tampilan',
      icon: CupertinoIcons.paintbrush,
      screenBuilder: () => const AppearanceSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Performa · Mode & Tes Ponsel',
      keywords: 'performa otomatis hemat seimbang maksimal kustom tes ponsel fps blur lensa refresh rate',
      category: 'Performa',
      icon: CupertinoIcons.speedometer,
      screenBuilder: () => const PerformanceSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Lirik · Sumber, Ukuran & Terjemahan',
      keywords: 'lirik sumber urutan ukuran teks spasi buram penyanyi gulir terjemahan romanisasi layar kunci',
      category: 'Lirik',
      icon: CupertinoIcons.chat_bubble_text,
      screenBuilder: () => const LyricsSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Dynamic Island dan widget',
      keywords: 'dynamic island kapsul pratinjau pendar kamera depan widget 4x2 2x2 gestur overlay',
      category: 'Dynamic Island',
      icon: CupertinoIcons.device_phone_portrait,
      screenBuilder: () => const DynamicIslandSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Data · Unduhan, Cache, Cadangan & Riwayat',
      keywords: 'data unduhan cache lagu gambar cadangan pulihkan archys m3u csv spotify apple music riwayat crash',
      category: 'Data',
      icon: Icons.storage_rounded,
      screenBuilder: () => const DataSettingsScreen(),
    ),
    _SettingSearchEntry(
      title: 'Tentang Archys',
      keywords: 'tentang versi 5.0.0 pembaruan wtf.w4n_ iwanlapar telegram instagram tiktok traktir kopi lisensi',
      category: 'Tentang',
      icon: CupertinoIcons.info_circle,
      screenBuilder: () => const AboutScreen(),
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _showCrossDeviceSyncSheet(BuildContext context) {
    final lib = ref.read(libraryProvider);
    final auth = ref.read(authProvider);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) {
        final ink = AppColors.inkOf(ctx);
        final sub = AppColors.subOf(ctx);
        final isDark = AppColors.isDark(ctx);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            MediaQuery.of(ctx).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sinkron & Transfer Perangkat',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Putar serentak lewat ruangan Dengar Bersama atau salin cadangan pustaka (${lib.playlists.length} playlist, ${lib.likedSongs.length} disukai) dalam format JSON.',
                style: TextStyle(fontSize: 13.5, height: 1.4, color: sub),
              ),
              const SizedBox(height: 16),
              if (auth.isSignedInGoogle)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.iosGreen.withAlpha(22),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        CupertinoIcons.checkmark_seal_fill,
                        size: 18,
                        color: AppColors.iosGreen,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Sinkron cloud aktif untuk ${auth.user!.email}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _open(const ListenTogetherScreen());
                  },
                  icon: const Icon(Icons.sensors_rounded, size: 19),
                  label: const Text('Buka Dengar Bersama'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () {
                    final jsonStr = ref.read(libraryProvider.notifier).exportBackupJson();
                    Clipboard.setData(ClipboardData(text: jsonStr));
                    Navigator.pop(ctx);
                    showIosCenterHudToast(
                      context,
                      message:
                          'Cadangan ${lib.playlists.length} playlist & ${lib.likedSongs.length} lagu disalin.',
                      icon: CupertinoIcons.doc_on_clipboard,
                    );
                  },
                  icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 18),
                  label: const Text('Salin Cadangan Pustaka (JSON)'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _open(const DataSettingsScreen());
                  },
                  child: const Text('Kelola Impor & Cadangan di Data'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showRestoreFromAccountSheet(BuildContext context) async {
    final ready = await ensureSignedInWithUsernameGate(
      context,
      ref,
      requireUsername: false,
    );
    if (!ready || !context.mounted) return;

    CloudLibrarySnapshot? cloud;
    try {
      cloud = await ref
          .read(libraryProvider.notifier)
          .pullCloudSnapshotPreview();
    } catch (err) {
      if (!context.mounted) return;
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
      return;
    }
    if (!context.mounted) return;

    final localLib = ref.read(libraryProvider);
    final songCount = (cloud != null && cloud.likedSongs.isNotEmpty)
        ? cloud.likedSongs.length
        : localLib.likedSongs.length;
    final historyCount = (cloud != null && cloud.recentlyPlayed.isNotEmpty)
        ? cloud.recentlyPlayed.length
        : localLib.recentlyPlayed.length;
    final backupLabel = formatIndonesianBackupTimestamp(
      cloud?.updatedAt ?? ref.read(authProvider).lastSyncAt,
    );

    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.62,
      builder: (ctx) {
        final isDark = AppColors.isDark(ctx);
        final ink = AppColors.inkOf(ctx);
        final sub = AppColors.subOf(ctx);
        var restoring = false;

        return StatefulBuilder(
          builder: (sctx, setModalState) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pulihkan data dari akun?',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.45,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  cloud?.updatedAt != null ||
                          ref.read(authProvider).lastSyncAt != null
                      ? 'Dicadangkan $backupLabel'
                      : 'Belum ada cadangan terbaru di server',
                  style: TextStyle(fontSize: 14, color: sub),
                ),
                const SizedBox(height: 16),
                IosGroupedListCard(
                  radius: 18,
                  dividerIndent: 52,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.library_music_outlined, size: 21, color: ink),
                          const SizedBox(width: 14),
                          Text(
                            '$songCount lagu di Pustaka',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.clock, size: 21, color: ink),
                          const SizedBox(width: 14),
                          Text(
                            '$historyCount riwayat putar',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    'Data di ponsel ini tetap ada.',
                    style: TextStyle(fontSize: 14, color: sub),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          isDark ? Colors.white : const Color(0xFF101216),
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      shape: const StadiumBorder(),
                    ),
                    onPressed: restoring
                        ? null
                        : () async {
                            setModalState(() => restoring = true);
                            try {
                              if (cloud != null) {
                                await ref
                                    .read(libraryProvider.notifier)
                                    .restoreFromCloudSnapshot(cloud);
                              } else {
                                await ref
                                    .read(libraryProvider.notifier)
                                    .syncWithCloud();
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                showIosCenterHudToast(
                                  context,
                                  message: 'Data akun berhasil dipulihkan',
                                  icon: CupertinoIcons.checkmark_alt,
                                );
                              }
                            } catch (err) {
                              if (sctx.mounted) {
                                setModalState(() => restoring = false);
                              }
                              if (context.mounted) {
                                showIosCenterHudToast(
                                  context,
                                  message: err.toString(),
                                  icon: CupertinoIcons.exclamationmark_circle,
                                );
                              }
                            }
                          },
                    child: restoring
                        ? CupertinoActivityIndicator(
                            radius: 9,
                            color: isDark ? Colors.black : Colors.white,
                          )
                        : const Text(
                            'Pulihkan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: TextButton(
                    onPressed: restoring ? null : () => Navigator.pop(ctx),
                    child: Text(
                      'Nanti',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _outlineNavRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      leading: Icon(icon, size: 22, color: ink),
      title: Text(
        title,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 13.5, color: sub),
      ),
      trailing: Icon(CupertinoIcons.chevron_forward, color: sub.withAlpha(185), size: 17),
      onTap: onTap,
    );
  }

  Widget _accountSyncCard(
    BuildContext context, {
    required Color bg,
    required Color chromaticAccent,
    required Widget icon,
    required String title,
    required String subtitle,
    required String btnLabel,
    required VoidCallback onTap,
  }) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return LiquidGlassCard(
      radius: 22,
      tintColor: bg,
      chromaticAccent: chromaticAccent,
      padding: const EdgeInsets.fromLTRB(15, 16, 15, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 44, height: 44, child: FittedBox(child: icon)),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, color: ink, fontSize: 16),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 36,
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, height: 1.3, color: sub),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                foregroundColor: isDark ? Colors.black : Colors.white,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: onTap,
              child: Text(
                btnLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final auth = ref.watch(authProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final pill = AppColors.pillOf(context);
    final isDark = AppColors.isDark(context);
    final query = _searchCtrl.text.trim().toLowerCase();

    final searchMatches = query.isEmpty
        ? const <_SettingSearchEntry>[]
        : _searchIndex
            .where((e) =>
                e.title.toLowerCase().contains(query) ||
                e.keywords.toLowerCase().contains(query))
            .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            6,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: pill,
                borderRadius: BorderRadius.circular(999),
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: 15.5, color: ink),
                decoration: InputDecoration(
                  hintText: 'Cari pengaturan',
                  hintStyle: TextStyle(color: sub, fontSize: 15.5),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  prefixIcon: Icon(CupertinoIcons.search, size: 20, color: sub),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          icon: Icon(CupertinoIcons.clear_circled_solid, size: 18, color: sub),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 18),
            if (query.isNotEmpty) ...[
              IosGroupedListCard(
                radius: 20,
                dividerIndent: 52,
                children: searchMatches.isEmpty
                    ? [
                        ListTile(
                          title: Text('Tidak ada pengaturan untuk "$query"', style: TextStyle(color: sub)),
                        ),
                      ]
                    : searchMatches
                        .map(
                          (e) => _outlineNavRow(
                            context,
                            icon: e.icon,
                            title: e.title,
                            subtitle: 'Kategori: ${e.category}',
                            onTap: () => _open(e.screenBuilder()),
                          ),
                        )
                        .toList(),
              ),
            ] else ...[
              const IosSectionHeader(
                title: 'Akun dan sinkron',
                padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
              ),
              Row(
                children: [
                  Expanded(
                    child: _accountSyncCard(
                      context,
                      bg: isDark ? const Color(0x9928171B) : const Color(0xB8FDF1F2),
                      chromaticAccent: const Color(0xFFFF3B30),
                      icon: const YouTubeMusicLogoIcon(size: 34),
                      title: 'YouTube Music',
                      subtitle: 'Sinkronkan pustaka dan playlist',
                      btnLabel: auth.isSignedInGoogle ? 'Tersambung' : 'Masuk',
                      onTap: () => _open(
                        auth.isSignedInGoogle ? const ProfileScreen() : const YouTubeMusicLoginScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _accountSyncCard(
                      context,
                      bg: isDark ? const Color(0x9914271C) : const Color(0xB8EEF9F2),
                      chromaticAccent: const Color(0xFF1DB954),
                      icon: const SpotifyLogoIcon(size: 34),
                      title: 'Spotify',
                      subtitle: settings.spotifyConnected
                          ? (settings.spotifyDisplayName.isNotEmpty
                              ? settings.spotifyDisplayName
                              : 'Tersambung ke Pustaka')
                          : 'Bawa playlist kamu',
                      btnLabel: settings.spotifyConnected ? 'Kelola' : 'Hubungkan',
                      onTap: () => _open(const SpotifyConnectScreen()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              IosSectionHeader(
                title: 'Akun ${AppConfig.appName}',
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              ),
              if (auth.isSignedInGoogle && auth.user != null)
                IosGroupedListCard(
                  radius: 22,
                  dividerIndent: 56,
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      leading: ArchysUserAvatar(
                        name: auth.user!.displayName,
                        picture: auth.user!.picture,
                        size: 50,
                        showArchysBadge: true,
                      ),
                      title: Text(
                        auth.user!.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      subtitle: Text(
                        auth.user!.username.isNotEmpty
                            ? '@${auth.user!.username}'
                            : 'Belum ada username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: sub),
                      ),
                      trailing: Icon(
                        CupertinoIcons.chevron_forward,
                        color: sub.withAlpha(185),
                        size: 17,
                      ),
                      onTap: () => _open(const ProfileScreen()),
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: auth.isSyncing
                          ? CupertinoActivityIndicator(radius: 10, color: ink)
                          : Icon(
                              CupertinoIcons.cloud_upload,
                              size: 22,
                              color: ink,
                            ),
                      title: Text(
                        auth.isSyncing
                            ? 'Mencadangkan...'
                            : 'Cadangkan sekarang',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      subtitle: Text(
                        'Terakhir dicadangkan: ${formatIndonesianBackupTimestamp(auth.lastSyncAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: sub),
                      ),
                      trailing: Icon(
                        CupertinoIcons.chevron_forward,
                        color: sub.withAlpha(185),
                        size: 17,
                      ),
                      onTap: auth.isSyncing
                          ? null
                          : () async {
                              await ref
                                  .read(libraryProvider.notifier)
                                  .syncWithCloud();
                              if (!context.mounted) return;
                              showIosCenterHudToast(
                                context,
                                message: 'Cadangan akun tersinkron',
                                icon: CupertinoIcons.checkmark_alt,
                              );
                            },
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: Icon(
                        CupertinoIcons.arrow_counterclockwise_circle,
                        size: 22,
                        color: ink,
                      ),
                      title: Text(
                        'Pulihkan dari akun',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                      trailing: Icon(
                        CupertinoIcons.chevron_forward,
                        color: sub.withAlpha(185),
                        size: 17,
                      ),
                      onTap: () => _showRestoreFromAccountSheet(context),
                    ),
                  ],
                )
              else
                LiquidGlassCard(
                  radius: 22,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF111315),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: ArchysLogo(size: 28, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cadangan otomatis',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Playlist dan riwayat kamu tetap ada walau aplikasi dihapus.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.35,
                                    color: sub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppColors.borderOf(context),
                              width: 1.1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          onPressed: () async {
                            await showArchysAuthGateSheet(context, ref);
                          },
                          icon: const GoogleLogoIcon(size: 18),
                          label: Text(
                            'Masuk dengan Google',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              IosGroupedListCard(
                radius: 20,
                dividerIndent: 56,
                children: [
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.qrcode,
                    title: 'Sinkron dengan ${AppConfig.appName} PC',
                    subtitle: 'Hubungkan lewat kode QR',
                    onTap: () => showPcSyncQrSheet(context, ref),
                  ),
                  _outlineNavRow(
                    context,
                    icon: Icons.sensors_rounded,
                    title: 'Dengar bersama & transfer',
                    subtitle: 'Ruang putar real-time & ekspor pustaka JSON',
                    onTap: () => _showCrossDeviceSyncSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              IosGroupedListCard(
                radius: 22,
                dividerIndent: 56,
                children: [
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.settings,
                    title: 'Umum',
                    subtitle: 'Bahasa, filter konten, tab awal',
                    onTap: () => _open(const GeneralSettingsScreen()),
                  ),
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.play_fill,
                    title: 'Pemutaran',
                    subtitle: 'Audio, ekualiser, antrean, timer',
                    onTap: () => _open(const PlaybackSettingsScreen()),
                  ),
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.paintbrush,
                    title: 'Tampilan',
                    subtitle: 'Tema, warna, ikon, pemutar',
                    onTap: () => _open(const AppearanceSettingsScreen()),
                  ),
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.speedometer,
                    title: 'Performa',
                    subtitle: 'Efek, animasi, tes ponsel',
                    onTap: () => _open(const PerformanceSettingsScreen()),
                  ),
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.chat_bubble_text,
                    title: 'Lirik',
                    subtitle: 'Sumber, tampilan, terjemahan',
                    onTap: () => _open(const LyricsSettingsScreen()),
                  ),
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.device_phone_portrait,
                    title: 'Dynamic Island dan widget',
                    subtitle: 'Gaya, isi, posisi, widget',
                    onTap: () => _open(const DynamicIslandSettingsScreen()),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              IosGroupedListCard(
                radius: 22,
                dividerIndent: 56,
                children: [
                  _outlineNavRow(
                    context,
                    icon: Icons.storage_outlined,
                    title: 'Data',
                    subtitle: 'Unduhan, cache, cadangan, riwayat...',
                    onTap: () => _open(const DataSettingsScreen()),
                  ),
                  _outlineNavRow(
                    context,
                    icon: CupertinoIcons.info_circle,
                    title: 'Tentang Archys',
                    subtitle: 'Versi, pembaruan, lisensi',
                    onTap: () => _open(const AboutScreen()),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ABOUT SCREEN ("Tentang")
// ---------------------------------------------------------------------------
class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  String _updateStatus = 'Periksa pembaruan';
  bool _checking = false;

  Future<void> _checkUpdates() async {
    setState(() {
      _checking = true;
      _updateStatus = 'Memeriksa pembaruan...';
    });
    AppUpdateInfo? info;
    try {
      info = await ref.read(apiClientProvider).getAppUpdate();
    } catch (_) {
      info = null;
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _updateStatus = 'Periksa pembaruan';
    });

    if (info == null) {
      showIosCenterHudToast(
        context,
        message: 'Tidak dapat menghubungi server pembaruan saat ini.',
        icon: CupertinoIcons.exclamationmark_circle,
      );
      return;
    }

    final hasUpdate = info.isUpdateAvailable(
      AppConfig.appBuildCode,
      AppConfig.appVersion,
    );
    final hasAnnouncement = info.announcementEnabled &&
        (info.announcementTitle.isNotEmpty || info.announcementMessage.isNotEmpty);

    if (hasUpdate || hasAnnouncement) {
      await showAppUpdateModal(context, ref, info);
    } else {
      showIosCenterHudToast(
        context,
        message:
            '${AppConfig.appName} sudah versi terbaru\n(${AppConfig.appVersion} · Build ${AppConfig.appBuildCode}).',
        icon: Icons.check_rounded,
      );
    }
  }

  void _openLicensesScreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const OpenSourceLicensesScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            LiquidGlassCard(
              radius: 24,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
              child: Row(
                children: [
                  const ArchysHorizonLogo(size: 62),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Archys Music',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${AppConfig.appVersion} · ${AppConfig.appBuildTag}',
                          style: TextStyle(fontSize: 14.5, color: sub),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            IosGroupedListCard(
              radius: 22,
              dividerIndent: 52,
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  leading: _checking
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Icon(CupertinoIcons.cloud_download, color: ink, size: 22),
                  title: Text(
                    _updateStatus,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink),
                  ),
                  trailing: Icon(CupertinoIcons.chevron_forward, color: sub, size: 17),
                  onTap: _checking ? null : _checkUpdates,
                ),
                LiquidGlassSwitchTile(
                  secondary: Icon(CupertinoIcons.bell, color: ink, size: 22),
                  title: const Text('Beri tahu saat ada pembaruan'),
                  value: settings.notifyUpdates,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setNotifyUpdates(v),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              height: 310,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: border.withAlpha(140), width: 0.7),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [Color(0xFF0A0C10), Color(0xFF282D35), Color(0xFF151920)]
                      : const [Color(0xFF1C1F24), Color(0xFF9EA4AE), Color(0xFFF6F7F9)],
                ),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.matrix([
                        0.2126, 0.7152, 0.0722, 0, 0,
                        0.2126, 0.7152, 0.0722, 0, 0,
                        0.2126, 0.7152, 0.0722, 0, 0,
                        0, 0, 0, 0.45, 0,
                      ]),
                      child: Image.asset(
                        'assets/images/developer_avatar.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 145,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? [const Color(0xFF151920).withAlpha(0), const Color(0xFF151920).withAlpha(245)]
                              : [const Color(0xFFF6F7F9).withAlpha(0), const Color(0xFFF6F7F9).withAlpha(250)],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 22,
                    right: 132,
                    bottom: 24,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConfig.developerName,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: isDark ? Colors.white : const Color(0xFF111315),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pengembang',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white70 : const Color(0xFF4B525C),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    right: 20,
                    bottom: 20,
                    child: Container(
                      width: 96,
                      height: 96,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(color: Colors.black.withAlpha(56), blurRadius: 18, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: ClipOval(
                        child: Image.asset(
                          'assets/images/developer_avatar.jpg',
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const IosSectionHeader(title: 'Media sosial', padding: EdgeInsets.fromLTRB(6, 0, 6, 8)),
            IosGroupedListCard(
              radius: 22,
              dividerIndent: 56,
              children: [
                ListTile(
                  leading: TelegramLogoIcon(size: 22, color: ink),
                  title: Text('Telegram', style: TextStyle(fontWeight: FontWeight.w600, color: ink)),
                  trailing: Text(AppConfig.developerTelegram, style: TextStyle(color: sub, fontSize: 14)),
                  onTap: () => launchUrl(
                    Uri.parse('https://t.me/Iwanlapar'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                ListTile(
                  leading: InstagramLogoIcon(size: 22, color: ink),
                  title: Text('Instagram', style: TextStyle(fontWeight: FontWeight.w600, color: ink)),
                  trailing: Text(AppConfig.developerInstagram, style: TextStyle(color: sub, fontSize: 14)),
                  onTap: () => launchUrl(
                    Uri.parse('https://www.instagram.com/wtf.w4n_/'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                ListTile(
                  leading: TikTokLogoIcon(size: 22, color: ink),
                  title: Text('TikTok', style: TextStyle(fontWeight: FontWeight.w600, color: ink)),
                  trailing: Text(AppConfig.developerTikTok, style: TextStyle(color: sub, fontSize: 14)),
                  onTap: () => launchUrl(
                    Uri.parse('https://www.tiktok.com/@wtf.w4n_'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            LiquidGlassTap(
              onTap: () => launchUrl(
                Uri.parse(AppConfig.sourceRepoUrl),
                mode: LaunchMode.externalApplication,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : const Color(0xFF111315),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.favorite_rounded, size: 22, color: isDark ? Colors.black : Colors.white),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Traktir kopi',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.black : Colors.white,
                          ),
                        ),
                        Text(
                          'Dukung pengembang Archys',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.black54 : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            IosGroupedListCard(
              radius: 22,
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  title: Text('Lisensi sumber terbuka', style: TextStyle(fontWeight: FontWeight.w600, color: ink)),
                  trailing: Icon(CupertinoIcons.chevron_forward, color: sub, size: 17),
                  onTap: () => _openLicensesScreen(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LicenseEntry {
  final String name;
  final String license;
  final String detail;
  final String? url;

  const _LicenseEntry({
    required this.name,
    required this.license,
    required this.detail,
    this.url,
  });
}

class OpenSourceLicensesScreen extends StatelessWidget {
  const OpenSourceLicensesScreen({super.key});

  static const List<_LicenseEntry> _libraries = [
    _LicenseEntry(
      name: 'Flutter SDK & Engine (Skia / Impeller)',
      license: 'BSD-3-Clause',
      detail: 'Framework UI lintas platform beserta mesin grafis Impeller & Skia oleh tim Flutter & kontributor Google.',
      url: 'https://github.com/flutter/flutter',
    ),
    _LicenseEntry(
      name: 'AndroidX (Media3, ExoPlayer, WebKit & Core)',
      license: 'Apache-2.0',
      detail: 'Pustaka pemutar media AndroidX Media3 / ExoPlayer, kompatibilitas WebView, serta layanan latar belakang Android.',
      url: 'https://github.com/androidx/media',
    ),
    _LicenseEntry(
      name: 'Riverpod (flutter_riverpod)',
      license: 'MIT',
      detail: 'Manajemen state reaktif yang aman tipe untuk antrean putar, pustaka lagu, autentikasi, dan preferensi pengguna.',
      url: 'https://github.com/rrousselGit/riverpod',
    ),
    _LicenseEntry(
      name: 'just_audio & just_audio_background',
      license: 'MIT',
      detail: 'Mesin pemutaran audio Hi-Res rendah latensi dengan dukungan kontrol notifikasi lock screen & Android Auto.',
      url: 'https://github.com/ryanheise/just_audio',
    ),
    _LicenseEntry(
      name: 'audio_session',
      license: 'MIT',
      detail: 'Pengelolaan fokus audio iOS/Android, peralihan rute Bluetooth/DAC USB, dan interupsi telepon.',
      url: 'https://github.com/ryanheise/audio_session',
    ),
    _LicenseEntry(
      name: 'BackdropFilter & CustomPainter UI Pipeline',
      license: 'BSD-3-Clause',
      detail: 'Kompositing kaca buram adaptif GPU dengan tepi prismatik sudut ringan untuk bilah navigasi dan pemutar mini.',
      url: 'https://api.flutter.dev/flutter/widgets/BackdropFilter-class.html',
    ),
    _LicenseEntry(
      name: 'Dio HTTP Client',
      license: 'MIT',
      detail: 'Klien jaringan berkecepatan tinggi dengan intersepsi header, timeout adaptif, dan pemulihan koneksi.',
      url: 'https://github.com/cfug/dio',
    ),
    _LicenseEntry(
      name: 'cached_network_image',
      license: 'MIT',
      detail: 'Tembolok disk dan memori sampul album beresolusi tinggi.',
      url: 'https://github.com/Baseflow/flutter_cached_network_image',
    ),
    _LicenseEntry(
      name: 'palette_generator',
      license: 'BSD-3-Clause',
      detail: 'Ekstraksi warna dominan dari sampul lagu secara waktu nyata untuk penyesuaian nuansa pemutar.',
      url: 'https://pub.dev/packages/palette_generator',
    ),
    _LicenseEntry(
      name: 'shared_preferences & path_provider',
      license: 'BSD-3-Clause',
      detail: 'Penyimpanan preferensi lokal serta direktori tembolok dan file audio luring.',
      url: 'https://github.com/flutter/packages',
    ),
    _LicenseEntry(
      name: 'google_fonts',
      license: 'Apache-2.0',
      detail: 'Pemuatan tipografi terbuka dari repositori Google Fonts.',
      url: 'https://github.com/material-foundation/flutter-packages',
    ),
    _LicenseEntry(
      name: 'webview_flutter (Android & WKWebView)',
      license: 'BSD-3-Clause',
      detail: 'Kontainer penayangan video musik YouTube tersinkronisasi dan login akun Google aman.',
      url: 'https://github.com/flutter/packages',
    ),
    _LicenseEntry(
      name: 'share_plus, url_launcher & app_links',
      license: 'BSD-3-Clause',
      detail: 'Berbagi lagu dan tautan, peluncuran tautan eksternal, dan penanganan deep link universal.',
      url: 'https://github.com/fluttercommunity/plus_plugins',
    ),
    _LicenseEntry(
      name: 'flutter_animate & shimmer',
      license: 'MIT',
      detail: 'Animasi transisi halus dan kerangka pemuatan konten.',
      url: 'https://pub.dev/packages/flutter_animate',
    ),
  ];

  static const List<_LicenseEntry> _icons = [
    _LicenseEntry(
      name: 'Cupertino Icons',
      license: 'MIT',
      detail: 'Set ikon sistem bergaya iOS oleh tim Flutter.',
      url: 'https://github.com/flutter/cupertino_icons',
    ),
    _LicenseEntry(
      name: 'Material Symbols & Rounded Icons',
      license: 'Apache-2.0',
      detail: 'Set ikon vektor resmi oleh Google Material Design.',
      url: 'https://github.com/google/material-design-icons',
    ),
  ];

  static const List<_LicenseEntry> _fonts = [
    _LicenseEntry(
      name: 'Plus Jakarta Sans',
      license: 'OFL-1.1',
      detail: 'Tipografi antarmuka utama Archys di bawah SIL Open Font License 1.1.',
      url: 'https://fonts.google.com/specimen/Plus+Jakarta+Sans',
    ),
    _LicenseEntry(
      name: 'Inter',
      license: 'OFL-1.1',
      detail: 'Font UI berkejelasan tinggi oleh Rasmus Andersson.',
      url: 'https://fonts.google.com/specimen/Inter',
    ),
    _LicenseEntry(
      name: 'Nunito',
      license: 'OFL-1.1',
      detail: 'Font sans-serif membulat untuk tampilan lirik opsional.',
      url: 'https://fonts.google.com/specimen/Nunito',
    ),
    _LicenseEntry(
      name: 'Figtree',
      license: 'OFL-1.1',
      detail: 'Font geometris bersih oleh Erik Kennedy.',
      url: 'https://fonts.google.com/specimen/Figtree',
    ),
    _LicenseEntry(
      name: 'JetBrains Mono',
      license: 'OFL-1.1',
      detail: 'Font monospasi untuk kode penyandingan dan notasi teknis.',
      url: 'https://fonts.google.com/specimen/JetBrains+Mono',
    ),
  ];

  static const List<_LicenseEntry> _models = [
    _LicenseEntry(
      name: 'InnerTube Client & Music Video Segment Sync',
      license: 'Apache-2.0',
      detail: 'Resolusi katalog YouTube Music, pencarian video musik otomatis, dan penyelarasan waktu pemutaran.',
      url: AppConfig.sourceRepoUrl,
    ),
    _LicenseEntry(
      name: 'LRCLIB Synced Lyrics Schema',
      license: 'MIT',
      detail: 'Dukungan penguraian lirik LRC baris dan kata demi kata dari repositori terbuka LRCLIB.',
      url: 'https://lrclib.net',
    ),
    _LicenseEntry(
      name: 'Romanization & Chord Transposition Engine',
      license: 'Apache-2.0',
      detail: 'Transliterasi lirik Jepang/Korea serta penghitungan kunci akor musik waktu nyata.',
    ),
  ];

  void _showLicenseDetail(BuildContext context, _LicenseEntry entry) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);

    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.name,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Lisensi: ${entry.license}',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.iosBlue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              entry.detail,
              style: TextStyle(fontSize: 14, height: 1.48, color: sub),
            ),
            if (entry.url != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    launchUrl(
                      Uri.parse(entry.url!),
                      mode: LaunchMode.externalApplication,
                    );
                  },
                  child: const Text(
                    'Buka Tautan Lisensi',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _licenseGroup(BuildContext context, List<_LicenseEntry> items) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return IosGroupedListCard(
      radius: 22,
      dividerIndent: 18,
      children: items
          .map(
            (e) => InkWell(
              onTap: () => _showLicenseDetail(context, e),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.name,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            e.license,
                            style: TextStyle(fontSize: 13, color: sub),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      CupertinoIcons.chevron_forward,
                      size: 16,
                      color: sub.withAlpha(185),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppColors.subOf(context);
    final ink = AppColors.inkOf(context);
    final topPad = MediaQuery.of(context).padding.top;

    return Scaffold(
      body: SubscreenMiniPlayerLayer(
        child: Stack(
          children: [
            ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                topPad + 64,
                16,
                MediaQuery.of(context).padding.bottom + 156,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 20),
                  child: Text(
                    '${AppConfig.appName} memakai karya sumber terbuka berikut, masing-masing dengan lisensinya sendiri.',
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.48,
                      color: sub,
                    ),
                  ),
                ),
                const IosSectionHeader(
                  title: 'Pustaka',
                  padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
                ),
                _licenseGroup(context, _libraries),
                const SizedBox(height: 22),
                const IosSectionHeader(
                  title: 'Ikon',
                  padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
                ),
                _licenseGroup(context, _icons),
                const SizedBox(height: 22),
                const IosSectionHeader(
                  title: 'Font',
                  padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
                ),
                _licenseGroup(context, _fonts),
                const SizedBox(height: 22),
                const IosSectionHeader(
                  title: 'Model dan data',
                  padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
                ),
                _licenseGroup(context, _models),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    'YouTube dan YouTube Music adalah merek dagang Google LLC. Spotify adalah merek dagang Spotify AB. Apple Music dan Shazam adalah merek dagang Apple Inc. Telegram dan TikTok adalah merek dagang pemiliknya masing-masing. ${AppConfig.appName} tidak berafiliasi dengan, atau didukung oleh, pemilik merek tersebut.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.48,
                      color: sub,
                    ),
                  ),
                ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LiquidGlassTopEdgeBar(
                softFadeMask: true,
                padding: EdgeInsets.fromLTRB(8, topPad + 6, 16, 12),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(CupertinoIcons.chevron_back, color: ink),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Lisensi sumber terbuka',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

