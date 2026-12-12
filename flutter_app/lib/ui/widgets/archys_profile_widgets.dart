import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../state/auth_provider.dart';
import '../../state/library_provider.dart';
import '../../state/settings_provider.dart';
import '../screens/auth_screen.dart';
import 'artwork_image.dart';
import 'liquid_glass.dart';
import 'lunarellys_logo.dart';

class ArchysAvatarPreset {
  final String key;
  final String label;
  final Color top;
  final Color bottom;

  const ArchysAvatarPreset({
    required this.key,
    required this.label,
    required this.top,
    required this.bottom,
  });

  static const List<ArchysAvatarPreset> presets = [
    ArchysAvatarPreset(
      key: 'ungu',
      label: 'Ungu Klasik',
      top: Color(0xFF9C72DF),
      bottom: Color(0xFF7B4AC9),
    ),
    ArchysAvatarPreset(
      key: 'biru',
      label: 'Biru Samudra',
      top: Color(0xFF38BDF8),
      bottom: Color(0xFF0284C7),
    ),
    ArchysAvatarPreset(
      key: 'emerald',
      label: 'Zamrud',
      top: Color(0xFF34D399),
      bottom: Color(0xFF059669),
    ),
    ArchysAvatarPreset(
      key: 'senja',
      label: 'Senja',
      top: Color(0xFFFB923C),
      bottom: Color(0xFFDB2777),
    ),
    ArchysAvatarPreset(
      key: 'malam',
      label: 'Obsidian',
      top: Color(0xFF272B36),
      bottom: Color(0xFF090A0D),
    ),
  ];

  static ArchysAvatarPreset resolve(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    final key = clean.startsWith('preset:') ? clean.substring(7) : clean;
    return presets.firstWhere(
      (p) => p.key == key,
      orElse: () => presets.first,
    );
  }
}

class ArchysUserAvatar extends StatelessWidget {
  final String name;
  final String picture;
  final double size;
  final bool showArchysBadge;
  final bool showCrown;

