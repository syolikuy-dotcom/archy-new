import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../services/api_client.dart';
import '../../services/device_permissions_service.dart';
import '../../services/integrations_service.dart';
import '../../state/auth_provider.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/dynamic_island.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/subscreen_mini_player.dart';
import 'auth_screen.dart';
import 'settings_subscreens.dart' show showAuvalysOptionPicker;

Widget _advLeadingIcon(BuildContext context, IconData icon) =>
    Icon(icon, size: 21, color: AppColors.inkOf(context));

Widget _advNavTile(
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
    leading: _advLeadingIcon(context, icon),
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

Widget _advSectionCard(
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
// 5. LIRIK
// ---------------------------------------------------------------------------
class LyricsSettingsScreen extends ConsumerWidget {
  const LyricsSettingsScreen({super.key});

  String _alignLabel(String a) => switch (a) {
        'center' => 'Tengah',
        'right' => 'Kanan',
        _ => 'Kiri',
      };

  void _openSourceOrderSheet(BuildContext context, WidgetRef ref) {
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, mRef, _) {
          final order = List<String>.from(mRef.watch(settingsProvider.select((s) => s.lyricsSourceOrder)));
          final ink = AppColors.inkOf(ctx);
          final sub = AppColors.subOf(ctx);
          return Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Urutan sumber lirik', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text('Seret untuk mengurutkan prioritas sumber lirik.', style: TextStyle(fontSize: 13, color: sub)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 240,
                  child: ReorderableListView.builder(
                    itemCount: order.length,
                    onReorder: (oldIdx, newIdx) {
                      var nIdx = newIdx;
                      if (nIdx > oldIdx) nIdx--;
                      final item = order.removeAt(oldIdx);
                      order.insert(nIdx, item);
                      mRef.read(settingsProvider.notifier).setLyricsSourceOrder(order);
                    },
                    itemBuilder: (_, i) => ListTile(
                      key: ValueKey('src_${order[i]}'),
                      leading: Text('${i + 1}', style: GoogleFonts.jetBrainsMono(fontWeight: FontWeight.w700, color: sub)),
                      title: Text(order[i], style: TextStyle(fontWeight: FontWeight.w600, color: ink)),
                      trailing: Icon(Icons.drag_handle_rounded, color: sub),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Lirik')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            _advSectionCard(
              context,
              header: 'Sumber lirik',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.chat_bubble_text,
                  title: 'Pilih sumber',
                  trailingValue: st.lyricsSourceName,
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Pilih sumber',
                      current: st.lyricsSourceName,
                      options: kLyricsSources
                          .map((s) => (value: s, label: s, subtitle: null))
                          .toList(),
                    );
                    if (picked != null) await n.setLyricsSourceName(picked);
                  },
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.chat_bubble_text,
                  title: 'Urutan sumber',
                  subtitle: 'Seret untuk mengurutkan. Jika setara, sumber teratas dipakai.',
                  onTap: () => _openSourceOrderSheet(context, ref),
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Tampilan lirik',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.chat_bubble_text,
                  title: 'Ukuran teks',
                  trailingValue: '${st.lyricsFontSize.round()} sp',
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<double>(
                      context,
                      title: 'Ukuran teks',
                      current: st.lyricsFontSize,
                      options: const [
                        (value: 18.0, label: '18 sp (Kecil)', subtitle: null),
                        (value: 22.0, label: '22 sp (Sedang)', subtitle: null),
                        (value: 24.0, label: '24 sp (Standar)', subtitle: null),
                        (value: 28.0, label: '28 sp (Besar)', subtitle: null),
                        (value: 32.0, label: '32 sp (Ekstra Besar)', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setLyricsFontSize(picked);
                  },
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.chat_bubble_text,
                  title: 'Spasi baris',
                  trailingValue: st.lyricsLineSpacing.toStringAsFixed(1),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<double>(
                      context,
                      title: 'Spasi baris',
                      current: st.lyricsLineSpacing,
                      options: const [
                        (value: 1.0, label: '1.0 (Rapat)', subtitle: null),
                        (value: 1.2, label: '1.2 (Standar)', subtitle: null),
                        (value: 1.4, label: '1.4 (Lega)', subtitle: null),
                        (value: 1.6, label: '1.6 (Lebar)', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setLyricsLineSpacing(picked);
                  },
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.chat_bubble_text,
                  title: 'Posisi teks',
                  trailingValue: _alignLabel(st.lyricsAlignment),
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Posisi teks',
                      current: st.lyricsAlignment,
                      options: const [
                        (value: 'left', label: 'Kiri', subtitle: null),
                        (value: 'center', label: 'Tengah', subtitle: null),
                        (value: 'right', label: 'Kanan', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setLyricsAlignment(picked);
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble_text),
                  title: const Text('Buramkan baris lain'),
                  value: st.lyricsBlurOtherLines,
                  onChanged: n.setLyricsBlurOtherLines,
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble_text),
                  title: const Text('Posisi baris sesuai penyanyi'),
                  subtitle: const Text('Untuk duet dan vokal latar'),
                  value: st.lyricsSingerPositionSync,
                  onChanged: n.setLyricsSingerPositionSync,
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble_text),
                  title: const Text('Ketuk baris untuk melompat ke sana'),
                  value: st.lyricsTapToSeek,
                  onChanged: n.setLyricsTapToSeek,
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble_text),
                  title: const Text('Gulir otomatis'),
                  value: st.lyricsAutoScroll,
                  onChanged: n.setLyricsAutoScroll,
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble_text),
                  title: const Text('Sembunyikan bilah status di layar penuh'),
                  value: st.lyricsHideStatusBarFullscreen,
                  onChanged: n.setLyricsHideStatusBarFullscreen,
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Pemutar dan layar kunci',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble_text),
                  title: const Text('Lirik kecil di pemutar'),
                  value: st.lyricsMiniOnPlayer,
                  onChanged: n.setLyricsMiniOnPlayer,
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.lock),
                  title: const Text('Lirik di layar kunci'),
                  subtitle: const Text('Muncul saat layar menyala dan lagu diputar'),
                  value: st.lockScreenLyricsEnabled,
                  onChanged: n.setLockScreenLyricsEnabled,
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Terjemahan dan romanisasi',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, Icons.translate_rounded),
                  title: const Text('Terjemahan lirik'),
                  value: st.aiTranslateLyrics,
                  onChanged: n.setAiTranslateLyrics,
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, Icons.abc_rounded),
                  title: const Text('Romanisasi lirik'),
                  value: st.romanizeLyrics,
                  onChanged: n.setRomanizeLyrics,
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
// 6. DYNAMIC ISLAND DAN WIDGET
// ---------------------------------------------------------------------------
class DynamicIslandSettingsScreen extends ConsumerWidget {
  const DynamicIslandSettingsScreen({super.key});

  String _colorLabel(int v) => switch (v) {
        0 => 'Otomatis',
        0xFFFFFFFF => 'Putih',
        0xFF007AFF => 'Biru iOS',
        0xFF34C759 => 'Hijau',
        0xFFFF9500 => 'Oranye',
        _ => 'Warna sampul',
      };

  Future<int?> _pickColor(BuildContext context, String title, int cur) {
    return showAuvalysOptionPicker<int>(
      context,
      title: title,
      current: cur,
      options: const [
        (value: 0, label: 'Otomatis (Warna sampul)', subtitle: null),
        (value: 0xFFFFFFFF, label: 'Putih', subtitle: null),
        (value: 0xFF007AFF, label: 'Biru iOS', subtitle: null),
        (value: 0xFF34C759, label: 'Hijau', subtitle: null),
        (value: 0xFFFF9500, label: 'Oranye', subtitle: null),
      ],
    );
  }

  void _showWidgetPicker(BuildContext context, WidgetRef ref) {
    showAuvalysOptionPicker<String>(
      context,
      title: 'Ukuran widget',
      current: ref.read(settingsProvider).pinnedWidgetSize,
      options: const [
        (value: '4x2', label: '4×2', subtitle: null),
        (value: '2x2', label: '2×2', subtitle: null),
        (value: '4x1', label: '4×1', subtitle: null),
        (value: '2x4', label: '2×4', subtitle: null),
        (value: '1x1', label: '1×1', subtitle: null),
      ],
    ).then((picked) async {
      if (picked != null) {
        await ref.read(settingsProvider.notifier).setPinnedWidgetSize(picked);
        final res = await ref
            .read(devicePermissionsProvider.notifier)
            .requestPinHomeWidget(picked);
        if (context.mounted) {
          final sizeLabel = picked.replaceAll('x', '×');
          final msg = res['requested'] == true
              ? 'Konfirmasi untuk memasang widget Archys $sizeLabel di layar utama'
              : 'Widget $sizeLabel siap — tekan lama layar utama lalu pilih Widget > Archys';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg)),
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final perms = ref.watch(devicePermissionsProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);

    final presets = const [
      (p: DynamicIslandPreset.classicBlack, label: 'iPhone'),
      (p: DynamicIslandPreset.ultraGlass, label: 'Kaca'),
      (p: DynamicIslandPreset.dynamicCover, label: 'Berwarna'),
      (p: DynamicIslandPreset.minimalLight, label: 'Minimal'),
    ];

    Widget sliderRow(IconData icon, String title, String valLabel, double value, double min, double max, ValueChanged<double> onChanged) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(padding: const EdgeInsets.only(top: 6), child: _advLeadingIcon(context, icon)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                  const SizedBox(height: 2),
                  Text(valLabel, style: TextStyle(fontSize: 13, color: sub)),
                  LiquidGlassRangeSlider(value: value.clamp(min, max), min: min, max: max, compact: true, onChanged: onChanged),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Dynamic Island dan widget')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            _advSectionCard(
              context,
              header: 'Dynamic Island',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.device_phone_portrait),
                  title: const Text('Tampilkan Dynamic Island'),
                  subtitle: const Text('Musik tetap terlihat saat kamu di aplikasi lain'),
                  value: st.dynamicIslandEnabled,
                  onChanged: n.setDynamicIslandEnabled,
                ),
                _advNavTile(
                  context,
                  icon: perms.overlayGranted ? CupertinoIcons.checkmark_circle : CupertinoIcons.xmark,
                  title: 'Tampilkan di atas aplikasi lain',
                  subtitle: perms.overlayGranted
                      ? 'Diizinkan untuk tampil di luar aplikasi.'
                      : 'Belum diizinkan. Ketuk untuk mengizinkan.',
                  onTap: () => ref.read(devicePermissionsProvider.notifier).requestOverlayPermission(),
                ),
              ],
            ),
            const IosSectionHeader(title: 'Preset', padding: EdgeInsets.fromLTRB(6, 0, 6, 8)),
            IosGroupedListCard(
              radius: 20,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('iPhone', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                      Text('Ketuk untuk menerapkan', style: TextStyle(fontSize: 13, color: sub)),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: presets.map((item) {
                            final sel = st.dynamicIslandPreset == item.p;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () => n.setDynamicIslandPreset(item.p),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? (isDark ? Colors.white.withAlpha(34) : Colors.black.withAlpha(24))
                                        : AppColors.pillOf(context),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(item.label, style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const IosSectionHeader(title: 'Pratinjau', padding: EdgeInsets.fromLTRB(6, 0, 6, 8)),
            const DynamicIslandSettingsPreviewCard(),
            const SizedBox(height: 18),
            _advSectionCard(
              context,
              header: 'Tampilan',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.paintbrush,
                  title: 'Gaya',
                  subtitle: st.diStyleMode == 'kaca' ? 'Kaca' : 'Klasik',
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Gaya',
                      current: st.diStyleMode,
                      options: const [
                        (value: 'kapsul', label: 'Klasik', subtitle: null),
                        (value: 'kaca', label: 'Kaca', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setDiStyleMode(picked);
                  },
                ),
                sliderRow(CupertinoIcons.crop, 'Kelengkungan sudut', '${st.diCornerRadiusPct}%', st.diCornerRadiusPct.toDouble(), 0, 100, (v) => n.setDiCornerRadiusPct(v.round())),
                sliderRow(CupertinoIcons.circle_lefthalf_fill, 'Opasitas', '${st.diOpacityPct}%', st.diOpacityPct.toDouble(), 30, 100, (v) => n.setDiOpacityPct(v.round())),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.paintbrush,
                  title: 'Warna teks',
                  subtitle: _colorLabel(st.diTextColorValue),
                  onTap: () async {
                    final c = await _pickColor(context, 'Warna teks', st.diTextColorValue);
                    if (c != null) await n.setDiTextColorValue(c);
                  },
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.paintbrush,
                  title: 'Warna aksen',
                  subtitle: '${_colorLabel(st.dynamicIslandAccentValue)} · Equalizer, bilah progres, dan pendar',
                  onTap: () async {
                    final c = await _pickColor(context, 'Warna aksen', st.dynamicIslandAccentValue);
                    if (c != null) await n.setDynamicIslandAccentValue(c);
                  },
                ),
                sliderRow(CupertinoIcons.crop, 'Tebal garis tepi', st.diBorderWidth <= 0.85 ? 'Otomatis' : '${st.diBorderWidth.toStringAsFixed(1)} dp', st.diBorderWidth, 0.0, 3.0, n.setDiBorderWidth),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.paintbrush,
                  title: 'Warna garis tepi',
                  subtitle: _colorLabel(st.diBorderColorValue),
                  onTap: () async {
                    final c = await _pickColor(context, 'Warna garis tepi', st.diBorderColorValue);
                    if (c != null) await n.setDiBorderColorValue(c);
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.sparkles),
                  title: const Text('Pendar'),
                  subtitle: const Text('Cahaya lembut di sekitar kartu'),
                  value: st.diGlowEnabled,
                  onChanged: n.setDiGlowEnabled,
                ),
                sliderRow(CupertinoIcons.slider_horizontal_3, 'Intensitas pendar', '${st.diGlowIntensityPct}%', st.diGlowIntensityPct.toDouble(), 0, 100, (v) => n.setDiGlowIntensityPct(v.round())),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.paintbrush,
                  title: 'Warna pendar',
                  subtitle: _colorLabel(st.diGlowColorValue),
                  onTap: () async {
                    final c = await _pickColor(context, 'Warna pendar', st.diGlowColorValue);
                    if (c != null) await n.setDiGlowColorValue(c);
                  },
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.circle,
                  title: 'Bentuk sampul',
                  subtitle: st.diCoverShape == 'bulat' ? 'Lingkaran' : 'Persegi membulat',
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Bentuk sampul',
                      current: st.diCoverShape,
                      options: const [
                        (value: 'kotak', label: 'Persegi membulat', subtitle: null),
                        (value: 'bulat', label: 'Lingkaran', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setDiCoverShape(picked);
                  },
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Kapsul ringkas',
              children: [
                sliderRow(CupertinoIcons.arrow_up_left_arrow_down_right, 'Lebar', '${st.diCompactWidthDp} dp', st.diCompactWidthDp.toDouble(), 140, 240, (v) => n.setDiCompactWidthDp(v.round())),
                sliderRow(CupertinoIcons.slider_horizontal_3, 'Tinggi', '${st.diCompactHeightDp} dp', st.diCompactHeightDp.toDouble(), 28, 52, (v) => n.setDiCompactHeightDp(v.round())),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.waveform_path,
                  title: 'Posisi',
                  subtitle: st.dynamicIslandPosition == 'notch' ? 'Menyatu Status' : 'Mengambang',
                  onTap: () => n.setDynamicIslandPosition(st.dynamicIslandPosition == 'notch' ? 'below' : 'notch'),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.chat_bubble,
                  title: 'Isi',
                  subtitle: st.diCompactContent == 'minimal' ? 'Minimal' : 'Sampul dan equalizer',
                  onTap: () => n.setDiCompactContent(st.diCompactContent == 'minimal' ? 'lengkap' : 'minimal'),
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.chat_bubble),
                  title: const Text('Sesuaikan lirik dengan kamera'),
                  value: st.diMatchLyricsWithCamera,
                  onChanged: n.setDiMatchLyricsWithCamera,
                ),
                sliderRow(CupertinoIcons.slider_horizontal_3, 'Lebar celah kamera', '${st.diCameraGapDp} dp', st.diCameraGapDp.toDouble(), 16, 64, (v) => n.setDiCameraGapDp(v.round())),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.waveform,
                  title: 'Gaya equalizer',
                  subtitle: st.diEqStyle == 'gelombang' ? 'Batang' : 'Gelombang halus',
                  onTap: () => n.setDiEqStyle(st.diEqStyle == 'gelombang' ? 'titik' : 'gelombang'),
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Kartu diperluas',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.square_grid_2x2,
                  title: 'Tata letak',
                  subtitle: st.diExpandedLayout == 'kompak' ? 'Ringkas' : 'Kartu',
                  onTap: () => n.setDiExpandedLayout(st.diExpandedLayout == 'kompak' ? 'standar' : 'kompak'),
                ),
                sliderRow(CupertinoIcons.arrow_up_left_arrow_down_right, 'Lebar kartu', '${st.diExpandedWidthDp} dp', st.diExpandedWidthDp.toDouble(), 280, 400, (v) => n.setDiExpandedWidthDp(v.round())),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.crop),
                  title: const Text('Sudut sama dengan kapsul'),
                  value: st.diExpandedMatchCorner,
                  onChanged: n.setDiExpandedMatchCorner,
                ),
                sliderRow(CupertinoIcons.circle, 'Ukuran sampul', '${st.diExpandedCoverPct}%', st.diExpandedCoverPct.toDouble(), 70, 130, (v) => n.setDiExpandedCoverPct(v.round())),
                sliderRow(CupertinoIcons.chat_bubble, 'Ukuran teks', '${st.diExpandedTextPct}%', st.diExpandedTextPct.toDouble(), 75, 125, (v) => n.setDiExpandedTextPct(v.round())),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.music_note),
                  title: const Text('Tampilkan lirik'),
                  value: st.dynamicIslandShowLyrics,
                  onChanged: n.setDynamicIslandShowLyrics,
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Perilaku',
              children: [
                sliderRow(CupertinoIcons.timer, 'Ciutkan setelah', '${st.diAutoCollapseSec} dtk', st.diAutoCollapseSec.toDouble(), 2, 15, (v) => n.setDiAutoCollapseSec(v.round())),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.device_phone_portrait,
                  title: 'Ketuk kapsul',
                  subtitle: st.diTapAction == 'perluas' ? 'Perluas' : 'Buka pemutar',
                  onTap: () => n.setDiTapAction(st.diTapAction == 'perluas' ? 'buka_pemutar' : 'perluas'),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.equal,
                  title: 'Tekan lama kapsul',
                  subtitle: st.diLongPressAction == 'seret' ? 'Seret untuk memindahkan' : 'Buka pemutar',
                  onTap: () => n.setDiLongPressAction(st.diLongPressAction == 'seret' ? 'buka_pemutar' : 'seret'),
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.slider_horizontal_3),
                  title: const Text('Umpan balik getar'),
                  value: st.hapticsEnabled,
                  onChanged: n.setHapticsEnabled,
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Posisi dan ukuran',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.device_phone_portrait,
                  title: 'Atur di layar',
                  subtitle: 'Seret ke tempat yang kamu mau',
                  onTap: () => showDynamicIslandCalibratorModal(context, ref),
                ),
                sliderRow(CupertinoIcons.equal, 'Geser halus ke samping', '${st.diHorizontalShiftDp.round()} dp', st.diHorizontalShiftDp, -60, 60, n.setDiHorizontalShiftDp),
                sliderRow(CupertinoIcons.slider_horizontal_3, 'Jarak dari bilah status', '${st.diTopGapDp.round()} dp', st.diTopGapDp, 0, 32, n.setDiTopGapDp),
                sliderRow(CupertinoIcons.device_phone_portrait, 'Ukuran', '${(st.dynamicIslandScale * 100).round()}%', st.dynamicIslandScale, 0.8, 1.25, n.setDynamicIslandScale),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.device_phone_portrait,
                  title: 'Pas ke kamera depan',
                  subtitle: 'Menempatkannya tepat di lubang kamera',
                  onTap: () => showDynamicIslandCalibratorModal(context, ref),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.refresh,
                  title: 'Atur ulang posisi',
                  subtitle: 'Kembali ke tengah, di bawah bilah status',
                  onTap: () async {
                    await n.resetDynamicIslandLayout();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Posisi Dynamic Island diatur ulang')),
                      );
                    }
                  },
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Gestur',
              children: [
                ListTile(
                  leading: _advLeadingIcon(context, CupertinoIcons.hand_raised),
                  title: const Text('Usap kapsul ke atas untuk menyembunyikannya sampai lagu berikutnya.'),
                ),
                ListTile(
                  leading: _advLeadingIcon(context, CupertinoIcons.device_phone_portrait),
                  title: const Text('Usap kartu ke atas untuk menutupnya. Ketuk sampul untuk membuka Archys.'),
                ),
              ],
            ),
            IosGroupedListCard(
              radius: 20,
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.refresh,
                  title: 'Atur ulang semua',
                  subtitle: 'Semua pengaturan Dynamic Island',
                  onTap: () async {
                    await n.resetAllDynamicIslandGesturesAndDefaults();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Semua pengaturan Dynamic Island direset')),
                      );
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
            _advSectionCard(
              context,
              header: 'Widget',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.square_grid_3x2,
                  title: 'Tambah widget',
                  trailingValue: st.pinnedWidgetSize.replaceAll('x', '×'),
                  onTap: () => _showWidgetPicker(context, ref),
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
// 7. DATA
// ---------------------------------------------------------------------------
class DataSettingsScreen extends ConsumerStatefulWidget {
  const DataSettingsScreen({super.key});

  @override
  ConsumerState<DataSettingsScreen> createState() => _DataSettingsScreenState();
}

class _DataSettingsScreenState extends ConsumerState<DataSettingsScreen> {
  int _songCacheBytes = 0;
  int _imageCacheBytes = 0;
  bool _mergingHistory = false;

  @override
  void initState() {
    super.initState();
    _scanCacheSize();
  }

  bool _isSongCacheFile(String path) => MusicApiClient.isSongCacheFile(path);

  bool _isImageCacheFile(String path) => MusicApiClient.isImageCacheFile(path);

  void _refreshCacheSoon() {
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _scanCacheSize();
    });
  }

  Future<void> _scanCacheSize() async {
    try {
      final tmpDir = await getTemporaryDirectory();
      final supDir = await getApplicationSupportDirectory();
      var songBytes = 0;
      var imgBytes = 0;
      for (final root in [tmpDir, supDir]) {
        if (!await root.exists()) continue;
        await for (final f in root.list(recursive: true, followLinks: false)) {
          if (f is File) {
            final len = await f.length();
            if (_isSongCacheFile(f.path)) {
              songBytes += len;
            } else if (_isImageCacheFile(f.path)) {
              imgBytes += len;
            }
          }
        }
      }
      if (mounted) {
        setState(() {
          _songCacheBytes = songBytes;
          _imageCacheBytes = imgBytes;
        });
      }
    } catch (_) {}
  }

  Future<void> _clearCacheCategory({required bool song}) async {
    try {
      final tmpDir = await getTemporaryDirectory();
      final supDir = await getApplicationSupportDirectory();
      for (final root in [tmpDir, supDir]) {
        if (!await root.exists()) continue;
        await for (final f in root.list(recursive: true, followLinks: false)) {
          if (f is File) {
            final match = song ? _isSongCacheFile(f.path) : _isImageCacheFile(f.path);
            if (match) {
              try {
                await f.delete();
              } catch (_) {}
            }
          }
        }
      }
    } catch (_) {}
    if (!song) {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    }
    await _scanCacheSize();
  }

  String _fmtBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} kB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  Future<void> _showTextImportDialog(String title, String hint, Future<int> Function(String) onImport) async {
    final ctrl = TextEditingController();
    await showArchysGlassDialog<void>(
      context: context,
      title: Text(title),
      content: TextField(
        controller: ctrl,
        maxLines: 5,
        decoration: InputDecoration(hintText: hint),
      ),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(
          onPressed: () async {
            final raw = ctrl.text.trim();
            if (raw.isEmpty) return;
            Navigator.pop(ctx);
            try {
              final count = await onImport(raw);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Berhasil mengimpor $count item')),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
              }
            }
          },
          child: const Text('Impor'),
        ),
      ],
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final lib = ref.read(libraryProvider.notifier);
    final auth = ref.watch(authProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Data')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.of(context).padding.bottom + 156,
          ),
          children: [
            _advSectionCard(
              context,
              header: 'Unduhan',
              children: [
                FutureBuilder<int>(
                  future: lib.getDownloadedBytes(),
                  builder: (_, snap) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                    leading: _advLeadingIcon(context, CupertinoIcons.tray_full),
                    title: Text('Lagu yang diunduh', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                    trailing: Text(_fmtBytes(snap.data ?? 0), style: TextStyle(fontSize: 13.5, color: sub)),
                  ),
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.arrow_down_to_line),
                  title: const Text('Unduh lagu yang kamu sukai'),
                  value: st.autoDownloadLiked,
                  onChanged: n.setAutoDownloadLiked,
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.trash,
                  title: 'Hapus semua unduhan',
                  onTap: () async {
                    await lib.clearAllDownloads();
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Semua unduhan dihapus')),
                      );
                    }
                  },
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Cache lagu',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.cloud),
                  title: const Text('Pakai cache lagu'),
                  value: st.songCacheEnabled,
                  onChanged: (v) async {
                    await n.setSongCacheEnabled(v);
                    _refreshCacheSoon();
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 6), child: _advLeadingIcon(context, CupertinoIcons.cloud)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Batas cache lagu', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                            Text('${(st.songCacheLimitMb / 1024).toStringAsFixed(1)} GB', style: TextStyle(fontSize: 13, color: sub)),
                            LiquidGlassRangeSlider(
                              min: 256,
                              max: 4096,
                              compact: true,
                              value: st.songCacheLimitMb.toDouble().clamp(256, 4096),
                              onChanged: (v) {
                                n.setSongCacheLimitMb(v.round());
                                _refreshCacheSoon();
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: st.songCacheLimitMb > 0
                                      ? (_songCacheBytes / (st.songCacheLimitMb * 1024 * 1024)).clamp(0.0, 1.0)
                                      : 0.0,
                                  minHeight: 3,
                                  backgroundColor: AppColors.borderOf(context).withAlpha(110),
                                  valueColor: AlwaysStoppedAnimation<Color>(ink),
                                ),
                              ),
                            ),
                            Text('${_fmtBytes(_songCacheBytes)} / ${(st.songCacheLimitMb / 1024).toStringAsFixed(1)} GB', style: TextStyle(fontSize: 12.5, color: sub)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.line_horizontal_3_decrease,
                  title: 'Hapus cache lagu',
                  onTap: () async {
                    await _clearCacheCategory(song: true);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cache lagu dibersihkan')),
                      );
                    }
                  },
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Cache gambar',
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 6), child: _advLeadingIcon(context, CupertinoIcons.search)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Batas cache gambar', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: ink)),
                            Text('${st.imageCacheLimitMb} MB', style: TextStyle(fontSize: 13, color: sub)),
                            LiquidGlassRangeSlider(
                              min: 100,
                              max: 1500,
                              compact: true,
                              value: st.imageCacheLimitMb.toDouble().clamp(100, 1500),
                              onChanged: (v) {
                                n.setImageCacheLimitMb(v.round());
                                _refreshCacheSoon();
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: st.imageCacheLimitMb > 0
                                      ? (_imageCacheBytes / (st.imageCacheLimitMb * 1024 * 1024)).clamp(0.0, 1.0)
                                      : 0.0,
                                  minHeight: 3,
                                  backgroundColor: AppColors.borderOf(context).withAlpha(110),
                                  valueColor: AlwaysStoppedAnimation<Color>(ink),
                                ),
                              ),
                            ),
                            Text('${_fmtBytes(_imageCacheBytes)} / ${st.imageCacheLimitMb} MB', style: TextStyle(fontSize: 12.5, color: sub)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.line_horizontal_3_decrease,
                  title: 'Hapus cache gambar',
                  onTap: () async {
                    await _clearCacheCategory(song: false);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cache gambar dibersihkan')),
                      );
                    }
                  },
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Cadangan dan impor',
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.cloud_upload,
                  title: 'Cadangan',
                  onTap: () async {
                    final json = lib.exportBackupJson();
                    await Clipboard.setData(ClipboardData(text: json));
                    await Share.share(json, subject: '${AppConfig.appName} Backup');
                  },
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.arrow_counterclockwise_circle,
                  title: 'Pulihkan',
                  onTap: () => _showTextImportDialog(
                    'Pulihkan cadangan JSON',
                    'Tempel data JSON cadangan di sini...',
                    lib.importBackupJson,
                  ),
                ),
                _advNavTile(
                  context,
                  icon: Icons.storage_outlined,
                  title: 'Pindahkan dari Auralys',
                  onTap: () => _showTextImportDialog(
                    'Pindahkan dari Auralys',
                    'Tempel JSON ekspor dari Auralys / Metrolist...',
                    lib.importBackupJson,
                  ),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.text_badge_plus,
                  title: 'Impor playlist M3U',
                  onTap: () => _showTextImportDialog(
                    'Impor playlist M3U',
                    'Tempel isi file #EXTM3U di sini...',
                    (raw) => lib.importM3uPlaylist(raw),
                  ),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.text_badge_plus,
                  title: 'Impor playlist CSV',
                  onTap: () => _showTextImportDialog(
                    'Impor playlist CSV',
                    'Tempel baris CSV (judul, artis) di sini...',
                    (raw) => lib.importCsvPlaylist(raw),
                  ),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.link,
                  title: 'Impor dari Spotify',
                  onTap: () => _showTextImportDialog(
                    'Impor dari Spotify',
                    'Tempel daftar lagu / CSV ekspor Spotify...',
                    (raw) => lib.importCsvPlaylist(raw, playlistName: 'Impor Spotify'),
                  ),
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.link,
                  title: 'Impor dari Apple Music',
                  onTap: () => _showTextImportDialog(
                    'Impor dari Apple Music',
                    'Tempel daftar lagu / CSV Apple Music...',
                    (raw) => lib.importCsvPlaylist(raw, playlistName: 'Impor Apple Music'),
                  ),
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Riwayat putar',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.time),
                  title: const Text('Jeda riwayat putar'),
                  value: st.pauseWatchHistory,
                  onChanged: n.setPauseWatchHistory,
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.trash,
                  title: 'Hapus riwayat putar',
                  onTap: () {
                    lib.clearHistory();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Riwayat putar dihapus')),
                    );
                  },
                ),
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.time),
                  title: const Text('Gabungkan riwayat YouTube Music'),
                  value: st.mergeYtmHistory,
                  onChanged: n.setMergeYtmHistory,
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.refresh,
                  title: _mergingHistory ? 'Menggabungkan riwayat...' : 'Gabungkan sekarang',
                  subtitle: auth.isSignedInGoogle ? 'Sinkronisasi riwayat akun' : 'Perlu masuk ke YouTube Music',
                  onTap: _mergingHistory
                      ? null
                      : () async {
                          if (!auth.isSignedInGoogle) {
                            await showAuvalysAuthGateSheet(context, ref);
                          } else {
                            setState(() => _mergingHistory = true);
                            final count = await lib.mergeYtmHistoryNow();
                            if (mounted) {
                              setState(() => _mergingHistory = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    count > 0
                                        ? '$count riwayat putar YouTube Music digabungkan'
                                        : 'Riwayat YouTube Music sudah sinkron',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                ),
              ],
            ),
            _advSectionCard(
              context,
              header: 'Riwayat pencarian',
              children: [
                LiquidGlassSwitchTile(
                  secondary: _advLeadingIcon(context, CupertinoIcons.search_circle),
                  title: const Text('Jeda riwayat pencarian'),
                  value: st.pauseSearchHistory,
                  onChanged: n.setPauseSearchHistory,
                ),
                _advNavTile(
                  context,
                  icon: CupertinoIcons.line_horizontal_3_decrease,
                  title: 'Hapus riwayat pencarian',
                  onTap: () {
                    lib.clearSearchHistory();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Riwayat pencarian dihapus')),
                    );
                  },
                ),
              ],
            ),
            IosGroupedListCard(
              radius: 20,
              children: [
                _advNavTile(
                  context,
                  icon: CupertinoIcons.ant,
                  title: 'Laporan crash',
                  subtitle: 'Dikirim otomatis: model ponsel, versi Android dan Archys, dan teks error. Tanpa akun, lagu, pesan, atau lokasi.',
                  trailingValue: switch (st.crashReportMode) {
                    'always' => 'Selalu kirim',
                    'never' => 'Jangan kirim',
                    _ => 'Tanyakan dulu',
                  },
                  onTap: () async {
                    final picked = await showAuvalysOptionPicker<String>(
                      context,
                      title: 'Laporan crash',
                      current: st.crashReportMode,
                      options: const [
                        (value: 'always', label: 'Selalu kirim', subtitle: null),
                        (value: 'ask', label: 'Tanyakan dulu', subtitle: null),
                        (value: 'never', label: 'Jangan kirim', subtitle: null),
                      ],
                    );
                    if (picked != null) await n.setCrashReportMode(picked);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void showIntegrationsModalSheet(BuildContext context, WidgetRef ref) {
  final initSt = ref.read(settingsProvider);
  final lfmKeyCtrl = TextEditingController(text: initSt.lastFmApiKey);
  final lfmSecretCtrl = TextEditingController(text: initSt.lastFmApiSecret);
  final lfmUserCtrl = TextEditingController(text: initSt.lastFmUsername);
  final lfmPassCtrl = TextEditingController();
  final lbTokenCtrl = TextEditingController(text: initSt.listenBrainzToken);
  final discordTokenCtrl = TextEditingController(text: initSt.discordUserToken);
  var lfmBusy = false;

  showLiquidGlassSheet<void>(
    context: context,
    maxHeightFactor: 0.9,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => Consumer(
        builder: (ctx, modalRef, _) {
          final st = modalRef.watch(settingsProvider);
          final status = modalRef.watch(integrationsServiceProvider);
          final sNotifier = modalRef.read(settingsProvider.notifier);
          final intNotifier = modalRef.read(integrationsServiceProvider.notifier);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18, 6, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Integrasi & Scrobbling', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 14),
                IosGroupedListCard(
                  radius: 18,
                  children: [
                    LiquidGlassSwitchTile(
                      title: const Text('Discord Rich Presence'),
                      subtitle: Text(status.discordConnected ? 'Aktif' : 'Nonaktif'),
                      value: st.discordRpcEnabled,
                      onChanged: (v) async {
                        await sNotifier.setDiscordRpcConfig(enabled: v, token: discordTokenCtrl.text.trim());
                        if (v) {
                          final p = modalRef.read(playerProvider);
                          await intNotifier.updateDiscordPresence(
                            track: p.currentTrack,
                            isPlaying: p.isPlaying,
                            positionSec: p.position.inSeconds,
                          );
                        } else {
                          intNotifier.disconnectDiscord();
                        }
                      },
                    ),
                    LiquidGlassSwitchTile(
                      title: const Text('Scrobble ke ListenBrainz'),
                      value: st.listenBrainzEnabled,
                      onChanged: (v) => sNotifier.setListenBrainzConfig(enabled: v, token: lbTokenCtrl.text.trim()),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: lbTokenCtrl,
                  decoration: const InputDecoration(labelText: 'ListenBrainz Token'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: lfmUserCtrl,
                  decoration: const InputDecoration(labelText: 'Username Last.fm'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: lfmPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password Last.fm'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: lfmBusy
                        ? null
                        : () async {
                            setSheetState(() => lfmBusy = true);
                            await intNotifier.connectLastFm(
                              apiKey: lfmKeyCtrl.text,
                              apiSecret: lfmSecretCtrl.text,
                              username: lfmUserCtrl.text,
                              password: lfmPassCtrl.text,
                            );
                            if (ctx.mounted) setSheetState(() => lfmBusy = false);
                          },
                    child: lfmBusy
                        ? const CupertinoActivityIndicator(radius: 9)
                        : Text(status.lastFmConnected ? 'Last.fm Terhubung' : 'Hubungkan Last.fm'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  ).whenComplete(() {
    lfmKeyCtrl.dispose();
    lfmSecretCtrl.dispose();
    lfmUserCtrl.dispose();
    lfmPassCtrl.dispose();
    lbTokenCtrl.dispose();
    discordTokenCtrl.dispose();
  });
}