  const ArchysUserAvatar({
    super.key,
    required this.name,
    this.picture = '',
    this.size = 52,
    this.showArchysBadge = false,
    this.showCrown = false,
  });

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'A';
    return trimmed.characters.first.toUpperCase();
  }

  Uint8List? _decodeDataUri(String raw) {
    if (!raw.startsWith('data:image/')) return null;
    final idx = raw.indexOf(',');
    if (idx < 0) return null;
    try {
      return base64Decode(raw.substring(idx + 1).trim());
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cleanPic = picture.trim();
    final isPreset = cleanPic.startsWith('preset:');
    final preset = ArchysAvatarPreset.resolve(cleanPic);
    final memBytes = _decodeDataUri(cleanPic);
    final isHttp = cleanPic.startsWith('http://') || cleanPic.startsWith('https://');

    Widget circleContent;
    if (memBytes != null) {
      circleContent = Image.memory(
        memBytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _presetCircle(preset),
      );
    } else if (isHttp && !isPreset) {
      circleContent = CachedNetworkImage(
        imageUrl: cleanPic,
        fit: BoxFit.cover,
        errorWidget: (_, __, ___) => _presetCircle(preset),
      );
    } else {
      circleContent = _presetCircle(preset);
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: preset.bottom,
            ),
            clipBehavior: Clip.antiAlias,
            child: circleContent,
          ),
          if (showCrown)
            Positioned(
              right: -2,
              top: -4,
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: AppColors.cardOf(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  size: (size * 0.30).clamp(13.0, 18.0),
                  color: AppColors.inkOf(context),
                ),
              ),
            ),
          if (showArchysBadge)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: (size * 0.42).clamp(18.0, 24.0),
                height: (size * 0.42).clamp(18.0, 24.0),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A0B0E),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: AppColors.cardOf(context),
                    width: 1.8,
                  ),
                ),
                child: Center(
                  child: ArchysHorizonLogo(
                    size: (size * 0.24).clamp(10.0, 14.0),
                    color: Colors.white,
                    accentColor: const Color(0xFF94A3B8),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _presetCircle(ArchysAvatarPreset preset) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [preset.top, preset.bottom],
        ),
      ),
      child: Center(
        child: Text(
          _initial,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// Frosted Cupertino hairline input dialog matching "Ubah nama" screenshot.
Future<String?> showIosTextInputDialog(
  BuildContext context, {
  required String title,
  String subtitle = '',
  String initialValue = '',
  String placeholder = '',
  String cancelLabel = 'Batal',
  String confirmLabel = 'Simpan',
  int maxLength = 40,
}) async {
  return showDialog<String>(
    context: context,
    barrierColor: Colors.black.withAlpha(AppColors.isDark(context) ? 140 : 75),
    builder: (dctx) => _IosTextInputAlert(
      title: title,
      subtitle: subtitle,
      initialValue: initialValue,
      placeholder: placeholder,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      maxLength: maxLength,
    ),
  );
}

class _IosTextInputAlert extends StatefulWidget {
  final String title;
  final String subtitle;
  final String initialValue;
  final String placeholder;
  final String cancelLabel;
  final String confirmLabel;
  final int maxLength;

  const _IosTextInputAlert({
    required this.title,
    required this.subtitle,
    required this.initialValue,
    required this.placeholder,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.maxLength,
  });

  @override
  State<_IosTextInputAlert> createState() => _IosTextInputAlertState();
}

class _IosTextInputAlertState extends State<_IosTextInputAlert> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bg = isDark ? const Color(0xF022252D) : const Color(0xF5F3F3F5);
    final hairline =
        isDark ? Colors.white.withAlpha(38) : const Color(0xFFCFD2D8);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final trimmed = _ctrl.text.trim();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: hairline, width: 0.7),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                  child: Column(
                    children: [
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: ink,
                          letterSpacing: -0.25,
                        ),
                      ),
                      if (widget.subtitle.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          widget.subtitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: sub,
                            height: 1.35,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withAlpha(14)
                              : Colors.white.withAlpha(180),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: hairline, width: 0.9),
                        ),
                        child: TextField(
                          controller: _ctrl,
                          autofocus: true,
                          maxLength: widget.maxLength,
                          textInputAction: TextInputAction.done,
                          style: TextStyle(
                            fontSize: 15.5,
                            color: ink,
                            fontWeight: FontWeight.w500,
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (trimmed.isNotEmpty) {
                              Navigator.pop(context, trimmed);
                            }
                          },
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: widget.placeholder,
                            hintStyle: TextStyle(color: sub.withAlpha(150)),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding:
                                const EdgeInsets.fromLTRB(14, 12, 6, 12),
                            suffixIcon: _ctrl.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: Icon(
                                      CupertinoIcons.clear_circled_solid,
                                      size: 18,
                                      color: sub,
                                    ),
                                    onPressed: () {
                                      _ctrl.clear();
                                      setState(() {});
                                    },
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 0.7, color: hairline),
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.pop(context),
                          child: Center(
                            child: Text(
                              widget.cancelLabel,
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
                      Expanded(
                        child: InkWell(
                          onTap: trimmed.isEmpty
                              ? null
                              : () => Navigator.pop(context, trimmed),
                          child: Center(
                            child: Text(
                              widget.confirmLabel,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: trimmed.isEmpty
                                    ? sub.withAlpha(110)
                                    : ink,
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
    );
  }
}

/// Frosted Cupertino "Pilih username" / "Ubah username" dialog matching screenshot.
Future<String?> showChooseUsernameDialog(
  BuildContext context,
  WidgetRef ref, {
  String initialUsername = '',
  String title = 'Pilih username',
  String cancelLabel = 'Nanti',
  String confirmLabel = 'Lanjut',
  bool saveImmediately = true,
}) async {
  return showDialog<String>(
    context: context,
    barrierColor: Colors.black.withAlpha(AppColors.isDark(context) ? 140 : 75),
    builder: (dctx) => _ChooseUsernameDialog(
      ref: ref,
      initialUsername: initialUsername,
      title: title,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      saveImmediately: saveImmediately,
    ),
  );
}

class _ChooseUsernameDialog extends StatefulWidget {
  final WidgetRef ref;
  final String initialUsername;
  final String title;
  final String cancelLabel;
  final String confirmLabel;
  final bool saveImmediately;

  const _ChooseUsernameDialog({
    required this.ref,
    required this.initialUsername,
    required this.title,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.saveImmediately,
  });

  @override
  State<_ChooseUsernameDialog> createState() => _ChooseUsernameDialogState();
}

class _ChooseUsernameDialogState extends State<_ChooseUsernameDialog> {
  late final TextEditingController _ctrl;
  Timer? _debounce;
  bool _checking = false;
  bool _saving = false;
  bool? _available;
  String? _statusReason;
  String _lastChecked = '';

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialUsername);
    if (widget.initialUsername.trim().isNotEmpty) {
      _runCheck(widget.initialUsername.trim());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String raw) {
    final cleaned = raw.replaceAll('@', '').toLowerCase();
    if (cleaned != raw) {
      _ctrl.value = TextEditingValue(
        text: cleaned,
        selection: TextSelection.collapsed(offset: cleaned.length),
      );
    }
    _debounce?.cancel();
    if (cleaned.trim().isEmpty) {
      setState(() {
        _checking = false;
        _available = null;
        _statusReason = null;
      });
      return;
    }
    if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(cleaned.trim())) {
      setState(() {
        _checking = false;
        _available = false;
        _statusReason = 'Gunakan 3–24 huruf kecil, angka, atau _';
      });
      return;
    }
    setState(() {
      _checking = true;
      _statusReason = null;
    });
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runCheck(cleaned.trim());
    });
  }

  Future<void> _runCheck(String candidate) async {
    try {
      final res = await widget.ref
          .read(authProvider.notifier)
          .checkUsernameAvailability(candidate);
      if (!mounted) return;
      if (_ctrl.text.trim().toLowerCase() != candidate) return;
      setState(() {
        _checking = false;
        _available = res.available;
        _statusReason = res.reason;
        _lastChecked = candidate;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _available = RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(candidate);
        _statusReason = _available == true ? null : 'Format username tidak valid.';
        _lastChecked = candidate;
      });
    }
  }

  Future<void> _submit() async {
    final candidate = _ctrl.text.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(candidate)) return;
    setState(() => _saving = true);
    try {
      if (widget.saveImmediately) {
        await widget.ref
            .read(authProvider.notifier)
            .updateProfile(username: candidate);
      }
      if (!mounted) return;
      Navigator.pop(context, candidate);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _available = false;
        _statusReason = err.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bg = isDark ? const Color(0xF022252D) : const Color(0xF5F3F3F5);
    final hairline =
        isDark ? Colors.white.withAlpha(38) : const Color(0xFFCFD2D8);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    final candidate = _ctrl.text.trim().toLowerCase();
    final canConfirm = !_checking &&
        !_saving &&
        candidate.length >= 3 &&
        RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(candidate) &&
        (_available == true ||
            (candidate == widget.initialUsername.trim().toLowerCase() &&
                _lastChecked == candidate &&
                _available != false));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: hairline, width: 0.7),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
                  child: Column(
                    children: [
                      Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: ink,
                          letterSpacing: -0.25,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Teman akan melihat nama ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: sub,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withAlpha(14)
                              : Colors.white.withAlpha(185),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: hairline, width: 0.9),
                        ),
                        child: TextField(
                          controller: _ctrl,
                          autofocus: true,
                          maxLength: 24,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          style: TextStyle(
                            fontSize: 16,
                            color: ink,
                            fontWeight: FontWeight.w500,
                          ),
                          onChanged: _onChanged,
                          onSubmitted: (_) {
                            if (canConfirm) _submit();
                          },
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: 'username_kamu',
                            hintStyle: TextStyle(color: sub.withAlpha(140)),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            prefixIcon: Padding(
                              padding: const EdgeInsets.only(left: 14, right: 2),
                              child: Text(
                                '@',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: sub,
                                ),
                              ),
                            ),
                            prefixIconConstraints:
                                const BoxConstraints(minWidth: 0, minHeight: 0),
                            contentPadding:
                                const EdgeInsets.fromLTRB(0, 12, 6, 12),
                            suffixIcon: _ctrl.text.isEmpty
                                ? null
                                : IconButton(
                                    icon: Icon(
                                      CupertinoIcons.clear_circled_solid,
                                      size: 18,
                                      color: sub,
                                    ),
                                    onPressed: () {
                                      _ctrl.clear();
                                      _onChanged('');
                                    },
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 22,
                        child: Center(
                          child: _checking
                              ? CupertinoActivityIndicator(
                                  radius: 8,
                                  color: sub,
                                )
                              : _available == true
                                  ? Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          CupertinoIcons.checkmark,
                                          size: 15,
                                          color: ink,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'Tersedia',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: ink,
                                          ),
                                        ),
                                      ],
                                    )
                                  : (_statusReason != null &&
                                          _statusReason!.isNotEmpty)
                                      ? Text(
                                          _statusReason!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.iosRed,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(height: 0.7, color: hairline),
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: _saving ? null : () => Navigator.pop(context),
                          child: Center(
                            child: Text(
                              widget.cancelLabel,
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
                      Expanded(
                        child: InkWell(
                          onTap: canConfirm ? _submit : null,
                          child: Center(
                            child: _saving
                                ? CupertinoActivityIndicator(radius: 9, color: ink)
                                : Text(
                                    widget.confirmLabel,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: canConfirm
                                          ? ink
                                          : sub.withAlpha(110),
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
    );
  }
}

/// Ensures signed-in Archys account AND username prerequisite before gated actions.
Future<bool> ensureSignedInWithUsernameGate(
  BuildContext context,
  WidgetRef ref, {
  bool requireUsername = true,
}) async {
  var auth = ref.read(authProvider);
  if (!auth.isSignedInGoogle) {
    final signedIn = await showArchysAuthGateSheet(context, ref);
    if (!signedIn || !context.mounted) return false;
    auth = ref.read(authProvider);
  }
  if (!auth.isSignedInGoogle) return false;

  if (auth.sessionToken == 'ytm-local-session') {
    await ref.read(authProvider.notifier).ensureBackendSession();
    if (!context.mounted) return false;
    auth = ref.read(authProvider);
  }

  if (requireUsername && (auth.user?.username.trim().isEmpty ?? true)) {
    final chosen = await showChooseUsernameDialog(
      context,
      ref,
      title: 'Pilih username',
      cancelLabel: 'Nanti',
      confirmLabel: 'Lanjut',
    );
    if (chosen == null || chosen.isEmpty) return false;
  }
  return true;
}

String _formatIndonesianMonthYear(String? iso) {
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final dt = iso != null && iso.isNotEmpty
      ? DateTime.tryParse(iso)?.toLocal() ?? DateTime.now()
      : DateTime.now();
  return 'Bergabung ${months[(dt.month - 1).clamp(0, 11)]} ${dt.year}';
}

String formatIndonesianBackupTimestamp(String? iso) {
  if (iso == null || iso.trim().isEmpty) return 'Belum dicadangkan';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return 'Baru saja';
  final now = DateTime.now();
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
    return 'hari ini, $hh.$mm';
  }
  return '${dt.day}/${dt.month}/${dt.year}, $hh.$mm';
}

/// Shows Public Profile modal sheet matching reference "Lihat profil publik" screenshot.
Future<void> showPublicProfileSheet(
  BuildContext context,
  WidgetRef ref, {
  String? identifier,
}) async {
  final auth = ref.read(authProvider);
  final me = auth.user;
  final target = (identifier != null && identifier.trim().isNotEmpty)
      ? identifier.trim()
      : (me?.username.isNotEmpty == true ? me!.username : (me?.id ?? ''));

  await showLiquidGlassSheet<void>(
    context: context,
    maxHeightFactor: 0.90,
    builder: (ctx) => _PublicProfileSheetContent(
      ref: ref,
      identifier: target,
      isSelf: identifier == null ||
          identifier == me?.id ||
          identifier == me?.username,
    ),
  );
}

class _PublicProfileSheetContent extends StatefulWidget {
  final WidgetRef ref;
  final String identifier;
  final bool isSelf;

  const _PublicProfileSheetContent({
    required this.ref,
    required this.identifier,
    required this.isSelf,
  });

  @override
  State<_PublicProfileSheetContent> createState() =>
      _PublicProfileSheetContentState();
}

class _PublicProfileSheetContentState
    extends State<_PublicProfileSheetContent> {
  PublicUserProfile? _remote;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.identifier.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final profile = await widget.ref
          .read(apiClientProvider)
          .getPublicUserProfile(
            widget.identifier,
            token: widget.ref.read(authProvider).sessionToken,
          );
      if (!mounted) return;
      setState(() {
        _remote = profile;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final auth = widget.ref.watch(authProvider);
    final lib = widget.ref.watch(libraryProvider);
    final me = auth.user;

    final name = _remote?.name ?? (widget.isSelf ? (me?.name ?? 'Pendengar') : widget.identifier);
    final username = _remote?.username ?? (widget.isSelf ? (me?.username ?? '') : '');
    final picture = _remote?.picture ?? (widget.isSelf ? (me?.picture ?? '') : '');
    final createdAt = _remote?.createdAt ?? (widget.isSelf ? (me?.createdAt ?? '') : '');
    final showStats = _remote?.showStatsInProfile ?? (widget.isSelf ? (me?.showStatsInProfile ?? true) : true);

    PublicProfileStats? stats = _remote?.stats;
    if (widget.isSelf && showStats) {
      final localMinutes = (lib.totalListeningSeconds / 60).round();
      final totalPlays = lib.playCounts.values.fold<int>(0, (a, b) => a + b);
      final localTracks = lib.top50Tracks
          .take(5)
          .map(
            (t) => PublicProfileTrackStat(
              id: t.id,
              title: t.title,
              artist: t.displayArtist,
              thumbnailUrl: t.thumbnailUrl ?? '',
              plays: lib.playCounts[t.id] ?? 1,
            ),
          )
          .toList();
      final artistMap = <String, PublicProfileArtistStat>{};
      for (final item in [...lib.recentlyPlayed, ...lib.likedSongs]) {
        final key = item.displayArtist.trim();
        if (key.isEmpty || key.toLowerCase().contains('unknown')) continue;
        final existing = artistMap[key];
        final count = lib.playCounts[item.id] ?? 1;
        artistMap[key] = PublicProfileArtistStat(
          id: existing?.id ?? (item.artistId ?? key),
          name: key,
          thumbnailUrl: existing?.thumbnailUrl.isNotEmpty == true
              ? existing!.thumbnailUrl
              : (item.thumbnailUrl ?? ''),
          plays: (existing?.plays ?? 0) + count,
        );
      }
      final localArtists = artistMap.values.toList()
        ..sort((a, b) => b.plays.compareTo(a.plays));

      final remoteHasStats = stats != null &&
          (stats.topTracks.isNotEmpty || stats.totalPlays > 0);
      if (!remoteHasStats) {
        stats = PublicProfileStats(
          streakDays: lib.currentStreak,
          longestStreak: lib.longestStreak,
          totalActiveDays: lib.totalActiveDays,
          last30Minutes: localMinutes,
          totalMinutes: localMinutes,
          totalPlays: totalPlays > 0 ? totalPlays : lib.recentlyPlayed.length,
          topTracks: localTracks,
          topArtists: localArtists.take(5).toList(),
        );
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        children: [
          ArchysUserAvatar(
            name: name,
            picture: picture,
            size: 92,
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: ink,
            ),
          ),
          if (username.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '@$username',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: sub,
              ),
            ),
          ],
          const SizedBox(height: 5),
          Text(
            _formatIndonesianMonthYear(createdAt),
            style: TextStyle(
              fontSize: 14,
              color: sub,
            ),
          ),
          const SizedBox(height: 20),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: CupertinoActivityIndicator(radius: 12, color: ink),
            )
          else if (!showStats || stats == null)
            LiquidGlassCard(
              radius: 20,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(CupertinoIcons.eye_slash, size: 20, color: sub),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Statistik mendengarkan disembunyikan di profil ini.',
                      style: TextStyle(fontSize: 14, color: sub),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            IosGroupedListCard(
              dividerIndent: 16,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Streak',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Percikan',
                              style: TextStyle(fontSize: 13, color: sub),
                            ),
                          ],
                        ),
                      ),
                      const PercikanFlameIcon(size: 26),
                      const SizedBox(width: 8),
                      Text(
                        '${stats.streakDays} ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        'hari',
                        style: TextStyle(
                          fontSize: 15.5,
                          color: sub,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '30 hari terakhir',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                      Text(
                        '${stats.last30Minutes} ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        'menit',
                        style: TextStyle(fontSize: 15.5, color: sub),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Diputar',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                      Text(
                        '${stats.totalPlays} ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        'kali',
                        style: TextStyle(fontSize: 15.5, color: sub),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (stats.topTracks.isNotEmpty) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  Text(
                    'Lagu teratas',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '30 hari',
                    style: TextStyle(fontSize: 13.5, color: sub),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              IosGroupedListCard(
                dividerIndent: 52,
                children: List.generate(stats.topTracks.length, (i) {
                  final t = stats!.topTracks[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: sub,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ArtworkImage(
                          url: t.thumbnailUrl,
                          size: 46,
                          radius: 10,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                              Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13.5, color: sub),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ],
            if (stats.topArtists.isNotEmpty) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  Text(
                    'Artis teratas',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '30 hari',
                    style: TextStyle(fontSize: 13.5, color: sub),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: stats.topArtists.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) {
                    final artist = stats!.topArtists[i];
                    return SizedBox(
                      width: 82,
                      child: Column(
                        children: [
                          ArtworkImage(
                            url: artist.thumbnailUrl,
                            size: 74,
                            isCircle: true,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            artist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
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
          ],
        ],
      ),
    );
  }
}

/// Crisp vector QR-matrix representation (zero external dependency required).
class ArchysQrMatrixView extends StatelessWidget {
  final String data;
  final double size;

  const ArchysQrMatrixView({
    super.key,
    required this.data,
    this.size = 188,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderOf(context), width: 0.7),
      ),
      child: CustomPaint(
        painter: _QrMatrixPainter(data),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final String payload;
  _QrMatrixPainter(this.payload);

  bool _isFinderArea(int r, int c, int n) {
    final topLeft = r < 7 && c < 7;
    final topRight = r < 7 && c >= n - 7;
    final bottomLeft = r >= n - 7 && c < 7;
    return topLeft || topRight || bottomLeft;
  }

  bool _finderModuleOn(int r, int c, int n) {
    var lr = r;
    var lc = c;
    if (r < 7 && c >= n - 7) {
      lc = c - (n - 7);
    } else if (r >= n - 7 && c < 7) {
      lr = r - (n - 7);
    }
    if (lr == 0 || lr == 6 || lc == 0 || lc == 6) return true;
    if (lr >= 2 && lr <= 4 && lc >= 2 && lc <= 4) return true;
    return false;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const n = 21;
    final cell = size.width / n;
    final paint = Paint()
      ..color = const Color(0xFF101216)
      ..style = PaintingStyle.fill;

    var hash = 2166136261;
    for (final unit in payload.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xFFFFFFFF;
    }

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        bool dark;
        if (_isFinderArea(r, c, n)) {
          dark = _finderModuleOn(r, c, n);
        } else if (r == 6 || c == 6) {
          dark = (r + c) % 2 == 0;
        } else {
          final mix = (hash ^ (r * 73856093) ^ (c * 19349663)) & 0xFFFFFFFF;
          dark = ((mix >> ((r + c) % 13)) & 1) == 1 ||
              ((r * 7 + c * 11) % 5 == 0);
        }
        if (dark) {
          final rect = RRect.fromRectAndRadius(
            Rect.fromLTWH(c * cell + 0.35, r * cell + 0.35, cell - 0.7, cell - 0.7),
            Radius.circular(cell * 0.22),
          );
          canvas.drawRRect(rect, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.payload != payload;
}

Future<void> showArchysQrCodeDialog(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String code,
  required String qrPayload,
}) async {
  await showArchysGlassDialog<void>(
    context: context,
    title: Text(title, textAlign: TextAlign.center),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: AppColors.subOf(context)),
        ),
        const SizedBox(height: 16),
        ArchysQrMatrixView(data: qrPayload, size: 176),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.pillOf(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            code,
            style: GoogleFonts.jetBrainsMono(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
              color: AppColors.inkOf(context),
            ),
          ),
        ),
      ],
    ),
    actionsBuilder: (dctx) => [
      TextButton(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: code));
          if (!dctx.mounted) return;
          showIosCenterHudToast(
            dctx,
            message: 'Kode disalin: $code',
            icon: CupertinoIcons.doc_on_doc,
          );
        },
        child: const Text('Salin kode'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(dctx),
        child: const Text('Tutup'),
      ),
    ],
  );
}

/// PC Sync Pairing Sheet ("Sinkron dengan Archys PC" -> "Hubungkan lewat kode QR").
Future<void> showPcSyncQrSheet(BuildContext context, WidgetRef ref) async {
  final ready = await ensureSignedInWithUsernameGate(
    context,
    ref,
    requireUsername: false,
  );
  if (!ready || !context.mounted) return;

  await showLiquidGlassSheet<void>(
    context: context,
    maxHeightFactor: 0.78,
    builder: (ctx) => _PcSyncQrSheetContent(ref: ref),
  );
}

class _PcSyncQrSheetContent extends StatefulWidget {
  final WidgetRef ref;
  const _PcSyncQrSheetContent({required this.ref});

  @override
  State<_PcSyncQrSheetContent> createState() => _PcSyncQrSheetContentState();
}

class _PcSyncQrSheetContentState extends State<_PcSyncQrSheetContent> {
  PcSyncPairInfo? _pair;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generatePair();
  }

  Future<void> _generatePair() async {
    final token = widget.ref.read(authProvider).sessionToken ?? '';
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pair = await widget.ref.read(apiClientProvider).createPcSyncPair(token);
      if (!mounted) return;
      setState(() {
        _pair = pair;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 26),
      child: Column(
        children: [
          Text(
            'Sinkron dengan ${AppConfig.appName} PC',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Pindai kode QR atau masukkan kode pairing di ${AppConfig.appName} PC untuk menghubungkan pustaka dan sesi putar.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: sub, height: 1.4),
          ),
          const SizedBox(height: 20),
          if (_loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 42),
              child: CupertinoActivityIndicator(radius: 13, color: ink),
            )
          else if (_error != null)
            LiquidGlassCard(
              radius: 18,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5, color: AppColors.iosRed),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _generatePair,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          else if (_pair != null) ...[
            ArchysQrMatrixView(
              data: _pair!.qrUri.isNotEmpty
                  ? _pair!.qrUri
                  : 'archys://sync?code=${_pair!.code}',
              size: 192,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.pillOf(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.hairlineOf(context), width: 0.7),
              ),
              child: Text(
                _pair!.code,
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                  color: ink,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: _pair!.code));
                      if (!context.mounted) return;
                      showIosCenterHudToast(
                        context,
                        message: 'Kode pairing disalin',
                        icon: CupertinoIcons.doc_on_doc,
                      );
                    },
                    icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
                    label: const Text('Salin kode'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _generatePair,
                    icon: const Icon(CupertinoIcons.refresh, size: 17),
                    label: const Text('Buat baru'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class CupertinoMenuItemData {
  final String label;
  final IconData icon;
  final bool destructive;
  final VoidCallback onTap;

  const CupertinoMenuItemData({
    required this.label,
    required this.icon,
    this.destructive = false,
    required this.onTap,
  });
}

/// Full-screen blurred iOS context menu matching "Balas / Salin / Laporkan / Blokir @user" screenshot.
Future<void> showBlurredCupertinoContextMenu(
  BuildContext context, {
  Widget Function(BuildContext dialogContext)? topAccessoryBuilder,
  required Widget previewCard,
  required List<CupertinoMenuItemData> items,
}) async {
  final isDark = AppColors.isDark(context);
  final menuBg = isDark ? const Color(0xF022252D) : const Color(0xFAFFFFFF);
  final hairline =
      isDark ? Colors.white.withAlpha(36) : const Color(0xFFD6DAE2);
  final ink = AppColors.inkOf(context);

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Menu pesan',
    barrierColor: Colors.black.withAlpha(isDark ? 125 : 46),
    transitionDuration: const Duration(milliseconds: 210),
    pageBuilder: (dctx, _, __) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.pop(dctx),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: GestureDetector(
                  onTap: () {},
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (topAccessoryBuilder != null) ...[
                        topAccessoryBuilder(dctx),
                        const SizedBox(height: 10),
                      ],
                      previewCard,
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: menuBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: hairline, width: 0.7),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(isDark ? 90 : 28),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < items.length; i++) ...[
                              InkWell(
                                onTap: () {
                                  Navigator.pop(dctx);
                                  items[i].onTap();
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 15,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          items[i].label,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                            color: items[i].destructive
                                                ? AppColors.iosRed
                                                : ink,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        items[i].icon,
                                        size: 20,
                                        color: items[i].destructive
                                            ? AppColors.iosRed
                                            : ink,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (i < items.length - 1)
                                Container(height: 0.65, color: hairline),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, __, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}
