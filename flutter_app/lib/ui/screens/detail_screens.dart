import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../services/device_permissions_service.dart';
import '../../state/auth_provider.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/archys_profile_widgets.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/lunarellys_logo.dart';
import '../widgets/media_card.dart';
import '../widgets/subscreen_mini_player.dart';
import '../widgets/track_tile.dart';
import 'auth_screen.dart';
import 'settings_subscreens.dart' show showArchysServerDiagnosticsSheet;
import 'ytm_login_screen.dart';
export 'settings_screen.dart';

// ---------------------------------------------------------------------------
// ARTIST SCREEN
// ---------------------------------------------------------------------------
class ArtistScreen extends ConsumerStatefulWidget {
  final String artistId;
  const ArtistScreen({super.key, required this.artistId});

  @override
  ConsumerState<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends ConsumerState<ArtistScreen> {
  MusicArtistDetail? _artist;
  bool _loading = true;
  String? _error;
  bool _bioExpanded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).getArtist(widget.artistId);
      if (mounted) {
        setState(() {
          _artist = res;
          _loading = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err.toString();
          _loading = false;
        });
      }
    }
  }

  void _openAllTracksSheet(BuildContext context, String title, List<MusicItem> tracks) {
    showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.85,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              itemCount: tracks.length,
              itemBuilder: (_, idx) => TrackTile(track: tracks[idx], queue: tracks),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final showBio = ref.watch(settingsProvider.select((s) => s.showArtistDescription));
    final bg = AppColors.bgOf(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);

    final allSongs = _artist == null
        ? const <MusicItem>[]
        : _artist!.sections.expand((s) => s.items).where((t) => t.isPlayable).toList();
    final isFollowed = _artist != null && library.isArtistFollowed(_artist!.id);
    final circleBg = isDark ? Colors.white.withAlpha(24) : Colors.black.withAlpha(12);

    return Scaffold(
      body: SubscreenMiniPlayerLayer(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: ink))
            : _error != null || _artist == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'Gagal memuat artis'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  )
                : CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Stack(
                          children: [
                            SizedBox(
                              height: 330,
                              width: double.infinity,
                              child: ShaderMask(
                                shaderCallback: (rect) => const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: [0.0, 0.55, 1.0],
                                  colors: [Colors.white, Colors.white, Colors.transparent],
                                ).createShader(rect),
                                blendMode: BlendMode.dstIn,
                                child: ArtworkImage(
                                  url: _artist!.bestThumbUrl(size: 800),
                                  size: 330,
                                  radius: 0,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 110,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [bg.withAlpha(0), bg],
                                  ),
                                ),
                              ),
                            ),
                            SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.arrow_back_ios_new_rounded, color: ink, size: 22),
                                      onPressed: () => Navigator.of(context).pop(),
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.link_rounded, color: ink, size: 24),
                                      onPressed: () {
                                        Share.share('https://music.youtube.com/channel/${_artist!.id}');
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              left: 18,
                              right: 18,
                              bottom: 8,
                              child: Text(
                                _artist!.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.9,
                                  color: ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 132),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(48),
                                        side: BorderSide(
                                          color: isFollowed ? ink : AppColors.borderOf(context),
                                          width: 1.2,
                                        ),
                                        backgroundColor: isFollowed ? ink : Colors.transparent,
                                        foregroundColor: isFollowed
                                            ? (isDark ? Colors.black : Colors.white)
                                            : ink,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                      ),
                                      onPressed: () => ref
                                          .read(libraryProvider.notifier)
                                          .toggleFollowArtist(_artist!.toMusicItem()),
                                      child: Text(
                                        isFollowed ? 'Diikuti' : 'Ikuti',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Material(
                                    color: circleBg,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: allSongs.isEmpty
                                          ? null
                                          : () => ref.read(playerProvider.notifier).playTrack(
                                                allSongs.first,
                                                queue: allSongs,
                                                contextName: 'Radio ${_artist!.name}',
                                              ),
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: Icon(Icons.sensors_rounded, color: ink, size: 22),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Material(
                                    color: circleBg,
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: allSongs.isEmpty
                                          ? null
                                          : () => ref.read(playerProvider.notifier).playShuffled(
                                                allSongs,
                                                contextName: _artist!.name,
                                              ),
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: Icon(Icons.shuffle_rounded, color: ink, size: 22),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (showBio &&
                                  ((_artist!.subscribers?.isNotEmpty ?? false) ||
                                      _artist!.description.isNotEmpty)) ...[
                                const SizedBox(height: 20),
                                Text(
                                  'Tentang',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                if (_artist!.subscribers != null && _artist!.subscribers!.isNotEmpty)
                                  Text(
                                    _artist!.subscribers!,
                                    style: TextStyle(fontSize: 14.5, color: sub, height: 1.4),
                                  ),
                                if (_artist!.description.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _artist!.description,
                                    maxLines: _bioExpanded ? null : 3,
                                    overflow: _bioExpanded
                                        ? TextOverflow.visible
                                        : TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 14.5, color: sub, height: 1.45),
                                  ),
                                  const SizedBox(height: 4),
                                  GestureDetector(
                                    onTap: () => setState(() => _bioExpanded = !_bioExpanded),
                                    child: Text(
                                      _bioExpanded ? 'Tampilkan lebih sedikit' : 'Tampilkan lebih banyak',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              const SizedBox(height: 24),
                              ..._artist!.sections.map((sec) {
                                final secIsSongs = sec.items.every((e) => e.isPlayable);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 24),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      InkWell(
                                        onTap: secIsSongs
                                            ? () => _openAllTracksSheet(context, sec.title, sec.items)
                                            : null,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                sec.title,
                                                style: TextStyle(
                                                  fontSize: 21,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.3,
                                                  color: ink,
                                                ),
                                              ),
                                            ),
                                            if (secIsSongs)
                                              Icon(Icons.arrow_forward_rounded, color: ink, size: 21),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      if (secIsSongs)
                                        ...sec.items.take(8).map(
                                              (t) => Padding(
                                                padding: const EdgeInsets.only(bottom: 4),
                                                child: TrackTile(
                                                  track: t,
                                                  queue: sec.items,
                                                  trailingExtra: Material(
                                                    color: circleBg,
                                                    shape: const CircleBorder(),
                                                    child: InkWell(
                                                      customBorder: const CircleBorder(),
                                                      onTap: () => ref
                                                          .read(playerProvider.notifier)
                                                          .playTrack(
                                                            t,
                                                            queue: sec.items,
                                                            contextName: _artist!.name,
                                                          ),
                                                      child: SizedBox(
                                                        width: 36,
                                                        height: 36,
                                                        child: Icon(
                                                          Icons.play_arrow_rounded,
                                                          color: ink,
                                                          size: 20,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            )
                                      else
                                        SizedBox(
                                          height: 204,
                                          child: ListView.separated(
                                            scrollDirection: Axis.horizontal,
                                            itemCount: sec.items.length,
                                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                                            itemBuilder: (_, idx) => MediaCard(
                                              item: sec.items[idx],
                                              width: 142,
                                              contextLabel: _artist!.name,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }),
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

// ---------------------------------------------------------------------------
// ALBUM SCREEN
// ---------------------------------------------------------------------------
class AlbumScreen extends ConsumerStatefulWidget {
  final String albumId;
  const AlbumScreen({super.key, required this.albumId});

  @override
  ConsumerState<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends ConsumerState<AlbumScreen> {
  MusicAlbumDetail? _album;
  List<MusicItem> _tracks = const [];
  String? _continuation;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).getAlbum(widget.albumId);
      if (mounted) {
        setState(() {
          _album = res;
          _tracks = res.tracks;
          _continuation = res.continuation;
          _loading = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _continuation == null) return;
    setState(() => _loadingMore = true);
    try {
      final res = await ref.read(apiClientProvider).getAlbum(
            widget.albumId,
            continuation: _continuation,
          );
      if (mounted) {
        setState(() {
          _tracks = [..._tracks, ...res.tracks];
          _continuation = res.continuation;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return Scaffold(
      appBar: AppBar(title: Text(_album?.title ?? 'Album')),
      body: SubscreenMiniPlayerLayer(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: ink))
            : _error != null || _album == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'Gagal memuat album'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
                  children: [
                    Center(
                      child: ArtworkImage(
                        url: _album!.bestThumbUrl(size: 700),
                        size: 204,
                        radius: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _album!.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        _album!.artists.map((a) => a.name).join(', '),
                        if (_album!.year != null) '${_album!.year}',
                      ].where((e) => e.isNotEmpty).join(' · '),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: sub),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _tracks.isEmpty
                              ? null
                              : () => ref.read(playerProvider.notifier).playTrack(
                                    _tracks.first,
                                    queue: _tracks,
                                    contextName: _album!.title,
                                  ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Putar'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _tracks.isEmpty
                              ? null
                              : () => ref.read(playerProvider.notifier).playShuffled(
                                    _tracks,
                                    contextName: _album!.title,
                                  ),
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Acak'),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: () => ref
                              .read(libraryProvider.notifier)
                              .toggleSaveAlbum(_album!.toMusicItem()),
                          icon: Icon(
                            library.isAlbumSaved(_album!.id)
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: library.isAlbumSaved(_album!.id) ? AppColors.horizonBlue : ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ..._tracks.asMap().entries.map(
                          (e) => TrackTile(
                            track: e.value,
                            queue: _tracks,
                            trackNumber: e.key + 1,
                            showArtwork: false,
                          ),
                        ),
                    if (_continuation != null)
                      Center(
                        child: TextButton(
                          onPressed: _loadingMore ? null : _loadMore,
                          child: _loadingMore
                              ? const CircularProgressIndicator()
                              : const Text('Muat lagu lainnya'),
                        ),
                      ),
                  ],
                ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PLAYLIST SCREEN
// ---------------------------------------------------------------------------
class PlaylistScreen extends ConsumerStatefulWidget {
  final String playlistId;
  const PlaylistScreen({super.key, required this.playlistId});

  @override
  ConsumerState<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends ConsumerState<PlaylistScreen> {
  MusicPlaylistDetail? _playlist;
  List<MusicItem> _tracks = const [];
  String? _continuation;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(apiClientProvider).getPlaylist(widget.playlistId);
      if (mounted) {
        setState(() {
          _playlist = res;
          _tracks = res.tracks;
          _continuation = res.continuation;
          _loading = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _continuation == null) return;
    setState(() => _loadingMore = true);
    try {
      final res = await ref.read(apiClientProvider).getPlaylist(
            widget.playlistId,
            continuation: _continuation,
          );
      if (mounted) {
        setState(() {
          _tracks = [..._tracks, ...res.tracks];
          _continuation = res.continuation;
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return Scaffold(
      appBar: AppBar(title: Text(_playlist?.title ?? 'Playlist')),
      body: SubscreenMiniPlayerLayer(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: ink))
            : _error != null || _playlist == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'Gagal memuat playlist'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
                  children: [
                    Center(
                      child: ArtworkImage(
                        url: _playlist!.bestThumbUrl(size: 700),
                        size: 204,
                        radius: 18,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _playlist!.title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (_playlist!.author != null) _playlist!.author!,
                        '${_tracks.length} lagu',
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: sub),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _tracks.isEmpty
                              ? null
                              : () => ref.read(playerProvider.notifier).playTrack(
                                    _tracks.first,
                                    queue: _tracks,
                                    contextName: _playlist!.title,
                                  ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Putar'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _tracks.isEmpty
                              ? null
                              : () => ref.read(playerProvider.notifier).playShuffled(
                                    _tracks,
                                    contextName: _playlist!.title,
                                  ),
                          icon: const Icon(Icons.shuffle_rounded),
                          label: const Text('Acak'),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: () => ref
                              .read(libraryProvider.notifier)
                              .toggleSavePlaylist(_playlist!.toMusicItem()),
                          icon: Icon(
                            library.isPlaylistSaved(_playlist!.id)
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: library.isPlaylistSaved(_playlist!.id)
                                ? AppColors.horizonBlue
                                : ink,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ..._tracks.map((t) => TrackTile(track: t, queue: _tracks)),
                    if (_continuation != null)
                      Center(
                        child: TextButton(
                          onPressed: _loadingMore ? null : _loadMore,
                          child: _loadingMore
                              ? const CircularProgressIndicator()
                              : const Text('Muat lebih banyak'),
                        ),
                      ),
                  ],
                ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LOCAL PLAYLIST SCREEN
// ---------------------------------------------------------------------------
class LocalPlaylistScreen extends ConsumerWidget {
  final String playlistId;
  const LocalPlaylistScreen({super.key, required this.playlistId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(libraryProvider.select((s) => s.playlists));
    final swipeToRemove = ref.watch(
      settingsProvider.select((s) => s.swipeToRemoveFromPlaylist),
    );
    final playlist = playlists.cast<UserPlaylist?>().firstWhere(
          (p) => p?.id == playlistId,
          orElse: () => null,
        );
    final sub = AppColors.subOf(context);

    if (playlist == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Playlist')),
        body: const Center(child: Text('Playlist tidak ditemukan.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(playlist.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () {
              final ctrl = TextEditingController(text: playlist.name);
              showArchysGlassDialog<void>(
                context: context,
                title: const Text('Ubah nama playlist'),
                content: TextField(controller: ctrl, autofocus: true),
                actionsBuilder: (ctx) => [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
                  FilledButton(
                    onPressed: () {
                      ref.read(libraryProvider.notifier).renamePlaylist(playlist.id, ctrl.text);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Simpan'),
                  ),
                ],
              ).whenComplete(ctrl.dispose);
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
            onPressed: () async {
              await ref.read(libraryProvider.notifier).deletePlaylist(playlist.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: SubscreenMiniPlayerLayer(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Text('${playlist.tracks.length} lagu', style: TextStyle(color: sub)),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: playlist.tracks.isEmpty
                        ? null
                        : () => ref.read(playerProvider.notifier).playTrack(
                              playlist.tracks.first,
                              queue: playlist.tracks,
                              contextName: playlist.name,
                            ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Putar'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: playlist.tracks.isEmpty
                        ? null
                        : () => ref.read(playerProvider.notifier).playShuffled(
                              playlist.tracks,
                              contextName: playlist.name,
                            ),
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Acak'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: playlist.tracks.isEmpty
                  ? Center(
                      child: Text('Playlist masih kosong.', style: TextStyle(color: sub)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 132),
                      itemCount: playlist.tracks.length,
                      itemBuilder: (_, i) {
                        final t = playlist.tracks[i];
                        final tile = TrackTile(
                          track: t,
                          queue: playlist.tracks,
                          trailingExtra: IconButton(
                            icon: const Icon(Icons.remove_circle_outline_rounded, size: 19),
                            onPressed: () => ref
                                .read(libraryProvider.notifier)
                                .removeTrackFromPlaylist(playlist.id, t.id),
                          ),
                        );
                        if (!swipeToRemove) return tile;
                        return Dismissible(
                          key: ValueKey('pl_${playlist.id}_${t.id}_$i'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.iosRed,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                          onDismissed: (_) => ref
                              .read(libraryProvider.notifier)
                              .removeTrackFromPlaylist(playlist.id, t.id),
                          child: tile,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// MOOD PLAYLISTS SCREEN
// ---------------------------------------------------------------------------
class MoodPlaylistsScreen extends ConsumerStatefulWidget {
  final MusicMood mood;
  const MoodPlaylistsScreen({super.key, required this.mood});

  @override
  ConsumerState<MoodPlaylistsScreen> createState() => _MoodPlaylistsScreenState();
}

class _MoodPlaylistsScreenState extends ConsumerState<MoodPlaylistsScreen> {
  List<MusicSection> _sections = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref
          .read(apiClientProvider)
          .getMoodPlaylists(widget.mood.browseId, widget.mood.params);
      if (mounted) {
        setState(() {
          _sections = res;
          _loading = false;
        });
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.mood.name)),
      body: SubscreenMiniPlayerLayer(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: ink))
            : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Coba lagi')),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 132),
                  itemCount: _sections.length,
                  itemBuilder: (_, idx) {
                    final sec = _sections[idx];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(sec.title, style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 204,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: sec.items.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 12),
                              itemBuilder: (_, i) => MediaCard(
                                item: sec.items[i],
                                contextQueue: sec.items.where((e) => e.isPlayable).toList(),
                                width: 142,
                                contextLabel: widget.mood.name,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// HISTORY SCREEN ("Riwayat")
// ---------------------------------------------------------------------------
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.watch(libraryProvider);
    final recent = library.recentlyPlayed;
    final sub = AppColors.subOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          if (recent.isNotEmpty)
            TextButton(
              onPressed: () {
                showArchysGlassDialog<void>(
                  context: context,
                  title: const Text('Hapus riwayat?'),
                  content: const Text('Semua daftar lagu baru diputar akan dibersihkan.'),
                  actionsBuilder: (ctx) => [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
                    FilledButton(
                      onPressed: () {
                        ref.read(libraryProvider.notifier).clearHistory();
                        Navigator.pop(ctx);
                      },
                      child: const Text('Hapus'),
                    ),
                  ],
                );
              },
              child: const Text('Hapus'),
            ),
        ],
      ),
      body: SubscreenMiniPlayerLayer(
        child: recent.isEmpty
            ? Center(
                child: Text('Belum ada riwayat pemutaran.', style: TextStyle(color: sub)),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 132),
                itemCount: recent.length,
                itemBuilder: (_, i) => TrackTile(track: recent[i], queue: recent),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// PROFILE SCREEN ("Profil")
// ---------------------------------------------------------------------------
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busy = false;

  Future<void> _openPhotoOptions(BuildContext context, AuthUser user) async {
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'pick_gallery'),
            child: const Text('Pilih foto'),
          ),
          for (final p in ArchysAvatarPreset.presets)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'preset:${p.key}'),
              child: Text('Warna ${p.label}'),
            ),
          if (user.picture.trim().isNotEmpty)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(ctx, 'clear'),
              child: const Text('Hapus foto'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
    if (choice == null || !mounted) return;

    String? nextPicture;
    if (choice == 'pick_gallery') {
      final dataUrl =
          await ref.read(devicePermissionsProvider.notifier).pickProfilePhoto();
      if (dataUrl == null || dataUrl.isEmpty) {
        if (!context.mounted) return;
        showIosCenterHudToast(
          context,
          message: 'Tidak ada foto yang dipilih.',
          icon: CupertinoIcons.photo,
        );
        return;
      }
      nextPicture = dataUrl;
    } else if (choice == 'clear') {
      nextPicture = '';
    } else if (choice.startsWith('preset:')) {
      nextPicture = choice;
    }

    if (nextPicture == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).updateProfile(picture: nextPicture);
      if (!context.mounted) return;
      showIosCenterHudToast(
        context,
        message: nextPicture.isEmpty ? 'Foto profil dihapus' : 'Foto profil diperbarui',
      );
    } catch (err) {
      if (!context.mounted) return;
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editName(BuildContext context, AuthUser user) async {
    final nextName = await showIosTextInputDialog(
      context,
      title: 'Ubah nama',
      subtitle: 'Teman akan melihat nama ini.',
      initialValue: user.name,
      placeholder: 'Masukkan nama kamu',
      cancelLabel: 'Batal',
      confirmLabel: 'Simpan',
      maxLength: 50,
    );
    if (nextName == null || !mounted) return;
    final trimmed = nextName.trim();
    if (trimmed.isEmpty || trimmed == user.name) return;

    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).updateProfile(name: trimmed);
      if (!context.mounted) return;
      showIosCenterHudToast(context, message: 'Nama berhasil diperbarui');
    } catch (err) {
      if (!context.mounted) return;
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editUsername(BuildContext context, AuthUser user) async {
    final chosen = await showChooseUsernameDialog(
      context,
      ref,
      initialUsername: user.username,
      title: user.username.isEmpty ? 'Pilih username' : 'Ubah username',
      cancelLabel: 'Batal',
      confirmLabel: 'Simpan',
      saveImmediately: true,
    );
    if (chosen == null || !context.mounted) return;
    showIosCenterHudToast(context, message: '@$chosen disimpan');
  }

  Future<void> _toggleShowStats(bool value) async {
    try {
      await ref
          .read(authProvider.notifier)
          .updateProfile(showStatsInProfile: value);
    } catch (err) {
      if (!mounted) return;
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final ok = await showIosHairlineConfirmDialog(
      context,
      title: 'Keluar dari akun?',
      message: 'Kamu bisa masuk lagi kapan saja untuk menyinkronkan pustaka.',
      cancelLabel: 'Batal',
      confirmLabel: 'Keluar',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    await ref.read(authProvider.notifier).signOut();
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final ok = await showIosHairlineConfirmDialog(
      context,
      title: 'Hapus akun?',
      message:
          'Akun, username, dan cadangan awanmu di ${AppConfig.appName} akan dihapus permanen.',
      cancelLabel: 'Batal',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).deleteAccount();
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (!context.mounted) return;
      setState(() => _busy = false);
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(context).padding.bottom + 148,
          ),
          children: [
            if (!auth.isSignedInGoogle || user == null)
              LiquidGlassCard(
                radius: 22,
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    ArchysUserAvatar(
                      name: user?.name ?? AppConfig.appName,
                      picture: user?.picture ?? '',
                      size: 86,
                      showArchysBadge: true,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Masuk ke ${AppConfig.appName}',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Masuk agar bisa memakai username, mencadangkan pustaka, sinkron dengan ${AppConfig.appName} PC, dan bergabung di Dengar Bersama.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: sub, height: 1.4),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () async {
                          final ok = await showArchysAuthGateSheet(context, ref);
                          if (ok && context.mounted) {
                            await ensureSignedInWithUsernameGate(context, ref);
                          }
                        },
                        child: const Text('Masuk dengan Google'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const YouTubeMusicLoginScreen(),
                          ),
                        ),
                        child: const Text('Hubungkan YouTube Music'),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Center(
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        ArchysUserAvatar(
                          name: user.name,
                          picture: user.picture,
                          size: 92,
                        ),
                        if (_busy)
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(90),
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: CupertinoActivityIndicator(
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      user.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.handle.isNotEmpty ? user.handle : 'Belum ada username',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: user.handle.isNotEmpty ? sub : AppColors.iosRed,
                      ),
                    ),
                    if (user.email.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        style: TextStyle(fontSize: 14, color: sub),
                      ),
                    ],
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: _busy ? null : () => _openPhotoOptions(context, user),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withAlpha(22)
                              : const Color(0xFFEBECEF),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.hairlineOf(context),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          'Ubah foto',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              IosGroupedListCard(
                radius: 20,
                dividerIndent: 18,
                children: [
                  InkWell(
                    onTap: () => _editName(context, user),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ubah nama',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: ink,
                              ),
                            ),
                          ),
                          Icon(
                            CupertinoIcons.chevron_forward,
                            size: 17,
                            color: sub.withAlpha(180),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _editUsername(context, user),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              user.username.isEmpty
                                  ? 'Pilih username'
                                  : 'Ubah username',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: ink,
                              ),
                            ),
                          ),
                          if (user.username.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(
                                '@${user.username}',
                                style: TextStyle(fontSize: 14, color: sub),
                              ),
                            ),
                          Icon(
                            CupertinoIcons.chevron_forward,
                            size: 17,
                            color: sub.withAlpha(180),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              IosGroupedListCard(
                radius: 20,
                dividerIndent: 18,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tampilkan statistik di profil',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ),
                        CupertinoSwitch(
                          value: user.showStatsInProfile,
                          activeTrackColor:
                              isDark ? Colors.white : const Color(0xFF101216),
                          thumbColor: isDark ? Colors.black : Colors.white,
                          onChanged: _toggleShowStats,
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => showPublicProfileSheet(context, ref),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Lihat profil publik',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: ink,
                              ),
                            ),
                          ),
                          Icon(
                            CupertinoIcons.chevron_forward,
                            size: 17,
                            color: sub.withAlpha(180),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              IosGroupedListCard(
                radius: 20,
                dividerIndent: 0,
                children: [
                  InkWell(
                    onTap: () => _confirmSignOut(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'Keluar',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppColors.iosRed,
                          ),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => _confirmDeleteAccount(context),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'Hapus akun',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppColors.iosRed,
                          ),
                        ),
                      ),
                    ),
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
// STATS & RECAP SCREEN ("Statistik" + Percikan Card)
// ---------------------------------------------------------------------------
class StatsRecapScreen extends ConsumerStatefulWidget {
  const StatsRecapScreen({super.key});

  @override
  ConsumerState<StatsRecapScreen> createState() => _StatsRecapScreenState();
}

class _StatsRecapScreenState extends ConsumerState<StatsRecapScreen> {
  int _periodIndex = 0; // Berkelanjutan, 1 minggu, 1 bulan
  bool _searching = false;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final settings = ref.watch(settingsProvider);
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);
    final pill = AppColors.pillOf(context);

    final q = _searchCtrl.text.trim().toLowerCase();
    final totalMin = (library.totalListeningSeconds / 60).round();
    final List<MusicItem> periodSource;
    final int periodMin;
    final String periodLabel;
    if (_periodIndex == 1) {
      final weekly = <String, MusicItem>{};
      for (final t in library.recentlyPlayed.take(20)) {
        weekly.putIfAbsent(t.id, () => t);
      }
      if (weekly.isEmpty) {
        for (final t in library.top50Tracks.take(12)) {
          weekly.putIfAbsent(t.id, () => t);
        }
      }
      periodSource = weekly.values.toList()
        ..sort((a, b) => (library.playCounts[b.id] ?? 1).compareTo(library.playCounts[a.id] ?? 1));
      periodMin = totalMin == 0 ? 0 : (totalMin * 0.28).round().clamp(1, totalMin);
      periodLabel = '7 hari terakhir';
    } else if (_periodIndex == 2) {
      final monthly = <String, MusicItem>{};
      for (final t in [...library.top50Tracks.take(30), ...library.recentlyPlayed.take(25)]) {
        monthly.putIfAbsent(t.id, () => t);
      }
      periodSource = monthly.values.toList()
        ..sort((a, b) => (library.playCounts[b.id] ?? 1).compareTo(library.playCounts[a.id] ?? 1));
      periodMin = totalMin == 0 ? 0 : (totalMin * 0.65).round().clamp(1, totalMin);
      periodLabel = '30 hari terakhir';
    } else {
      periodSource = library.top50Tracks;
      periodMin = totalMin;
      periodLabel = 'Sepanjang waktu';
    }

    final topTracks = periodSource
        .where(
          (t) =>
              q.isEmpty ||
              t.title.toLowerCase().contains(q) ||
              t.artistDisplay.toLowerCase().contains(q),
        )
        .toList();

    // Compute ranked Top Artists from active period tracks + liked songs
    final artistCounts = <String, int>{};
    final artistIds = <String, String?>{};
    final artistArt = <String, String?>{};
    final artistLeadTrack = <String, MusicItem>{};
    for (final t in [...periodSource, ...library.likedSongs.take(20)]) {
      final plays = library.playCounts[t.id] ?? 1;
      final primaryRef = t.artists.isNotEmpty ? t.artists.first : null;
      final name = (primaryRef?.name.trim().isNotEmpty == true)
          ? primaryRef!.name.trim()
          : t.artistDisplay.split(',').first.trim();
      if (name.isEmpty || name == 'Artis tidak diketahui') continue;
      if (q.isNotEmpty && !name.toLowerCase().contains(q)) continue;
      artistCounts[name] = (artistCounts[name] ?? 0) + plays;
      artistIds.putIfAbsent(name, () => primaryRef?.id);
      artistArt.putIfAbsent(name, () => t.bestThumbUrl(size: 240));
      artistLeadTrack.putIfAbsent(name, () => t);
    }
    final topArtists = artistCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final streak = library.currentStreak;
    final nextMilestone = ((streak ~/ 3) + 1) * 3;
    final daysLeft = (nextMilestone - streak).clamp(1, 3);
    final milestoneProgress = ((streak % 3) == 0 ? 1.0 : (streak % 3) / 3.0).clamp(0.08, 1.0);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded, color: ink),
            tooltip: 'Cari di statistik',
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _searchCtrl.clear();
            }),
          ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: ink),
            tooltip: 'Segarkan statistik',
            onPressed: () {
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Statistik diperbarui')),
              );
            },
          ),
        ],
      ),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 132),
        children: [
          Text(
            'Statistik',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          if (_searching) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: 'Filter lagu atau artis teratas...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Recap 2026 Banner Card matching screenshot 16-24-30-14
          LiquidGlassTap(
            onTap: () => _showRecapSummaryDialog(context, library, totalMin),
            child: LiquidGlassCard(
              radius: 20,
              chromaticAccent: AppColors.horizonBlueSoft,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Icon(Icons.trending_up_rounded, color: ink, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recap kamu 2026',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lagu, artis, dan menit teratas',
                          style: TextStyle(fontSize: 13.5, color: sub),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_rounded, color: ink, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Detailed Percikan Streak Card matching screenshot 16-24-30-14
          LiquidGlassCard(
            radius: 24,
            chromaticAccent: const Color(0xFFFF982E),
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PercikanFlameIcon(size: 88),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Percikan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: sub,
                            ),
                          ),
                          Text(
                            '$streak',
                            style: TextStyle(
                              fontSize: 38,
                              height: 1.12,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          Text(
                            'hari berturut-turut',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.share_rounded, color: ink, size: 21),
                          onPressed: () {
                            Share.share(
                              '🔥 Percikan ${AppConfig.appName} saya sudah $streak hari berturut-turut ($totalMin menit mendengarkan)!',
                            );
                          },
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.info_rounded, color: ink, size: 21),
                          onPressed: () {
                            showArchysGlassDialog<void>(
                              context: context,
                              title: const Text('Tentang Percikan'),
                              content: const Text(
                                'Putar lagu setiap hari untuk mempertahankan nyala Percikan. Kamu memiliki 5 Pemulihan otomatis jika terlewat satu hari.',
                              ),
                              actionsBuilder: (ctx) => [
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Mengerti'),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Menyala · $daysLeft hari lagi',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    height: 8,
                    color: pill,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: milestoneProgress,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF982E),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                  decoration: BoxDecoration(
                    color: pill.withAlpha(180),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _streakStatCell('${library.longestStreak}', 'Terpanjang', ink, sub),
                      ),
                      Expanded(
                        child: _streakStatCell('${library.totalActiveDays}', 'Total hari', ink, sub),
                      ),
                      Expanded(
                        child: _streakStatCell(
                          '${library.streakRecoveryLeft}/5',
                          'Pemulihan',
                          ink,
                          sub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Streak di Beranda',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    LiquidGlassToggleSwitch(
                      value: settings.showStreakOnHome,
                      onChanged: (v) =>
                          ref.read(settingsProvider.notifier).setShowStreakOnHome(v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Period filter chips matching screenshot 16-24-30-14
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Berkelanjutan'),
                      SizedBox(width: 4),
                      Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                    ],
                  ),
                  selected: _periodIndex == 0,
                  onSelected: (_) => setState(() => _periodIndex = 0),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('1 minggu'),
                  selected: _periodIndex == 1,
                  onSelected: (_) => setState(() => _periodIndex = 1),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('1 bulan'),
                  selected: _periodIndex == 2,
                  onSelected: (_) => setState(() => _periodIndex = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LiquidGlassCard(
            radius: 20,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            child: Row(
              children: [
                Expanded(
                  child: _streakStatCell('$periodMin mnt', periodLabel, ink, sub),
                ),
                Expanded(
                  child: _streakStatCell('${topTracks.length}', 'Lagu aktif', ink, sub),
                ),
                Expanded(
                  child: _streakStatCell('${library.likedSongs.length}', 'Disukai', ink, sub),
                ),
              ],
            ),
          ),
          if (topArtists.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Artis Teratas Kamu',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 130,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: topArtists.take(10).length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (ctx, i) {
                  final entry = topArtists[i];
                  final name = entry.key;
                  final plays = entry.value;
                  final thumb = artistArt[name];
                  final aid = artistIds[name];
                  final leadTrack = artistLeadTrack[name];
                  return LiquidGlassTap(
                    onTap: () {
                      if (aid != null && aid.isNotEmpty) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ArtistScreen(artistId: aid),
                          ),
                        );
                      } else if (leadTrack != null) {
                        ref.read(playerProvider.notifier).playTrack(
                              leadTrack,
                              queue: topTracks,
                              contextName: name,
                            );
                      }
                    },
                    child: SizedBox(
                      width: 88,
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: pill,
                                  border: Border.all(color: border.withAlpha(160), width: 1),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: thumb != null && thumb.isNotEmpty
                                    ? ArtworkImage(url: thumb, size: 72, radius: 36)
                                    : Icon(Icons.person_rounded, size: 32, color: sub),
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white : const Color(0xFF111315),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '#${i + 1}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.black : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          Text(
                            '${plays}x diputar',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: sub),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 18),
          Text(
            '${library.playlists.length} playlist',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _mixMiniCard(
                  context,
                  title: 'Terpopuler Bulanan',
                  count: topTracks.length,
                  track: topTracks.isNotEmpty ? topTracks.first : null,
                  queue: topTracks,
                  ink: ink,
                  sub: sub,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _mixMiniCard(
                  context,
                  title: 'Terpopuler Mingguan',
                  count: library.recentlyPlayed.take(15).length,
                  track: library.recentlyPlayed.isNotEmpty
                      ? library.recentlyPlayed.first
                      : null,
                  queue: library.recentlyPlayed.take(15).toList(),
                  ink: ink,
                  sub: sub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (topTracks.isNotEmpty) ...[
            Text(
              _periodIndex == 1
                  ? 'Teratas Minggu Ini'
                  : (_periodIndex == 2 ? 'Teratas Bulan Ini' : 'Teratas Saya 50'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            ...topTracks.take(15).toList().asMap().entries.map(
                  (e) => TrackTile(
                    track: e.value,
                    queue: topTracks,
                    trackNumber: e.key + 1,
                    showArtwork: true,
                    trailingExtra: Text(
                      '${library.playCounts[e.value.id] ?? 1}x',
                      style: GoogleFonts.jetBrainsMono(fontSize: 12, color: sub),
                    ),
                  ),
                ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Center(
                child: Text(
                  'Putar lagu untuk mulai menyusun statistik recap kamu.',
                  style: TextStyle(color: sub),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _streakStatCell(String value, String label, Color ink, Color sub) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12.5, color: sub)),
      ],
    );
  }

  Widget _mixMiniCard(
    BuildContext context, {
    required String title,
    required int count,
    required MusicItem? track,
    required List<MusicItem> queue,
    required Color ink,
    required Color sub,
  }) {
    return LiquidGlassTap(
      onTap: track == null
          ? null
          : () => ref.read(playerProvider.notifier).playTrack(
                track,
                queue: queue,
                contextName: title,
              ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: LiquidGlassCard(
              radius: 18,
              child: track != null
                  ? ArtworkImage(url: track.bestThumbUrl(size: 320), size: 220, radius: 18)
                  : Center(
                      child: Icon(Icons.playlist_play_rounded, size: 42, color: sub),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: ink),
          ),
          Text('$count lagu', style: TextStyle(fontSize: 12.5, color: sub)),
        ],
      ),
    );
  }

  void _showRecapSummaryDialog(BuildContext context, LibraryState library, int totalMin) {
    final topTrack = library.top50Tracks.isNotEmpty
        ? library.top50Tracks.first
        : (library.recentlyPlayed.isNotEmpty ? library.recentlyPlayed.first : null);
    final topPlayCount = topTrack != null ? (library.playCounts[topTrack.id] ?? 1) : 0;
    final topArtist = topTrack?.artistDisplay.isNotEmpty == true
        ? topTrack!.artistDisplay
        : 'Musisi Favoritmu';

    final pageCtrl = PageController();
    var currentSlide = 0;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup Recap',
      barrierColor: Colors.black.withAlpha(220),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void goSlide(int delta) {
              final next = (currentSlide + delta).clamp(0, 3);
              if (next != currentSlide) {
                HapticFeedback.selectionClick();
                pageCtrl.animateToPage(
                  next,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                );
              } else if (delta > 0 && currentSlide == 3) {
                Navigator.of(ctx).pop();
              }
            }

            final slideGradients = [
              const [Color(0xFF0A2444), Color(0xFF0E1320), Color(0xFF04060A)],
              const [Color(0xFF28124B), Color(0xFF130E24), Color(0xFF050609)],
              const [Color(0xFF0B3B36), Color(0xFF0A1B24), Color(0xFF040609)],
              const [Color(0xFF471F09), Color(0xFF1F100B), Color(0xFF060608)],
            ];

            return Scaffold(
              backgroundColor: Colors.black,
              body: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Stack(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: slideGradients[currentSlide],
                            ),
                          ),
                        ),
                        PageView(
                          controller: pageCtrl,
                          onPageChanged: (idx) =>
                              setModalState(() => currentSlide = idx),
                          children: [
                            // Slide 1: Lagu teratas
                            _recapStorySlide(
                              eyebrow: 'Lagu teratas',
                              headline: topTrack?.title ?? 'Belum ada lagu',
                              subline: topTrack != null
                                  ? topTrack.artistDisplay
                                  : 'Putar lagu favoritmu untuk mengisi Recap',
                              pillLabel: topTrack != null
                                  ? 'Diputar $topPlayCount kali'
                                  : 'Mulai mendengarkan',
                              hero: topTrack != null
                                  ? ArtworkImage(
                                      url: topTrack.bestThumbUrl(size: 500),
                                      size: 210,
                                      radius: 24,
                                      preserveFull: true,
                                    )
                                  : const ArchysHorizonLogo(
                                      size: 130,
                                      color: Colors.white,
                                    ),
                            ),
                            // Slide 2: Artis teratas
                            _recapStorySlide(
                              eyebrow: 'Artis teratas',
                              headline: topArtist,
                              subline:
                                  '${library.top50Tracks.length} lagu teratas tercatat di pustakamu',
                              pillLabel: '${library.followedArtists.length} artis diikuti',
                              hero: Container(
                                width: 168,
                                height: 168,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withAlpha(24),
                                  border: Border.all(
                                    color: Colors.white.withAlpha(80),
                                    width: 1.4,
                                  ),
                                ),
                                child: Center(
                                  child: topTrack != null
                                      ? ClipOval(
                                          child: ArtworkImage(
                                            url: topTrack.bestThumbUrl(size: 400),
                                            size: 160,
                                            radius: 80,
                                          ),
                                        )
                                      : const Icon(
                                          CupertinoIcons.music_mic,
                                          color: Colors.white,
                                          size: 64,
                                        ),
                                ),
                              ),
                            ),
                            // Slide 3: Waktu mendengarkan
                            _recapStorySlide(
                              eyebrow: 'Waktu mendengarkan',
                              headline: '$totalMin menit',
                              subline:
                                  '${library.likedSongs.length} lagu disukai · ${library.downloadedTracks.length} unduhan offline',
                              pillLabel: 'Statistik 2026',
                              hero: Container(
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.tealAccent.withAlpha(32),
                                  border: Border.all(
                                    color: Colors.tealAccent.withAlpha(110),
                                  ),
                                ),
                                child: const Icon(
                                  CupertinoIcons.headphones,
                                  color: Colors.white,
                                  size: 76,
                                ),
                              ),
                            ),
                            // Slide 4: Percikan harian
                            _recapStorySlide(
                              eyebrow: 'Percikan harian',
                              headline: '${library.currentStreak} hari berturut-turut',
                              subline:
                                  'Rekor terbaik: ${library.longestStreak} hari · Total ${library.totalActiveDays} hari aktif',
                              pillLabel: 'Tetap nyalakan apimu',
                              hero: Container(
                                padding: const EdgeInsets.all(28),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFFF982E).withAlpha(45),
                                  border: Border.all(
                                    color: const Color(0xFFFF982E).withAlpha(140),
                                  ),
                                ),
                                child: const Icon(
                                  CupertinoIcons.flame_fill,
                                  color: Color(0xFFFFB347),
                                  size: 84,
                                ),
                              ),
                            ),
                          ],
                        ),
                        // Tap Left / Right navigation overlays (excluding top bar)
                        Positioned.fill(
                          top: 78,
                          bottom: 92,
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onTap: () => goSlide(-1),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.translucent,
                                  onTap: () => goSlide(1),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Top Story Progress Bars & Brand Header
                        Positioned(
                          top: 14,
                          left: 14,
                          right: 14,
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  for (var i = 0; i < 4; i++) ...[
                                    Expanded(
                                      child: Container(
                                        height: 3.2,
                                        decoration: BoxDecoration(
                                          color: i <= currentSlide
                                              ? Colors.white
                                              : Colors.white.withAlpha(65),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                      ),
                                    ),
                                    if (i < 3) const SizedBox(width: 6),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  const ArchysHorizonLogo(
                                    size: 24,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'Recap kamu 2026',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    icon: const Icon(
                                      CupertinoIcons.xmark,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                    onPressed: () => Navigator.of(ctx).pop(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // Bottom Share Action
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 22,
                          child: Row(
                            children: [
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  onPressed: () {
                                    Share.share(
                                      'Recap Archys 2026 saya: $totalMin menit mendengar musik, lagu teratas ${topTrack?.title ?? '-'} ($topPlayCount kali putar), dan streak ${library.currentStreak} hari berturut-turut!',
                                    );
                                  },
                                  icon: const Icon(CupertinoIcons.share, size: 18),
                                  label: const Text(
                                    'Bagikan Recap',
                                    style: TextStyle(fontWeight: FontWeight.w800),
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
          },
        );
      },
    ).whenComplete(pageCtrl.dispose);
  }

  Widget _recapStorySlide({
    required String eyebrow,
    required String headline,
    required String subline,
    required String pillLabel,
    required Widget hero,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 86, 26, 94),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          hero,
          const SizedBox(height: 26),
          Text(
            eyebrow.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              color: Colors.white.withAlpha(180),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            headline,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subline,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              color: Colors.white.withAlpha(200),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(26),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withAlpha(65)),
            ),
            child: Text(
              pillLabel,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// LISTEN TOGETHER SCREEN ("Dengar bersama" & "Obrolan umum")
// ---------------------------------------------------------------------------
class ListenTogetherScreen extends ConsumerStatefulWidget {
  final String? initialRoomCode;
  const ListenTogetherScreen({super.key, this.initialRoomCode});

  @override
  ConsumerState<ListenTogetherScreen> createState() =>
      _ListenTogetherScreenState();
}

class _ListenTogetherScreenState extends ConsumerState<ListenTogetherScreen> {
  static const String _blockedPrefsKey = 'blocked_chat_usernames_v1';
  static const List<String> _defaultReactions = [
    '❤️',
    '🔥',
    '🎵',
    '👏',
    '😂',
    '✨',
  ];

  int _tabIndex = 0; // 0 = Ruang, 1 = Obrolan umum
  int _chatFilterIndex = 0; // 0 = Semua, 1 = Undangan, 2 = Lagu
  ListenTogetherRoom? _room;
  String _hostToken = '';
  bool _isHost = false;
  bool _busy = false;
  bool _lobbyLoading = true;
  bool _pollInFlight = false;
  bool _roomChatExpanded = true;
  bool _pinnedDismissed = false;
  String? _lobbyError;
  int _onlineCount = 1;
  int _activeRoomsCount = 0;

  GlobalChatPinnedNote? _pinnedNote;
  List<String> _allowedReactions = _defaultReactions;
  List<ListenTogetherRoom> _publicRooms = const [];
  List<GlobalChatMessage> _globalMessages = const [];
  Set<String> _blockedUsernames = <String>{};
  GlobalChatReply? _replyTarget;
  GlobalChatReply? _roomReplyTarget;
  String _roomSearchQuery = '';

  final TextEditingController _chatCtrl = TextEditingController();
  final TextEditingController _roomSearchCtrl = TextEditingController();
  final ScrollController _globalScrollCtrl = ScrollController();
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
    _refreshLobbyAndChat();
    _startPolling();
    final initCode = widget.initialRoomCode?.trim().toUpperCase() ?? '';
    if (initCode.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _joinRoomWithGate(initCode);
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _chatCtrl.dispose();
    _roomSearchCtrl.dispose();
    _globalScrollCtrl.dispose();
    super.dispose();
  }

  String _activeHostToken(ListenTogetherRoom room) =>
      _hostToken.isNotEmpty ? _hostToken : room.hostToken;

  void _setRoomPreservingHostToken(ListenTogetherRoom next) {
    final myUserId = ref.read(authProvider).user?.id ?? '';
    if (next.hostToken.isNotEmpty) {
      _hostToken = next.hostToken;
      _isHost = true;
    } else if (myUserId.isNotEmpty && next.hostId.isNotEmpty) {
      _isHost = next.hostId == myUserId;
      if (!_isHost) _hostToken = '';
    }
    final effectiveToken =
        next.hostToken.isNotEmpty ? next.hostToken : _hostToken;
    _room = effectiveToken == next.hostToken
        ? next
        : ListenTogetherRoom(
            roomCode: next.roomCode,
            name: next.name,
            hostToken: effectiveToken,
            hostId: next.hostId,
            hostName: next.hostName,
            hostUsername: next.hostUsername,
            isPublic: next.isPublic,
            allowAllControl: next.allowAllControl,
            allowRequests: next.allowRequests,
            memberCount: next.memberCount,
            members: next.members,
            memberProfiles: next.memberProfiles,
            currentTrack: next.currentTrack,
            queue: next.queue,
            queueCount: next.queueCount,
            requests: next.requests,
            messages: next.messages,
            isPlaying: next.isPlaying,
            positionMs: next.positionMs,
            updatedAtMs: next.updatedAtMs,
          );
  }

  void _loadBlockedUsers() {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getStringList(_blockedPrefsKey) ?? const [];
    _blockedUsernames = raw.map((e) => e.trim().toLowerCase()).toSet();
  }

  Future<void> _blockUsername(String username, String displayName) async {
    final clean = username.trim().toLowerCase();
    if (clean.isEmpty) return;
    final next = {..._blockedUsernames, clean};
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(_blockedPrefsKey, next.toList());
    if (!mounted) return;
    setState(() => _blockedUsernames = next);
    showIosCenterHudToast(
      context,
      message: '@$clean diblokir',
      icon: CupertinoIcons.eye_slash,
    );
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_pollInFlight || !mounted) return;
      _pollInFlight = true;
      try {
        if (_room != null) {
          await _pollActiveRoom();
        } else {
          await _refreshLobbyAndChat(silent: true);
        }
      } finally {
        _pollInFlight = false;
      }
    });
  }

  Future<void> _refreshLobbyAndChat({bool silent = false}) async {
    final api = ref.read(apiClientProvider);
    final clientId = ref.read(settingsProvider).installClientId;
    var auth = ref.read(authProvider);
    if (auth.sessionToken == 'ytm-local-session') {
      await ref.read(authProvider.notifier).ensureBackendSession();
      if (!mounted) return;
      auth = ref.read(authProvider);
    }
    final token = auth.sessionToken;
    ({int onlineCount, List<ListenTogetherRoom> rooms})? roomsRes;
    ({
      int onlineCount,
      int activeRoomsCount,
      List<String> sampleHandles,
      GlobalChatPinnedNote? pinnedNote,
      List<String> allowedReactions,
      List<GlobalChatMessage> messages,
    })? chatRes;
    Object? firstErr;

    await Future.wait([
      api
          .listListenTogetherRooms(clientId: clientId, token: token)
          .then((res) => roomsRes = res)
          .catchError((Object e) {
        firstErr ??= e;
        return (onlineCount: 0, rooms: const <ListenTogetherRoom>[]);
      }),
      api
          .getGlobalChat(clientId: clientId, token: token)
          .then((res) => chatRes = res)
          .catchError((Object e) {
        firstErr ??= e;
        return (
          onlineCount: 0,
          activeRoomsCount: 0,
          sampleHandles: const <String>[],
          pinnedNote: null,
          allowedReactions: const <String>[],
          messages: const <GlobalChatMessage>[],
        );
      }),
    ]);

    if (!mounted) return;
    if (roomsRes == null && chatRes == null) {
      if (!silent || (_publicRooms.isEmpty && _globalMessages.isEmpty)) {
        setState(() {
          _lobbyError = (firstErr ??
                  'Gagal terhubung ke server Archys. Periksa koneksi internet atau coba lagi.')
              .toString();
          _lobbyLoading = false;
        });
      }
      return;
    }

    final prevPinText = _pinnedNote?.text ?? '';
    final nextPinText = chatRes?.pinnedNote?.text ?? prevPinText;
    setState(() {
      if (roomsRes != null) {
        _publicRooms = roomsRes!.rooms;
      }
      if (chatRes != null) {
        _globalMessages = chatRes!.messages;
        _pinnedNote = chatRes!.pinnedNote;
        if (nextPinText.isNotEmpty && nextPinText != prevPinText) {
          _pinnedDismissed = false;
        }
        if (chatRes!.allowedReactions.isNotEmpty) {
          _allowedReactions = chatRes!.allowedReactions;
        }
      }
      final roomsCountFromChat = chatRes?.activeRoomsCount ?? 0;
      _activeRoomsCount = roomsCountFromChat > 0
          ? roomsCountFromChat
          : _publicRooms.length;
      final rOnline = roomsRes?.onlineCount ?? 0;
      final cOnline = chatRes?.onlineCount ?? 0;
      _onlineCount = rOnline > cOnline ? rOnline : (cOnline > 0 ? cOnline : 1);
      _lobbyError = null;
      _lobbyLoading = false;
    });
  }

  Future<void> _pollActiveRoom() async {
    final room = _room;
    if (room == null) return;
    final api = ref.read(apiClientProvider);
    final token = ref.read(authProvider).sessionToken;
    try {
      final canControl = _isHost || room.allowAllControl;
      if (canControl) {
        final p = ref.read(playerProvider);
        if (p.currentTrack != null &&
            (_isHost || p.currentTrack?.id != room.currentTrack?.id)) {
          await api.syncListenTogetherRoom(
            roomCode: room.roomCode,
            hostToken: _activeHostToken(room),
            track: p.currentTrack,
            isPlaying: p.isPlaying,
            positionMs: p.position.inMilliseconds,
            token: token,
          );
        }
      }
      final latest = await api.getListenTogetherState(
        room.roomCode,
        token: token,
      );
      if (!mounted) return;
      setState(() => _setRoomPreservingHostToken(latest));

      if (!_isHost && latest.currentTrack != null) {
        await _syncPlayerToRoomState(latest);
      }
    } catch (err) {
      if (!mounted) return;
      if (err is MusicApiException && err.statusCode == 404) {
        setState(() {
          _room = null;
          _hostToken = '';
          _isHost = false;
          _roomReplyTarget = null;
        });
        showIosCenterHudToast(
          context,
          message: 'Ruang telah berakhir.',
          icon: CupertinoIcons.info_circle,
        );
        unawaited(_refreshLobbyAndChat());
      }
    }
  }

  Future<void> _syncPlayerToRoomState(
    ListenTogetherRoom latest, {
    bool forceSeek = false,
  }) async {
    final targetTrack = latest.currentTrack;
    if (targetTrack == null) return;
    final p = ref.read(playerProvider);
    final notifier = ref.read(playerProvider.notifier);
    if (p.currentTrack?.id != targetTrack.id) {
      await notifier.playTrack(
        targetTrack,
        contextName: latest.effectiveName,
      );
      if (latest.positionMs > 1500) {
        await notifier.seek(Duration(milliseconds: latest.positionMs));
      }
      if (!latest.isPlaying && ref.read(playerProvider).isPlaying) {
        await notifier.togglePlayPause();
      }
      return;
    }
    if (!p.isBuffering && p.errorMessage == null) {
      if (latest.isPlaying != p.isPlaying) {
        await notifier.togglePlayPause();
      }
      final drift = (p.position.inMilliseconds - latest.positionMs).abs();
      if ((forceSeek || drift > 3500) && latest.positionMs >= 0) {
        await notifier.seek(Duration(milliseconds: latest.positionMs));
      }
    }
  }

  Future<void> _toggleRoomPlayPause(ListenTogetherRoom room) async {
    final canControl = _isHost || room.allowAllControl;
    if (!canControl) {
      showIosCenterHudToast(
        context,
        message: 'Hanya host yang mengatur musik.',
        icon: CupertinoIcons.lock_fill,
      );
      return;
    }
    final p = ref.read(playerProvider);
    final notifier = ref.read(playerProvider.notifier);
    if (p.currentTrack == null && room.currentTrack != null) {
      await notifier.playTrack(
        room.currentTrack!,
        contextName: room.effectiveName,
      );
    } else if (p.currentTrack != null) {
      await notifier.togglePlayPause();
    }
    final nextPlayer = ref.read(playerProvider);
    try {
      final updated = await ref.read(apiClientProvider).syncListenTogetherRoom(
            roomCode: room.roomCode,
            hostToken: _activeHostToken(room),
            track: nextPlayer.currentTrack ?? room.currentTrack,
            isPlaying: nextPlayer.isPlaying,
            positionMs: nextPlayer.position.inMilliseconds,
            token: ref.read(authProvider).sessionToken,
          );
      if (mounted) {
        setState(() => _setRoomPreservingHostToken(updated));
      }
    } catch (_) {}
  }

  Future<void> _manualSyncFromHost(ListenTogetherRoom room) async {
    try {
      final latest = await ref.read(apiClientProvider).getListenTogetherState(
            room.roomCode,
            token: ref.read(authProvider).sessionToken,
          );
      if (!mounted) return;
      setState(() => _setRoomPreservingHostToken(latest));
      await _syncPlayerToRoomState(latest, forceSeek: true);
      if (!mounted) return;
      showIosCenterHudToast(
        context,
        message: 'Disinkronkan dengan host',
        icon: CupertinoIcons.checkmark_circle_fill,
      );
    } catch (err) {
      if (!mounted) return;
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    }
  }

  String _formatShortClock(int ms) {
    if (ms <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '';
    final m = totalSeconds ~/ 60;
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatDurationMs(int ms) {
    final sec = (ms / 1000).floor().clamp(0, 86400);
    final m = sec ~/ 60;
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _extractRoomCode(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return '';
    final uri = Uri.tryParse(cleaned);
    if (uri != null && uri.queryParameters.containsKey('code')) {
      return (uri.queryParameters['code'] ?? '').trim().toUpperCase();
    }
    return cleaned.toUpperCase();
  }

  Future<void> _showCreateRoomSheet() async {
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;

    final user = ref.read(authProvider).user;
    final nameCtrl = TextEditingController(
      text: 'Ruang ${user?.name ?? 'Kamu'}',
    );
    var isPublic = true;
    var allowAllControl = false;
    var allowRequests = true;
    var submitting = false;

    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.72,
      builder: (sctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final ink = AppColors.inkOf(ctx);
            final isDark = AppColors.isDark(ctx);

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Buat ruang',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    maxLength: 40,
                    decoration: const InputDecoration(
                      labelText: 'Nama ruang',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  IosGroupedListCard(
                    radius: 18,
                    dividerIndent: 16,
                    children: [
                      _roomSwitchRow(
                        ctx,
                        label: 'Tampilkan di Ruang aktif',
                        value: isPublic,
                        onChanged: (v) => setSheet(() => isPublic = v),
                      ),
                      _roomSwitchRow(
                        ctx,
                        label: 'Semua boleh mengatur musik',
                        value: allowAllControl,
                        onChanged: (v) => setSheet(() => allowAllControl = v),
                      ),
                      _roomSwitchRow(
                        ctx,
                        label: 'Anggota boleh minta lagu',
                        value: allowRequests,
                        onChanged: (v) => setSheet(() => allowRequests = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDark ? Colors.white : const Color(0xFF101216),
                        foregroundColor:
                            isDark ? const Color(0xFF101216) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: submitting
                          ? null
                          : () async {
                              setSheet(() => submitting = true);
                              try {
                                final auth = ref.read(authProvider);
                                final p = ref.read(playerProvider);
                                final created = await ref
                                    .read(apiClientProvider)
                                    .createListenTogetherRoom(
                                      auth.user?.name ?? 'Pendengar',
                                      name: nameCtrl.text.trim(),
                                      hostUsername: auth.user?.username ?? '',
                                      isPublic: isPublic,
                                      allowAllControl: allowAllControl,
                                      allowRequests: allowRequests,
                                      track: p.currentTrack,
                                      isPlaying: p.isPlaying,
                                      positionMs: p.position.inMilliseconds,
                                      token: auth.sessionToken,
                                    );
                                if (!ctx.mounted) return;
                                Navigator.pop(ctx);
                                if (!mounted) return;
                                setState(() {
                                  _hostToken = created.hostToken;
                                  _setRoomPreservingHostToken(created);
                                  _isHost = true;
                                  _roomChatExpanded = true;
                                });
                              } catch (err) {
                                if (!ctx.mounted) return;
                                setSheet(() => submitting = false);
                                showIosCenterHudToast(
                                  ctx,
                                  message: err.toString(),
                                  icon: CupertinoIcons.exclamationmark_circle,
                                );
                              }
                            },
                      child: submitting
                          ? CupertinoActivityIndicator(
                              color: isDark ? Colors.black : Colors.white,
                            )
                          : const Text(
                              'Buat',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    nameCtrl.dispose();
  }

  Widget _roomSwitchRow(
    BuildContext context, {
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final ink = AppColors.inkOf(context);
    final isDark = AppColors.isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: ink,
              ),
            ),
          ),
          CupertinoSwitch(
            value: value,
            activeTrackColor: isDark ? Colors.white : const Color(0xFF101216),
            thumbColor: isDark ? Colors.black : Colors.white,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Future<void> _showJoinByCodeDialog() async {
    final codeCtrl = TextEditingController();
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    final rawInput = await showArchysGlassDialog<String>(
      context: context,
      title: const Text('Gabung dengan kode', textAlign: TextAlign.center),
      content: StatefulBuilder(
        builder: (dctx, setDialog) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Masukkan kode ruang 6 huruf atau tautan undangan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: sub),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: codeCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: 'Kode atau tautan',
                suffixIcon: codeCtrl.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(CupertinoIcons.clear_circled_solid,
                            size: 18),
                        onPressed: () {
                          codeCtrl.clear();
                          setDialog(() {});
                        },
                      ),
              ),
              onChanged: (_) => setDialog(() {}),
              onSubmitted: (val) {
                if (val.trim().isNotEmpty) Navigator.pop(dctx, val.trim());
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  side: BorderSide(color: AppColors.hairlineOf(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () async {
                  final clip = await Clipboard.getData(Clipboard.kTextPlain);
                  final extracted = _extractRoomCode(clip?.text ?? '');
                  if (extracted.isNotEmpty) {
                    codeCtrl.text = extracted;
                    setDialog(() {});
                    if (dctx.mounted) Navigator.pop(dctx, extracted);
                  } else if (dctx.mounted) {
                    showIosCenterHudToast(
                      dctx,
                      message:
                          'Salin tautan atau kode QR ruang ke papan klip lalu ketuk Pindai QR.',
                      icon: CupertinoIcons.qrcode,
                    );
                  }
                },
                icon: Icon(
                  CupertinoIcons.qrcode_viewfinder,
                  size: 18,
                  color: isDark ? Colors.white : const Color(0xFF101216),
                ),
                label: const Text('Pindai QR'),
              ),
            ),
          ],
        ),
      ),
      actionsBuilder: (dctx) => [
        TextButton(
          onPressed: () => Navigator.pop(dctx),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final val = codeCtrl.text.trim();
            if (val.isNotEmpty) Navigator.pop(dctx, val);
          },
          child: const Text('Gabung'),
        ),
      ],
    );
    codeCtrl.dispose();
    if (rawInput == null || !mounted) return;
    final code = _extractRoomCode(rawInput);
    if (code.isEmpty) return;
    await _joinRoomWithGate(code);
  }

  Future<void> _confirmAndJoinPublicRoom(ListenTogetherRoom target) async {
    final ok = await showIosHairlineConfirmDialog(
      context,
      title: 'Gabung ke ruang ${target.effectiveName}?',
      message: 'Musik di ponsel kamu akan mengikuti ruang ini.',
      cancelLabel: 'Batal',
      confirmLabel: 'Gabung',
    );
    if (ok != true || !mounted) return;
    await _joinRoomWithGate(target.roomCode);
  }

  Future<void> _joinRoomWithGate(String code) async {
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;
    final auth = ref.read(authProvider);
    setState(() => _busy = true);
    try {
      final joined = await ref.read(apiClientProvider).joinListenTogetherRoom(
            code,
            auth.user?.name ?? 'Pendengar',
            username: auth.user?.username ?? '',
            token: auth.sessionToken,
          );
      if (!mounted) return;
      setState(() {
        _isHost =
            (joined.hostId.isNotEmpty && joined.hostId == auth.user?.id) ||
                joined.hostToken.isNotEmpty;
        if (!_isHost) {
          _hostToken = '';
        } else if (joined.hostToken.isNotEmpty) {
          _hostToken = joined.hostToken;
        }
        _setRoomPreservingHostToken(joined);
        _busy = false;
        _roomChatExpanded = true;
      });
      if (!_isHost && joined.currentTrack != null) {
        unawaited(_syncPlayerToRoomState(joined, forceSeek: true));
      }
    } catch (err) {
      if (!mounted) return;
      setState(() => _busy = false);
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    }
  }

  Future<void> _leaveOrEndRoom({required bool endForAll}) async {
    final room = _room;
    if (room == null) return;
    final token = ref.read(authProvider).sessionToken;
    final name = ref.read(authProvider).user?.name;
    try {
      final api = ref.read(apiClientProvider);
      if (endForAll && _isHost) {
        await api.endListenTogetherRoom(
          roomCode: room.roomCode,
          hostToken: _activeHostToken(room),
          token: token,
        );
      } else {
        await api.leaveListenTogetherRoom(
          roomCode: room.roomCode,
          memberName: name,
          token: token,
        );
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _room = null;
      _hostToken = '';
      _isHost = false;
      _roomReplyTarget = null;
    });
    unawaited(_refreshLobbyAndChat());
  }

  Future<void> _openRoomOptionsSheet() async {
    final room = _room;
    if (room == null) return;
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          if (_isHost) ...[
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'rename'),
              child: const Text('Nama ruang'),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'toggle_public'),
              child: Text(
                room.isPublic
                    ? 'Sembunyikan dari Ruang aktif'
                    : 'Tampilkan di Ruang aktif',
              ),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'toggle_control'),
              child: Text(
                room.allowAllControl
                    ? 'Hanya host yang mengatur musik'
                    : 'Semua boleh mengatur musik',
              ),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'toggle_requests'),
              child: Text(
                room.allowRequests
                    ? 'Nonaktifkan permintaan lagu'
                    : 'Anggota boleh minta lagu',
              ),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'transfer'),
              child: const Text('Pindahkan kepemilikan host'),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'kick'),
              child: const Text('Keluarkan anggota'),
            ),
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'regen'),
              child: const Text('Ganti kode'),
            ),
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(ctx, 'end'),
              child: const Text('Akhiri ruang'),
            ),
          ],
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'copy_code'),
            child: Text('Salin kode (${room.roomCode})'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, 'leave'),
            child: const Text('Keluar'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final api = ref.read(apiClientProvider);
    final token = ref.read(authProvider).sessionToken;

    try {
      switch (choice) {
        case 'rename':
          final next = await showIosTextInputDialog(
            context,
            title: 'Nama ruang',
            initialValue: room.effectiveName,
            placeholder: 'Masukkan nama ruang',
          );
          if (next != null && next.trim().isNotEmpty) {
            final updated = await api.updateListenTogetherSettings(
              roomCode: room.roomCode,
              hostToken: _activeHostToken(room),
              name: next.trim(),
              token: token,
            );
            if (mounted) {
              setState(() => _setRoomPreservingHostToken(updated));
            }
          }
          break;
        case 'toggle_public':
          final updated = await api.updateListenTogetherSettings(
            roomCode: room.roomCode,
            hostToken: _activeHostToken(room),
            isPublic: !room.isPublic,
            token: token,
          );
          if (mounted) {
            setState(() => _setRoomPreservingHostToken(updated));
          }
          break;
        case 'toggle_control':
          final updated = await api.updateListenTogetherSettings(
            roomCode: room.roomCode,
            hostToken: _activeHostToken(room),
            allowAllControl: !room.allowAllControl,
            token: token,
          );
          if (mounted) {
            setState(() => _setRoomPreservingHostToken(updated));
          }
          break;
        case 'toggle_requests':
          final updated = await api.updateListenTogetherSettings(
            roomCode: room.roomCode,
            hostToken: _activeHostToken(room),
            allowRequests: !room.allowRequests,
            token: token,
          );
          if (mounted) {
            setState(() => _setRoomPreservingHostToken(updated));
          }
          break;
        case 'transfer':
          await _showMemberManagementSheet(room, transferMode: true);
          break;
        case 'kick':
          await _showMemberManagementSheet(room, transferMode: false);
          break;
        case 'regen':
          final updated = await api.regenerateListenTogetherCode(
            roomCode: room.roomCode,
            hostToken: _activeHostToken(room),
            token: token,
          );
          if (mounted) {
            setState(() => _setRoomPreservingHostToken(updated));
            showIosCenterHudToast(
              context,
              message: 'Kode baru: ${updated.roomCode}',
            );
          }
          break;
        case 'copy_code':
          await Clipboard.setData(ClipboardData(text: room.roomCode));
          if (mounted) {
            showIosCenterHudToast(
              context,
              message: 'Kode ruang disalin',
              icon: CupertinoIcons.doc_on_doc,
            );
          }
          break;
        case 'end':
          await _leaveOrEndRoom(endForAll: true);
          break;
        case 'leave':
          await _leaveOrEndRoom(endForAll: false);
          break;
      }
    } catch (err) {
      if (mounted) {
        showIosCenterHudToast(
          context,
          message: err.toString(),
          icon: CupertinoIcons.exclamationmark_circle,
        );
      }
    }
  }

  Future<void> _showMemberManagementSheet(
    ListenTogetherRoom room, {
    required bool transferMode,
  }) async {
    final others = room.memberProfiles.where((m) => !m.isHost).toList();
    if (others.isEmpty) {
      showIosCenterHudToast(
        context,
        message: 'Belum ada anggota lain.',
        icon: CupertinoIcons.person_2,
      );
      return;
    }
    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.55,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
        children: [
          Text(
            transferMode ? 'Pindahkan Host ke Anggota' : 'Keluarkan anggota',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.inkOf(ctx),
            ),
          ),
          const SizedBox(height: 12),
          IosGroupedListCard(
            radius: 18,
            dividerIndent: 62,
            children: [
              for (final m in others)
                ListTile(
                  leading: ArchysUserAvatar(
                    name: m.name,
                    picture: m.picture,
                    size: 40,
                  ),
                  title: Text(m.name),
                  subtitle:
                      m.username.isNotEmpty ? Text('@${m.username}') : null,
                  trailing: TextButton(
                    onPressed: () async {
                      final api = ref.read(apiClientProvider);
                      final token = ref.read(authProvider).sessionToken;
                      final updated = transferMode
                          ? await api.transferListenTogetherHost(
                              roomCode: room.roomCode,
                              hostToken: _activeHostToken(room),
                              memberId: m.id,
                              memberName: m.name,
                              token: token,
                            )
                          : await api.kickListenTogetherMember(
                              roomCode: room.roomCode,
                              hostToken: _activeHostToken(room),
                              memberId: m.id,
                              memberName: m.name,
                              token: token,
                            );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        setState(() {
                          if (transferMode) {
                            _isHost = false;
                            _hostToken = '';
                          }
                          _setRoomPreservingHostToken(updated);
                        });
                        showIosCenterHudToast(
                          context,
                          message: transferMode
                              ? 'Host dipindahkan ke ${m.name}'
                              : '${m.name} dikeluarkan',
                        );
                      }
                    },
                    child: Text(
                      transferMode ? 'Jadikan Host' : 'Keluarkan',
                      style: TextStyle(
                        color: transferMode
                            ? AppColors.iosGreen
                            : AppColors.iosRed,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openMemberAvatarActions(
    ListenTogetherRoom room,
    ListenTogetherMember m,
  ) async {
    final canManageHost = _isHost && !m.isHost;
    if (!canManageHost) {
      showPublicProfileSheet(
        context,
        ref,
        identifier: m.username.isNotEmpty ? m.username : m.id,
      );
      return;
    }

    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(m.username.isNotEmpty ? '${m.name} (@${m.username})' : m.name),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'profile'),
            child: const Text('Lihat profil publik'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'transfer'),
            child: const Text('Jadikan Host ruang'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, 'kick'),
            child: const Text('Keluarkan dari ruang'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'profile') {
      showPublicProfileSheet(
        context,
        ref,
        identifier: m.username.isNotEmpty ? m.username : m.id,
      );
      return;
    }
    try {
      final api = ref.read(apiClientProvider);
      final token = ref.read(authProvider).sessionToken;
      if (choice == 'transfer') {
        final updated = await api.transferListenTogetherHost(
          roomCode: room.roomCode,
          hostToken: _activeHostToken(room),
          memberId: m.id,
          memberName: m.name,
          token: token,
        );
        if (!mounted) return;
        setState(() {
          _isHost = false;
          _hostToken = '';
          _setRoomPreservingHostToken(updated);
        });
        showIosCenterHudToast(context, message: 'Host dipindahkan ke ${m.name}');
      } else if (choice == 'kick') {
        final updated = await api.kickListenTogetherMember(
          roomCode: room.roomCode,
          hostToken: _activeHostToken(room),
          memberId: m.id,
          memberName: m.name,
          token: token,
        );
        if (!mounted) return;
        setState(() => _setRoomPreservingHostToken(updated));
        showIosCenterHudToast(context, message: '${m.name} dikeluarkan');
      }
    } catch (err) {
      if (mounted) {
        showIosCenterHudToast(
          context,
          message: err.toString(),
          icon: CupertinoIcons.exclamationmark_circle,
        );
      }
    }
  }

  Future<void> _pickAndShareTrack({required bool toGlobalChat}) async {
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;
    final room = _room;
    if (!toGlobalChat && room == null) return;

    final queryCtrl = TextEditingController();
    final lib = ref.read(libraryProvider);
    var results = <MusicItem>[
      if (ref.read(playerProvider).currentTrack != null)
        ref.read(playerProvider).currentTrack!,
      ...lib.recentlyPlayed.take(10),
      ...lib.likedSongs.take(10),
    ];
    final seenIds = <String>{};
    results = results.where((t) => seenIds.add(t.id)).toList();
    var searching = false;

    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.85,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sctx, setSheet) {
            final ink = AppColors.inkOf(sctx);
            final sub = AppColors.subOf(sctx);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: Column(
                    children: [
                      Text(
                        toGlobalChat
                            ? 'Bagikan Lagu ke Obrolan Umum'
                            : 'Bagikan Lagu ke Ruang',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: queryCtrl,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Cari judul lagu atau artis...',
                          prefixIcon: const Icon(CupertinoIcons.search),
                          suffixIcon: queryCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(CupertinoIcons.clear_circled),
                                  onPressed: () {
                                    queryCtrl.clear();
                                    setSheet(() {});
                                  },
                                ),
                        ),
                        onSubmitted: (q) async {
                          if (q.trim().isEmpty) return;
                          setSheet(() => searching = true);
                          try {
                            final res = await ref
                                .read(apiClientProvider)
                                .search(q.trim(), filter: 'songs');
                            final found = res.results
                                .where((e) => e.id.isNotEmpty)
                                .toList();
                            if (sctx.mounted) {
                              setSheet(() {
                                results = found;
                                searching = false;
                              });
                            }
                          } catch (_) {
                            if (sctx.mounted) setSheet(() => searching = false);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: CupertinoActivityIndicator(),
                  )
                else if (results.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      'Cari lagu untuk dibagikan.',
                      style: TextStyle(color: sub),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final track = results[i];
                        return ListTile(
                          leading: ArtworkImage(
                            url: track.bestThumbUrl(size: 160),
                            size: 46,
                            radius: 10,
                          ),
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                          subtitle: Text(
                            track.displayArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: sub),
                          ),
                          trailing: Icon(
                            CupertinoIcons.paperplane_fill,
                            color: ink,
                            size: 20,
                          ),
                          onTap: () async {
                            final auth = ref.read(authProvider);
                            final token = auth.sessionToken ?? '';
                            final api = ref.read(apiClientProvider);
                            try {
                              if (toGlobalChat) {
                                final caption = _chatCtrl.text.trim();
                                final reply = _replyTarget;
                                _chatCtrl.clear();
                                final res = await api.sendGlobalChatMessage(
                                  token: token,
                                  type: 'track_share',
                                  text: caption.isNotEmpty
                                      ? caption
                                      : 'Lagi dengerin ${track.title}',
                                  track: track,
                                  replyTo: reply,
                                  clientId: ref
                                      .read(settingsProvider)
                                      .installClientId,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  setState(() {
                                    _replyTarget = null;
                                    _globalMessages = res.messages;
                                    _onlineCount = res.onlineCount;
                                  });
                                  showIosCenterHudToast(
                                    context,
                                    message: 'Lagu dibagikan ke Obrolan umum',
                                    icon: CupertinoIcons.music_note_2,
                                  );
                                }
                              } else if (room != null) {
                                final msgs = await api.sendRoomChatMessage(
                                  roomCode: room.roomCode,
                                  type: 'track_share',
                                  text: 'Membagikan ${track.title}',
                                  track: track,
                                  replyTo: _roomReplyTarget,
                                  senderName: auth.user?.name,
                                  token: token,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (mounted) {
                                  _applyRoomMessages(room, msgs);
                                  setState(() => _roomReplyTarget = null);
                                  showIosCenterHudToast(
                                    context,
                                    message: 'Lagu dibagikan ke ruang',
                                    icon: CupertinoIcons.music_note_2,
                                  );
                                }
                              }
                            } catch (err) {
                              if (ctx.mounted) {
                                showIosCenterHudToast(
                                  ctx,
                                  message: err.toString(),
                                  icon: CupertinoIcons.exclamationmark_circle,
                                );
                              }
                            }
                          },
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
    queryCtrl.dispose();
  }

  Future<void> _openComposerAttachSheet({required bool forGlobalChat}) async {
    final activeTrack = ref.read(playerProvider).currentTrack;
    final currentRoom = _room;
    final choice = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          if (activeTrack != null)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'current_track'),
              child: Text('Bagikan: ${activeTrack.title}'),
            ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx, 'pick_track'),
            child: const Text('Cari & pilih lagu'),
          ),
          if (forGlobalChat && currentRoom != null)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(ctx, 'invite_room'),
              child: Text('Bagikan undangan ${currentRoom.effectiveName}'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'pick_track') {
      await _pickAndShareTrack(toGlobalChat: forGlobalChat);
      return;
    }
    if (choice == 'current_track' && activeTrack != null) {
      final ok = await ensureSignedInWithUsernameGate(context, ref);
      if (!ok || !mounted) return;
      final auth = ref.read(authProvider);
      final token = auth.sessionToken ?? '';
      final api = ref.read(apiClientProvider);
      try {
        if (forGlobalChat) {
          final caption = _chatCtrl.text.trim();
          final reply = _replyTarget;
          _chatCtrl.clear();
          final res = await api.sendGlobalChatMessage(
            token: token,
            type: 'track_share',
            text: caption.isNotEmpty
                ? caption
                : 'Lagi dengerin ${activeTrack.title}',
            track: activeTrack,
            replyTo: reply,
            clientId: ref.read(settingsProvider).installClientId,
          );
          if (!mounted) return;
          setState(() {
            _replyTarget = null;
            _globalMessages = res.messages;
            _onlineCount = res.onlineCount;
          });
        } else if (currentRoom != null) {
          final msgs = await api.sendRoomChatMessage(
            roomCode: currentRoom.roomCode,
            type: 'track_share',
            text: 'Membagikan ${activeTrack.title}',
            track: activeTrack,
            replyTo: _roomReplyTarget,
            senderName: auth.user?.name,
            token: token,
          );
          if (!mounted) return;
          _applyRoomMessages(currentRoom, msgs);
          setState(() => _roomReplyTarget = null);
        }
        showIosCenterHudToast(
          context,
          message: 'Lagu berhasil dibagikan',
          icon: CupertinoIcons.music_note_2,
        );
      } catch (err) {
        if (mounted) {
          showIosCenterHudToast(
            context,
            message: err.toString(),
            icon: CupertinoIcons.exclamationmark_circle,
          );
        }
      }
      return;
    }
    if (choice == 'invite_room' && forGlobalChat && currentRoom != null) {
      final ok = await ensureSignedInWithUsernameGate(context, ref);
      if (!ok || !mounted) return;
      final auth = ref.read(authProvider);
      final token = auth.sessionToken ?? '';
      if (token.isEmpty) return;
      final roomTrack = currentRoom.currentTrack ?? activeTrack;
      try {
        final res = await ref.read(apiClientProvider).sendGlobalChatMessage(
              token: token,
              type: 'room_invite',
              roomCode: currentRoom.roomCode,
              roomInvite: GlobalChatRoomInvite(
                roomCode: currentRoom.roomCode,
                roomName: currentRoom.effectiveName,
                hostUsername: currentRoom.hostUsername.isNotEmpty
                    ? currentRoom.hostUsername
                    : (auth.user?.username ?? ''),
                trackTitle: roomTrack?.title ?? '',
                trackArtist: roomTrack?.displayArtist ?? '',
                trackThumb: roomTrack?.bestThumbUrl(size: 160) ?? '',
                memberCount: currentRoom.memberCount > 0
                    ? currentRoom.memberCount
                    : currentRoom.members.length,
              ),
              clientId: ref.read(settingsProvider).installClientId,
            );
        if (!mounted) return;
        setState(() {
          _globalMessages = res.messages;
          _onlineCount = res.onlineCount;
          if (res.pinnedNote != null || _pinnedNote != null) {
            _pinnedNote = res.pinnedNote;
          }
        });
        showIosCenterHudToast(
          context,
          message: 'Undangan ruang dikirim ke Obrolan umum',
          icon: CupertinoIcons.person_2_fill,
        );
      } catch (err) {
        if (mounted) {
          showIosCenterHudToast(
            context,
            message: err.toString(),
            icon: CupertinoIcons.exclamationmark_circle,
          );
        }
      }
    }
  }

  Future<void> _openTrackPickerSheet({required bool asRequest}) async {
    final room = _room;
    if (room == null) return;
    final queryCtrl = TextEditingController();
    var results = ref.read(libraryProvider).recentlyPlayed.take(15).toList();
    var searching = false;

    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.85,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sctx, setSheet) {
            final ink = AppColors.inkOf(sctx);
            final sub = AppColors.subOf(sctx);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: Column(
                    children: [
                      Text(
                        asRequest ? 'Minta lagu ke host' : 'Tambah lagu ke ruang',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: queryCtrl,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Cari judul lagu atau artis...',
                          prefixIcon: const Icon(CupertinoIcons.search),
                          suffixIcon: queryCtrl.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(CupertinoIcons.clear_circled),
                                  onPressed: () {
                                    queryCtrl.clear();
                                    setSheet(() {});
                                  },
                                ),
                        ),
                        onSubmitted: (q) async {
                          if (q.trim().isEmpty) return;
                          setSheet(() => searching = true);
                          try {
                            final res = await ref
                                .read(apiClientProvider)
                                .search(q.trim(), filter: 'songs');
                            final found = res.results
                                .where((e) => e.id.isNotEmpty)
                                .toList();
                            if (sctx.mounted) {
                              setSheet(() {
                                results = found;
                                searching = false;
                              });
                            }
                          } catch (_) {
                            if (sctx.mounted) setSheet(() => searching = false);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (searching)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: CupertinoActivityIndicator(),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: results.length,
                      itemBuilder: (_, i) {
                        final track = results[i];
                        return ListTile(
                          leading: ArtworkImage(
                            url: track.bestThumbUrl(size: 160),
                            size: 46,
                            radius: 10,
                          ),
                          title: Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                          ),
                          subtitle: Text(
                            track.displayArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: sub),
                          ),
                          trailing: Icon(
                            CupertinoIcons.plus_circle_fill,
                            color: ink,
                          ),
                          onTap: () async {
                            final api = ref.read(apiClientProvider);
                            final token = ref.read(authProvider).sessionToken;
                            try {
                              ListenTogetherRoom updated;
                              if (asRequest) {
                                updated = await api.requestListenTogetherTrack(
                                  roomCode: room.roomCode,
                                  action: 'add',
                                  track: track,
                                  token: token,
                                );
                              } else {
                                updated = await api.manageListenTogetherQueue(
                                  roomCode: room.roomCode,
                                  hostToken: _activeHostToken(room),
                                  action: 'add',
                                  track: track,
                                  token: token,
                                );
                                if (updated.currentTrack?.id == track.id &&
                                    (_isHost || room.allowAllControl)) {
                                  unawaited(
                                    ref.read(playerProvider.notifier).playTrack(
                                          track,
                                          contextName: room.effectiveName,
                                        ),
                                  );
                                }
                              }
                              if (mounted) {
                                setState(
                                    () => _setRoomPreservingHostToken(updated));
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                showIosCenterHudToast(
                                  context,
                                  message: asRequest
                                      ? 'Permintaan dikirim'
                                      : 'Ditambahkan ke antrean',
                                );
                              }
                            } catch (err) {
                              if (ctx.mounted) {
                                showIosCenterHudToast(
                                  ctx,
                                  message: err.toString(),
                                  icon: CupertinoIcons.exclamationmark_circle,
                                );
                              }
                            }
                          },
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
    queryCtrl.dispose();
  }

  Future<void> _openQueueSheet() async {
    final room = _room;
    if (room == null) return;
    final canControl = _isHost || room.allowAllControl;
    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.74,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  'Berikutnya (${room.queue.length})',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.inkOf(ctx),
                  ),
                ),
                const Spacer(),
                if (canControl && room.queue.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      final updated = await ref
                          .read(apiClientProvider)
                          .manageListenTogetherQueue(
                            roomCode: room.roomCode,
                            hostToken: _activeHostToken(room),
                            action: 'clear',
                            token: ref.read(authProvider).sessionToken,
                          );
                      if (mounted) {
                        setState(() => _setRoomPreservingHostToken(updated));
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text(
                      'Kosongkan',
                      style: TextStyle(color: AppColors.iosRed),
                    ),
                  ),
                if (canControl)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openTrackPickerSheet(asRequest: false);
                    },
                    icon: const Icon(CupertinoIcons.add, size: 17),
                    label: const Text('Tambah'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (room.queue.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 34),
                child: Text(
                  'Antrean ruang masih kosong.',
                  style: TextStyle(color: AppColors.subOf(ctx)),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: room.queue.length,
                  itemBuilder: (_, i) {
                    final item = room.queue[i];
                    return ListTile(
                      onTap: canControl
                          ? () async {
                              final updated = await ref
                                  .read(apiClientProvider)
                                  .manageListenTogetherQueue(
                                    roomCode: room.roomCode,
                                    hostToken: _activeHostToken(room),
                                    action: 'play_now',
                                    index: i,
                                    token: ref.read(authProvider).sessionToken,
                                  );
                              if (mounted) {
                                setState(
                                    () => _setRoomPreservingHostToken(updated));
                              }
                              unawaited(
                                ref.read(playerProvider.notifier).playTrack(
                                      item,
                                      contextName: room.effectiveName,
                                    ),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                            }
                          : null,
                      leading: ArtworkImage(
                        url: item.bestThumbUrl(size: 160),
                        size: 46,
                        radius: 10,
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        item.displayArtist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: canControl
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (i > 0)
                                  IconButton(
                                    tooltip: 'Naikkan',
                                    icon: const Icon(CupertinoIcons.arrow_up,
                                        size: 18),
                                    onPressed: () async {
                                      final updated = await ref
                                          .read(apiClientProvider)
                                          .manageListenTogetherQueue(
                                            roomCode: room.roomCode,
                                            hostToken: _activeHostToken(room),
                                            action: 'move',
                                            fromIndex: i,
                                            toIndex: 0,
                                            token: ref
                                                .read(authProvider)
                                                .sessionToken,
                                          );
                                      if (mounted) {
                                        setState(() =>
                                            _setRoomPreservingHostToken(
                                                updated));
                                      }
                                      if (ctx.mounted) Navigator.pop(ctx);
                                    },
                                  ),
                                IconButton(
                                  icon:
                                      const Icon(CupertinoIcons.trash, size: 18),
                                  onPressed: () async {
                                    final updated = await ref
                                        .read(apiClientProvider)
                                        .manageListenTogetherQueue(
                                          roomCode: room.roomCode,
                                          hostToken: _activeHostToken(room),
                                          action: 'remove',
                                          index: i,
                                          token: ref
                                              .read(authProvider)
                                              .sessionToken,
                                        );
                                    if (mounted) {
                                      setState(() =>
                                          _setRoomPreservingHostToken(updated));
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                ),
                              ],
                            )
                          : null,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openRequestsSheet() async {
    final room = _room;
    if (room == null) return;
    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.72,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  'Permintaan (${room.requests.length})',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.inkOf(ctx),
                  ),
                ),
                const Spacer(),
                if (room.allowRequests)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openTrackPickerSheet(asRequest: true);
                    },
                    icon: const Icon(CupertinoIcons.add, size: 17),
                    label: const Text('Minta lagu'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (room.requests.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 34),
                child: Text(
                  room.allowRequests
                      ? 'Belum ada permintaan lagu.'
                      : 'Permintaan lagu sedang dinonaktifkan host.',
                  style: TextStyle(color: AppColors.subOf(ctx)),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: room.requests.length,
                  itemBuilder: (_, i) {
                    final req = room.requests[i];
                    return ListTile(
                      leading: ArtworkImage(
                        url: req.track.bestThumbUrl(size: 160),
                        size: 46,
                        radius: 10,
                      ),
                      title: Text(
                        req.track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${req.track.displayArtist} · dari ${req.requestedBy}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: _isHost
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    CupertinoIcons.check_mark_circled_solid,
                                    color: Color(0xFF16A34A),
                                  ),
                                  onPressed: () async {
                                    final updated = await ref
                                        .read(apiClientProvider)
                                        .requestListenTogetherTrack(
                                          roomCode: room.roomCode,
                                          action: 'approve',
                                          requestId: req.id,
                                          hostToken: _activeHostToken(room),
                                          token: ref
                                              .read(authProvider)
                                              .sessionToken,
                                        );
                                    if (mounted) {
                                      setState(() =>
                                          _setRoomPreservingHostToken(updated));
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                    CupertinoIcons.xmark_circle,
                                    color: AppColors.iosRed,
                                  ),
                                  onPressed: () async {
                                    final updated = await ref
                                        .read(apiClientProvider)
                                        .requestListenTogetherTrack(
                                          roomCode: room.roomCode,
                                          action: 'reject',
                                          requestId: req.id,
                                          hostToken: _activeHostToken(room),
                                          token: ref
                                              .read(authProvider)
                                              .sessionToken,
                                        );
                                    if (mounted) {
                                      setState(() =>
                                          _setRoomPreservingHostToken(updated));
                                    }
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  },
                                ),
                              ],
                            )
                          : null,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openInviteSheet(ListenTogetherRoom room) async {
    final qrPayload = 'archys://room?code=${room.roomCode}';
    await showLiquidGlassSheet<void>(
      context: context,
      maxHeightFactor: 0.72,
      builder: (ctx) {
        final ink = AppColors.inkOf(ctx);
        final sub = AppColors.subOf(ctx);
        final isDark = AppColors.isDark(ctx);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
          child: Column(
            children: [
              Text(
                'Undang ke ${room.effectiveName}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Bagikan kode atau QR agar teman bisa mendengarkan lagu yang sama.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: sub),
              ),
              const SizedBox(height: 16),
              ArchysQrMatrixView(data: qrPayload, size: 168),
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.pillOf(ctx),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  room.roomCode,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 4,
                    color: ink,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isDark ? Colors.white : const Color(0xFF101216),
                    foregroundColor:
                        isDark ? const Color(0xFF101216) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  onPressed: () async {
                    if (ref.read(authProvider).sessionToken == 'ytm-local-session') {
                      await ref.read(authProvider.notifier).ensureBackendSession();
                    }
                    final auth = ref.read(authProvider);
                    final token = auth.sessionToken;
                    if (token == null ||
                        token.isEmpty ||
                        token == 'ytm-local-session') {
                      if (ctx.mounted) {
                        showIosCenterHudToast(
                          ctx,
                          message: 'Hubungkan akun Archys untuk mengirim undangan.',
                          icon: CupertinoIcons.exclamationmark_circle,
                        );
                      }
                      return;
                    }
                    final currentTrack =
                        room.currentTrack ?? ref.read(playerProvider).currentTrack;
                    try {
                      final res = await ref
                          .read(apiClientProvider)
                          .sendGlobalChatMessage(
                            token: token,
                            type: 'room_invite',
                            roomCode: room.roomCode,
                            roomInvite: GlobalChatRoomInvite(
                              roomCode: room.roomCode,
                              roomName: room.effectiveName,
                              hostUsername: room.hostUsername.isNotEmpty
                                  ? room.hostUsername
                                  : (auth.user?.username ?? ''),
                              trackTitle: currentTrack?.title ?? '',
                              trackArtist: currentTrack?.displayArtist ?? '',
                              trackThumb: currentTrack?.bestThumbUrl(size: 160) ?? '',
                              memberCount: room.memberCount > 0
                                  ? room.memberCount
                                  : room.members.length,
                            ),
                            clientId:
                                ref.read(settingsProvider).installClientId,
                          );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!mounted) return;
                      setState(() {
                        _globalMessages = res.messages;
                        _onlineCount = res.onlineCount;
                      });
                      showIosCenterHudToast(
                        context,
                        message: 'Undangan dikirim ke Obrolan umum',
                      );
                    } catch (err) {
                      if (ctx.mounted) {
                        showIosCenterHudToast(
                          ctx,
                          message: err.toString(),
                          icon: CupertinoIcons.exclamationmark_circle,
                        );
                      }
                    }
                  },
                  icon: const Icon(CupertinoIcons.chat_bubble_2_fill, size: 18),
                  label: const Text('Bagikan ke Obrolan umum'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: room.roomCode),
                        );
                        if (!ctx.mounted) return;
                        showIosCenterHudToast(
                          ctx,
                          message: 'Kode ruang disalin',
                          icon: CupertinoIcons.doc_on_doc,
                        );
                      },
                      icon: const Icon(CupertinoIcons.doc_on_doc, size: 17),
                      label: const Text('Salin kode'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Share.share(
                          'Gabung ke ruang Dengar Bersama "${room.effectiveName}" di ${AppConfig.appName} dengan kode ${room.roomCode} ($qrPayload)',
                        );
                      },
                      icon: const Icon(CupertinoIcons.share, size: 17),
                      label: const Text('Bagikan tautan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _applyRoomMessages(
    ListenTogetherRoom room,
    List<ListenTogetherChatMessage> msgs,
  ) {
    setState(() {
      _room = ListenTogetherRoom(
        roomCode: room.roomCode,
        name: room.name,
        hostToken: _activeHostToken(room),
        hostId: room.hostId,
        hostName: room.hostName,
        hostUsername: room.hostUsername,
        isPublic: room.isPublic,
        allowAllControl: room.allowAllControl,
        allowRequests: room.allowRequests,
        memberCount: room.memberCount,
        members: room.members,
        memberProfiles: room.memberProfiles,
        currentTrack: room.currentTrack,
        queue: room.queue,
        queueCount: room.queueCount,
        requests: room.requests,
        messages: msgs,
        isPlaying: room.isPlaying,
        positionMs: room.positionMs,
        updatedAtMs: room.updatedAtMs,
      );
    });
  }

  Future<void> _sendRoomChat() async {
    final room = _room;
    final text = _chatCtrl.text.trim();
    if (room == null || text.isEmpty) return;
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;
    _chatCtrl.clear();
    final reply = _roomReplyTarget;
    setState(() => _roomReplyTarget = null);
    final auth = ref.read(authProvider);
    try {
      final msgs = await ref.read(apiClientProvider).sendRoomChatMessage(
            roomCode: room.roomCode,
            type: 'text',
            text: text,
            replyTo: reply,
            senderName: auth.user?.name,
            token: auth.sessionToken,
          );
      if (!mounted) return;
      _applyRoomMessages(room, msgs);
    } catch (err) {
      if (mounted) {
        showIosCenterHudToast(
          context,
          message: err.toString(),
          icon: CupertinoIcons.exclamationmark_circle,
        );
      }
    }
  }

  Future<void> _toggleRoomReaction(
    ListenTogetherRoom room,
    String messageId,
    String emoji,
  ) async {
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;
    try {
      final msgs = await ref.read(apiClientProvider).toggleRoomChatReaction(
            roomCode: room.roomCode,
            messageId: messageId,
            emoji: emoji,
            token: ref.read(authProvider).sessionToken,
          );
      if (!mounted) return;
      _applyRoomMessages(room, msgs);
    } catch (_) {}
  }

  Future<void> _sendGlobalChat() async {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty) return;
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;
    var auth = ref.read(authProvider);
    if (auth.sessionToken == 'ytm-local-session') {
      await ref.read(authProvider.notifier).ensureBackendSession();
      if (!mounted) return;
      auth = ref.read(authProvider);
    }
    final token = auth.sessionToken ?? '';
    if (token.isEmpty || token == 'ytm-local-session') {
      showIosCenterHudToast(
        context,
        message: 'Tidak dapat memverifikasi sesi akun ke server.',
        icon: CupertinoIcons.exclamationmark_circle,
      );
      return;
    }
    final reply = _replyTarget;
    _chatCtrl.clear();
    setState(() => _replyTarget = null);
    try {
      final res = await ref.read(apiClientProvider).sendGlobalChatMessage(
            token: token,
            type: 'text',
            text: text,
            replyTo: reply,
            clientId: ref.read(settingsProvider).installClientId,
          );
      if (!mounted) return;
      setState(() {
        _globalMessages = res.messages;
        _onlineCount = res.onlineCount;
      });
    } catch (err) {
      if (mounted) {
        showIosCenterHudToast(
          context,
          message: err.toString(),
          icon: CupertinoIcons.exclamationmark_circle,
        );
      }
    }
  }

  Future<void> _toggleGlobalReaction(String messageId, String emoji) async {
    final ok = await ensureSignedInWithUsernameGate(context, ref);
    if (!ok || !mounted) return;
    final token = ref.read(authProvider).sessionToken ?? '';
    if (token.isEmpty) return;
    try {
      final next = await ref.read(apiClientProvider).toggleGlobalChatReaction(
            token: token,
            messageId: messageId,
            emoji: emoji,
          );
      if (!mounted) return;
      setState(() => _globalMessages = next);
    } catch (_) {}
  }

  Future<void> _deleteOwnGlobalMessage(String messageId) async {
    final token = ref.read(authProvider).sessionToken ?? '';
    if (token.isEmpty) return;
    try {
      final next = await ref.read(apiClientProvider).deleteGlobalChatMessage(
            token: token,
            messageId: messageId,
          );
      if (!mounted) return;
      setState(() => _globalMessages = next);
      showIosCenterHudToast(
        context,
        message: 'Pesan dihapus',
        icon: CupertinoIcons.trash,
      );
    } catch (err) {
      if (!mounted) return;
      showIosCenterHudToast(
        context,
        message: err.toString(),
        icon: CupertinoIcons.exclamationmark_circle,
      );
    }
  }

  Future<void> _skipRoomTrack() async {
    final room = _room;
    if (room == null) return;
    final canControl = _isHost || room.allowAllControl;
    if (!canControl) {
      showIosCenterHudToast(
        context,
        message: 'Hanya host yang mengatur musik.',
        icon: CupertinoIcons.lock_fill,
      );
      return;
    }
    try {
      if (room.queue.isNotEmpty) {
        final nextTrack = room.queue.first;
        final updated = await ref
            .read(apiClientProvider)
            .manageListenTogetherQueue(
              roomCode: room.roomCode,
              hostToken: _activeHostToken(room),
              action: 'next',
              token: ref.read(authProvider).sessionToken,
            );
        if (mounted) {
          setState(() => _setRoomPreservingHostToken(updated));
        }
        unawaited(
          ref.read(playerProvider.notifier).playTrack(
                nextTrack,
                contextName: room.effectiveName,
              ),
        );
      } else {
        await ref.read(playerProvider.notifier).skipNext();
      }
    } catch (err) {
      if (mounted) {
        showIosCenterHudToast(
          context,
          message: err.toString(),
          icon: CupertinoIcons.exclamationmark_circle,
        );
      }
    }
  }

  Widget _buildQuickReactionStrip(
    BuildContext dialogCtx,
    Map<String, List<String>> reactions,
    ValueChanged<String> onPickEmoji,
  ) {
    final isDark = AppColors.isDark(dialogCtx);
    final myId = ref.read(authProvider).user?.id ?? '';
    final surface = isDark ? const Color(0xF022252D) : const Color(0xFAFFFFFF);
    final hairline =
        isDark ? Colors.white.withAlpha(36) : const Color(0xFFD6DAE2);
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: hairline, width: 0.7),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 90 : 28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final emoji in _allowedReactions)
              GestureDetector(
                onTap: () {
                  Navigator.pop(dialogCtx);
                  onPickEmoji(emoji);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (myId.isNotEmpty &&
                            (reactions[emoji] ?? const []).contains(myId))
                        ? AppColors.iosGreen.withAlpha(42)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    emoji,
                    style: const TextStyle(
                      fontSize: 20,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReactionPillsRow(
    Map<String, List<String>> reactions,
    ValueChanged<String> onTapEmoji,
    bool alignEnd,
  ) {
    final entries =
        reactions.entries.where((e) => e.value.isNotEmpty).toList();
    if (entries.isEmpty) return const SizedBox.shrink();
    final isDark = AppColors.isDark(context);
    final myId = ref.read(authProvider).user?.id ?? '';
    final ink = AppColors.inkOf(context);
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Wrap(
        alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
        spacing: 5,
        runSpacing: 4,
        children: [
          for (final entry in entries)
            GestureDetector(
              onTap: () => onTapEmoji(entry.key),
              child: Builder(
                builder: (_) {
                  final reacted =
                      myId.isNotEmpty && entry.value.contains(myId);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: reacted
                          ? AppColors.iosGreen.withAlpha(36)
                          : (isDark
                              ? Colors.white.withAlpha(16)
                              : Colors.black.withAlpha(10)),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: reacted
                            ? AppColors.iosGreen.withAlpha(130)
                            : AppColors.hairlineOf(context),
                        width: 0.7,
                      ),
                    ),
                    child: Text(
                      '${entry.key} ${entry.value.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            reacted ? FontWeight.w700 : FontWeight.w500,
                        color: ink,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  void _openGlobalMessageMenu(GlobalChatMessage msg, Widget previewWidget) {
    final handle = msg.senderUsername.trim().isNotEmpty
        ? '@${msg.senderUsername.trim()}'
        : msg.senderName;
    final me = ref.read(authProvider).user;
    final isSelf = me != null &&
        ((msg.senderId.isNotEmpty && msg.senderId == me.id) ||
            (msg.senderUsername.isNotEmpty &&
                msg.senderUsername == me.username));

    showBlurredCupertinoContextMenu(
      context,
      topAccessoryBuilder: (dctx) => _buildQuickReactionStrip(
        dctx,
        msg.reactions,
        (emoji) => _toggleGlobalReaction(msg.id, emoji),
      ),
      previewCard: previewWidget,
      items: [
        if (msg.type == 'track_share' && msg.track != null)
          CupertinoMenuItemData(
            label: 'Putar lagu ini',
            icon: CupertinoIcons.play_fill,
            onTap: () => ref.read(playerProvider.notifier).playTrack(
                  msg.track!,
                  contextName: 'Obrolan umum',
                ),
          ),
        CupertinoMenuItemData(
          label: 'Balas',
          icon: CupertinoIcons.arrow_turn_up_left,
          onTap: () {
            setState(() {
              _replyTarget = GlobalChatReply(
                id: msg.id,
                senderName: msg.senderName,
                text: msg.type == 'room_invite'
                    ? (msg.roomInvite?.roomName ?? 'Undangan Dengar Bersama')
                    : (msg.type == 'track_share' && msg.track != null
                        ? '${msg.track!.title} — ${msg.track!.displayArtist}'
                        : msg.text),
              );
            });
          },
        ),
        CupertinoMenuItemData(
          label: 'Salin',
          icon: CupertinoIcons.doc_on_doc,
          onTap: () {
            final copyText = msg.type == 'room_invite'
                ? (msg.roomInvite?.roomCode ?? '')
                : (msg.type == 'track_share' && msg.track != null
                    ? '${msg.track!.title} - ${msg.track!.displayArtist}'
                    : msg.text);
            Clipboard.setData(ClipboardData(text: copyText));
            showIosCenterHudToast(
              context,
              message: 'Disalin ke papan klip',
              icon: CupertinoIcons.doc_on_doc,
            );
          },
        ),
        if (isSelf)
          CupertinoMenuItemData(
            label: 'Hapus pesan saya',
            icon: CupertinoIcons.trash,
            destructive: true,
            onTap: () => _deleteOwnGlobalMessage(msg.id),
          )
        else
          CupertinoMenuItemData(
            label: 'Laporkan',
            icon: CupertinoIcons.exclamationmark_triangle,
            onTap: () async {
              await ref.read(apiClientProvider).reportGlobalChatMessage(
                    messageId: msg.id,
                    token: ref.read(authProvider).sessionToken,
                  );
              if (!mounted) return;
              showIosCenterHudToast(
                context,
                message: 'Pesan dilaporkan',
                icon: CupertinoIcons.check_mark,
              );
            },
          ),
        if (!isSelf && msg.senderUsername.trim().isNotEmpty)
          CupertinoMenuItemData(
            label: 'Blokir $handle',
            icon: CupertinoIcons.eye_slash,
            destructive: true,
            onTap: () => _blockUsername(msg.senderUsername, msg.senderName),
          ),
      ],
    );
  }

  void _openRoomMessageMenu(
    ListenTogetherRoom room,
    ListenTogetherChatMessage msg,
    Widget previewWidget,
  ) {
    showBlurredCupertinoContextMenu(
      context,
      topAccessoryBuilder: (dctx) => _buildQuickReactionStrip(
        dctx,
        msg.reactions,
        (emoji) => _toggleRoomReaction(room, msg.id, emoji),
      ),
      previewCard: previewWidget,
      items: [
        if (msg.type == 'track_share' && msg.track != null)
          CupertinoMenuItemData(
            label: 'Tambah ke Antrean Ruang',
            icon: CupertinoIcons.plus_circle,
            onTap: () async {
              final canControl = _isHost || room.allowAllControl;
              final api = ref.read(apiClientProvider);
              final token = ref.read(authProvider).sessionToken;
              final updated = canControl
                  ? await api.manageListenTogetherQueue(
                      roomCode: room.roomCode,
                      hostToken: _activeHostToken(room),
                      action: 'add',
                      track: msg.track,
                      token: token,
                    )
                  : await api.requestListenTogetherTrack(
                      roomCode: room.roomCode,
                      action: 'add',
                      track: msg.track,
                      token: token,
                    );
              if (mounted) {
                setState(() => _setRoomPreservingHostToken(updated));
                showIosCenterHudToast(
                  context,
                  message: canControl
                      ? 'Ditambahkan ke antrean ruang'
                      : 'Permintaan dikirim ke host',
                );
              }
            },
          ),
        CupertinoMenuItemData(
          label: 'Balas',
          icon: CupertinoIcons.arrow_turn_up_left,
          onTap: () {
            setState(() {
              _roomReplyTarget = GlobalChatReply(
                id: msg.id,
                senderName: msg.senderName,
                text: msg.type == 'track_share' && msg.track != null
                    ? msg.track!.title
                    : msg.text,
              );
            });
          },
        ),
        CupertinoMenuItemData(
          label: 'Salin',
          icon: CupertinoIcons.doc_on_doc,
          onTap: () {
            Clipboard.setData(ClipboardData(text: msg.text));
            showIosCenterHudToast(
              context,
              message: 'Teks disalin',
              icon: CupertinoIcons.doc_on_doc,
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_room != null) {
      return _buildActiveRoomScaffold(context, _room!);
    }
    return _buildLobbyScaffold(context);
  }

  Widget _buildLobbyScaffold(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      appBar: AppBar(title: const Text('Dengar Bersama')),
      body: SubscreenMiniPlayerLayer(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
              child: SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<int>(
                  groupValue: _tabIndex,
                  backgroundColor: isDark
                      ? Colors.white.withAlpha(18)
                      : const Color(0xFFE7E8EC),
                  thumbColor: isDark ? const Color(0xFF282C36) : Colors.white,
                  children: {
                    0: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _activeRoomsCount > 0
                            ? 'Ruang ($_activeRoomsCount)'
                            : 'Ruang',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    1: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Obrolan umum',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                  },
                  onValueChanged: (v) {
                    if (v != null) {
                      setState(() => _tabIndex = v);
                      if (v == 1) unawaited(_refreshLobbyAndChat(silent: true));
                    }
                  },
                ),
              ),
            ),
            Expanded(
              child: _tabIndex == 0
                  ? _buildRoomsLobbyTab(context, isDark, ink, sub, bottomInset)
                  : _buildGlobalChatTab(context, isDark, ink, sub, bottomInset),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomsLobbyTab(
    BuildContext context,
    bool isDark,
    Color ink,
    Color sub,
    double bottomInset,
  ) {
    final q = _roomSearchQuery.trim().toLowerCase();
    final filteredRooms = q.isEmpty
        ? _publicRooms
        : _publicRooms.where((r) {
            final hay =
                '${r.effectiveName} ${r.hostName} ${r.hostUsername} ${r.roomCode} ${r.currentTrack?.title ?? ''}'
                    .toLowerCase();
            return hay.contains(q);
          }).toList();

    return RefreshIndicator(
      onRefresh: () => _refreshLobbyAndChat(),
      child: ListView(
        padding: EdgeInsets.fromLTRB(18, 10, 18, bottomInset + 148),
        children: [
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    isDark ? Colors.white : const Color(0xFF101216),
                foregroundColor:
                    isDark ? const Color(0xFF101216) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              onPressed: _busy ? null : _showCreateRoomSheet,
              icon: const Icon(CupertinoIcons.add, size: 20),
              label: const Text(
                'Buat ruang',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: isDark
                    ? Colors.white.withAlpha(20)
                    : const Color(0xFFEBECEF),
                foregroundColor: ink,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              onPressed: _busy ? null : _showJoinByCodeDialog,
              child: _busy
                  ? CupertinoActivityIndicator(color: ink)
                  : const Text(
                      'Gabung dengan kode',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Text(
                'Ruang aktif',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.iosGreen.withAlpha(26),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.iosGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$_onlineCount online',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_publicRooms.isNotEmpty) ...[
            const SizedBox(height: 12),
            CupertinoSearchTextField(
              controller: _roomSearchCtrl,
              placeholder: 'Cari ruang, host, atau lagu...',
              onChanged: (v) => setState(() => _roomSearchQuery = v),
              onSuffixTap: () {
                _roomSearchCtrl.clear();
                setState(() => _roomSearchQuery = '');
              },
            ),
          ],
          const SizedBox(height: 12),
          if (_lobbyLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: CupertinoActivityIndicator()),
            )
          else if (filteredRooms.isEmpty && _lobbyError != null && q.isEmpty)
            LiquidGlassCard(
              radius: 20,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    CupertinoIcons.wifi_exclamationmark,
                    size: 36,
                    color: AppColors.iosRed,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Gagal memuat ruang Dengar Bersama',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _lobbyError!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: sub),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor:
                              isDark ? Colors.white : const Color(0xFF101216),
                          foregroundColor:
                              isDark ? const Color(0xFF101216) : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _lobbyLoading = true;
                            _lobbyError = null;
                          });
                          unawaited(_refreshLobbyAndChat());
                        },
                        icon: const Icon(CupertinoIcons.refresh, size: 16),
                        label: const Text('Coba lagi'),
                      ),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ink,
                          side: BorderSide(color: AppColors.hairlineOf(context)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () async {
                          final ok = await showArchysServerDiagnosticsSheet(
                            context,
                            ref,
                          );
                          if (ok && mounted) {
                            setState(() {
                              _lobbyLoading = true;
                              _lobbyError = null;
                            });
                            unawaited(_refreshLobbyAndChat());
                          }
                        },
                        icon: const Icon(CupertinoIcons.wrench, size: 15),
                        label: const Text('Diagnostik'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else if (filteredRooms.isEmpty)
            LiquidGlassCard(
              radius: 20,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(CupertinoIcons.antenna_radiowaves_left_right,
                      size: 36, color: sub),
                  const SizedBox(height: 10),
                  Text(
                    q.isNotEmpty
                        ? 'Tidak ada ruang yang cocok dengan "$q".'
                        : 'Belum ada ruang publik aktif saat ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Buat ruang baru atau gabung dengan kode temanmu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: sub),
                  ),
                ],
              ),
            )
          else
            IosGroupedListCard(
              radius: 20,
              dividerIndent: 76,
              children: [
                for (final r in filteredRooms)
                  InkWell(
                    onTap: () => _confirmAndJoinPublicRoom(r),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          ArtworkImage(
                            url: r.currentTrack?.bestThumbUrl(size: 160),
                            size: 52,
                            radius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        r.effectiveName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    if (r.isPlaying)
                                      Container(
                                        margin: const EdgeInsets.only(left: 6),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              AppColors.iosGreen.withAlpha(32),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: const Text(
                                          'LIVE',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.iosGreen,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (r.currentTrack != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '♪ ${r.currentTrack!.title}${r.currentTrack!.displayArtist.isNotEmpty ? " · ${r.currentTrack!.displayArtist}" : ""}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: ink.withAlpha(205),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 2),
                                Text(
                                  '${r.hostUsername.isNotEmpty ? "@${r.hostUsername}" : r.hostName} · ${r.memberCount > 0 ? r.memberCount : r.members.length} pendengar${r.queueCount > 0 ? " · ${r.queueCount} antrean" : ""}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, color: sub),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            CupertinoIcons.chevron_forward,
                            size: 17,
                            color: sub.withAlpha(180),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildGlobalChatTab(
    BuildContext context,
    bool isDark,
    Color ink,
    Color sub,
    double bottomInset,
  ) {
    final visible = _globalMessages.where((m) {
      final uname = m.senderUsername.trim().toLowerCase();
      if (uname.isNotEmpty && _blockedUsernames.contains(uname)) return false;
      if (_chatFilterIndex == 1) return m.type == 'room_invite';
      if (_chatFilterIndex == 2) return m.type == 'track_share';
      return true;
    }).toList();
    final myId = ref.read(authProvider).user?.id ?? '';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.iosGreen.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.iosGreen.withAlpha(70),
                    width: 0.65,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.iosGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$_onlineCount online',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (_activeRoomsCount > 0)
                GestureDetector(
                  onTap: () => setState(() => _tabIndex = 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.pillOf(context),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$_activeRoomsCount ruang aktif',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              for (final entry in const [
                (0, 'Semua'),
                (1, 'Undangan'),
                (2, 'Lagu'),
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 5),
                  child: GestureDetector(
                    onTap: () => setState(() => _chatFilterIndex = entry.$1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _chatFilterIndex == entry.$1
                            ? (isDark ? Colors.white : const Color(0xFF101216))
                            : AppColors.pillOf(context),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        entry.$2,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _chatFilterIndex == entry.$1
                              ? (isDark ? const Color(0xFF101216) : Colors.white)
                              : sub,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_pinnedNote != null &&
            _pinnedNote!.text.isNotEmpty &&
            !_pinnedDismissed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: LiquidGlassCard(
              radius: 16,
              tintColor: AppColors.iosGreen.withAlpha(isDark ? 28 : 20),
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      CupertinoIcons.pin_fill,
                      size: 16,
                      color: AppColors.iosGreen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _pinnedNote!.title,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _pinnedNote!.text,
                          style: TextStyle(
                            fontSize: 13,
                            color: sub,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(CupertinoIcons.xmark, size: 15, color: sub),
                    onPressed: () => setState(() => _pinnedDismissed = true),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: _lobbyError != null
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                CupertinoIcons.wifi_exclamationmark,
                                size: 42,
                                color: AppColors.iosRed,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Obrolan umum belum dapat dimuat',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _lobbyError!,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: sub),
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: isDark
                                          ? Colors.white
                                          : const Color(0xFF101216),
                                      foregroundColor: isDark
                                          ? const Color(0xFF101216)
                                          : Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                    onPressed: () =>
                                        unawaited(_refreshLobbyAndChat()),
                                    icon: const Icon(CupertinoIcons.refresh,
                                        size: 16),
                                    label: const Text('Muat ulang'),
                                  ),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: ink,
                                      side: BorderSide(
                                        color: AppColors.hairlineOf(context),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                    ),
                                    onPressed: () async {
                                      final ok =
                                          await showArchysServerDiagnosticsSheet(
                                        context,
                                        ref,
                                      );
                                      if (ok && mounted) {
                                        unawaited(_refreshLobbyAndChat());
                                      }
                                    },
                                    icon: const Icon(CupertinoIcons.wrench,
                                        size: 15),
                                    label: const Text('Diagnostik'),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.chat_bubble_2,
                                size: 42,
                                color: sub.withAlpha(140),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                _chatFilterIndex == 0
                                    ? 'Belum ada percakapan di Obrolan umum. Mulai sapa atau bagikan lagu favoritmu!'
                                    : 'Belum ada pesan untuk kategori ini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14, color: sub),
                              ),
                            ],
                          ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _refreshLobbyAndChat(),
                  child: ListView.builder(
                    controller: _globalScrollCtrl,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    itemCount: visible.length,
                    itemBuilder: (_, i) {
                      final msg = visible[i];
                      final isMine = myId.isNotEmpty && msg.senderId == myId;
                      return _buildGlobalChatBubble(msg, isMine, isDark, ink, sub);
                    },
                  ),
                ),
        ),
        if (_replyTarget != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withAlpha(18)
                  : const Color(0xFFECEEF2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.iosGreen,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Membalas ${_replyTarget!.senderName}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        _replyTarget!.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: sub),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(CupertinoIcons.xmark_circle_fill,
                      size: 18, color: sub),
                  onPressed: () => setState(() => _replyTarget = null),
                ),
              ],
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset + 92),
          child: _buildStickyComposer(
            hint: 'Tulis pesan atau bagikan lagu...',
            onSend: _sendGlobalChat,
            onAttach: () => _openComposerAttachSheet(forGlobalChat: true),
            isDark: isDark,
            ink: ink,
            sub: sub,
          ),
        ),
      ],
    );
  }

  Widget _buildTrackShareCard({
    required MusicItem track,
    String? caption,
    GlobalChatReply? replyTo,
    required bool isDark,
    required Color ink,
    required Color sub,
    required String contextLabel,
  }) {
    final durLabel = _formatDuration(track.durationSeconds ?? 0);
    return LiquidGlassCard(
      radius: 20,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (replyTo != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withAlpha(14)
                    : Colors.black.withAlpha(10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    replyTo.senderName,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  Text(
                    replyTo.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: sub),
                  ),
                ],
              ),
            ),
          ],
          if (caption != null && caption.trim().isNotEmpty) ...[
            Text(
              caption.trim(),
              style: TextStyle(fontSize: 14.5, color: ink, height: 1.32),
            ),
            const SizedBox(height: 10),
          ],
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withAlpha(12)
                  : const Color(0xFFF3F4F7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                ArtworkImage(
                  url: track.bestThumbUrl(size: 160),
                  size: 52,
                  radius: 10,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        durLabel.isNotEmpty
                            ? '${track.displayArtist} · $durLabel'
                            : track.displayArtist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: sub),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isDark ? Colors.white : const Color(0xFF101216),
                    foregroundColor:
                        isDark ? const Color(0xFF101216) : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    ref.read(playerProvider.notifier).playTrack(
                          track,
                          contextName: contextLabel,
                        );
                  },
                  icon: const Icon(CupertinoIcons.play_fill, size: 15),
                  label: const Text(
                    'Putar',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ink,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  side: BorderSide(color: AppColors.hairlineOf(context)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () {
                  ref.read(playerProvider.notifier).addToQueue(track);
                  showIosCenterHudToast(
                    context,
                    message: 'Ditambahkan ke antrean',
                    icon: CupertinoIcons.text_badge_plus,
                  );
                },
                icon: const Icon(CupertinoIcons.plus, size: 15),
                label: const Text(
                  'Antrean',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalChatBubble(
    GlobalChatMessage msg,
    bool isMine,
    bool isDark,
    Color ink,
    Color sub,
  ) {
    final senderLabel = msg.senderUsername.isNotEmpty
        ? '@${msg.senderUsername}'
        : msg.senderName;
    final clock = _formatShortClock(msg.createdAtMs);

    Widget cardBody;
    if (msg.type == 'room_invite' && msg.roomInvite != null) {
      final inv = msg.roomInvite!;
      cardBody = LiquidGlassCard(
        radius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  ArtworkImage(
                    url: inv.trackThumb,
                    size: 56,
                    radius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              CupertinoIcons.dot_radiowaves_left_right,
                              size: 14,
                              color: AppColors.iosGreen,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Dengar Bersama · ${inv.roomCode}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: sub,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          inv.roomName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                        if (inv.trackTitle.isNotEmpty)
                          Text(
                            '${inv.trackTitle}${inv.trackArtist.isNotEmpty ? " · ${inv.trackArtist}" : ""}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: sub),
                          ),
                        Text(
                          '${inv.hostUsername.isNotEmpty ? "@${inv.hostUsername}" : senderLabel} · ${inv.memberCount} mendengarkan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: sub),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 0.7,
              thickness: 0.7,
              color: AppColors.hairlineOf(context),
            ),
            InkWell(
              onTap: () => _joinRoomWithGate(inv.roomCode),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    'Gabung',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    } else if (msg.type == 'track_share' && msg.track != null) {
      cardBody = _buildTrackShareCard(
        track: msg.track!,
        caption: msg.text,
        replyTo: msg.replyTo,
        isDark: isDark,
        ink: ink,
        sub: sub,
        contextLabel: 'Obrolan umum',
      );
    } else {
      cardBody = LiquidGlassCard(
        radius: 18,
        tintColor: isMine
            ? (isDark ? const Color(0xFF232834) : const Color(0xFFE9EBEF))
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (msg.replyTo != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withAlpha(14)
                      : Colors.black.withAlpha(10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.replyTo!.senderName,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    Text(
                      msg.replyTo!.text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: sub),
                    ),
                  ],
                ),
              ),
            ],
            Text(
              msg.text,
              style: TextStyle(fontSize: 15, color: ink, height: 1.35),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isMine) ...[
            GestureDetector(
              onTap: () => showPublicProfileSheet(
                context,
                ref,
                identifier: msg.senderUsername.isNotEmpty
                    ? msg.senderUsername
                    : msg.senderId,
              ),
              child: ArchysUserAvatar(
                name: msg.senderName,
                picture: msg.senderPicture,
                size: 36,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, right: 4, bottom: 4),
                  child: Text(
                    isMine
                        ? (clock.isNotEmpty ? 'Kamu · $clock' : 'Kamu')
                        : (clock.isNotEmpty
                            ? '$senderLabel · $clock'
                            : senderLabel),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: sub,
                    ),
                  ),
                ),
                GestureDetector(
                  onLongPress: () => _openGlobalMessageMenu(
                    msg,
                    SizedBox(width: 280, child: cardBody),
                  ),
                  child: cardBody,
                ),
                _buildReactionPillsRow(
                  msg.reactions,
                  (emoji) => _toggleGlobalReaction(msg.id, emoji),
                  isMine,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveRoomScaffold(
    BuildContext context,
    ListenTogetherRoom room,
  ) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final authUser = ref.read(authProvider).user;
    final playerState = ref.watch(playerProvider);
    final track = room.currentTrack ?? playerState.currentTrack;

    final profiles = room.memberProfiles.isNotEmpty
        ? room.memberProfiles
        : room.members
            .map(
              (m) => ListenTogetherMember(
                name: m,
                isHost: m == room.hostName,
              ),
            )
            .toList();

    final canControl = _isHost || room.allowAllControl;
    final totalDurationMs =
        (track?.durationSeconds ?? 0) > 0
            ? (track!.durationSeconds! * 1000)
            : playerState.duration.inMilliseconds;
    final displayPosMs = _isHost
        ? playerState.position.inMilliseconds
        : room.positionMs;
    final progress = totalDurationMs > 0
        ? (displayPosMs / totalDurationMs).clamp(0.0, 1.0)
        : 0.0;
    final effectivePlaying = _isHost ? playerState.isPlaying : room.isPlaying;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              room.effectiveName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Kode ${room.roomCode} · ${profiles.length} pendengar',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: sub,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(CupertinoIcons.ellipsis),
            onPressed: _openRoomOptionsSheet,
          ),
        ],
      ),
      body: SubscreenMiniPlayerLayer(
        child: Column(
          children: [
            // Interactive Now Playing Stage inside room
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: LiquidGlassCard(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        if (track != null)
                          ArtworkImage(
                            url: track.bestThumbUrl(size: 160),
                            size: 56,
                            radius: 14,
                          )
                        else
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withAlpha(18)
                                  : const Color(0xFFEBECEF),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              CupertinoIcons.dot_radiowaves_left_right,
                              size: 26,
                              color: sub,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track?.title ?? 'Belum ada lagu diputar',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                track != null
                                    ? track.displayArtist
                                    : (canControl
                                        ? 'Ketuk + Tambah lagu untuk mulai'
                                        : 'Menunggu host memutar lagu'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: sub),
                              ),
                            ],
                          ),
                        ),
                        if (canControl) ...[
                          IconButton(
                            onPressed: track != null
                                ? () => _toggleRoomPlayPause(room)
                                : null,
                            icon: Icon(
                              effectivePlaying
                                  ? CupertinoIcons.pause_circle_fill
                                  : CupertinoIcons.play_circle_fill,
                              color: ink,
                              size: 34,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              CupertinoIcons.forward_end_alt_fill,
                              color: ink,
                              size: 24,
                            ),
                            onPressed: _skipRoomTrack,
                          ),
                        ] else if (track != null)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              backgroundColor: AppColors.pillOf(context),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            onPressed: () => _manualSyncFromHost(room),
                            icon: Icon(
                              CupertinoIcons.arrow_2_circlepath,
                              size: 14,
                              color: ink,
                            ),
                            label: Text(
                              'Sinkron',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (track != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 3.5,
                          backgroundColor: isDark
                              ? Colors.white.withAlpha(24)
                              : Colors.black.withAlpha(18),
                          valueColor: AlwaysStoppedAnimation<Color>(ink),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            _formatDurationMs(displayPosMs),
                            style: TextStyle(fontSize: 11.5, color: sub),
                          ),
                          const Spacer(),
                          Text(
                            canControl
                                ? 'Kamu mengatur musik'
                                : (effectivePlaying
                                    ? 'Sinkron dengan host'
                                    : 'Host menjeda pemutaran'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            totalDurationMs > 0
                                ? _formatDurationMs(totalDurationMs)
                                : '--:--',
                            style: TextStyle(fontSize: 11.5, color: sub),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Horizontal member avatars
            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: profiles.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) {
                  final m = profiles[i];
                  final isSelf = authUser != null &&
                      ((m.id.isNotEmpty && m.id == authUser.id) ||
                          (m.username.isNotEmpty &&
                              m.username == authUser.username));
                  return GestureDetector(
                    onTap: () => _openMemberAvatarActions(room, m),
                    child: SizedBox(
                      width: 62,
                      child: Column(
                        children: [
                          ArchysUserAvatar(
                            name: m.name,
                            picture: m.picture,
                            size: 52,
                            showCrown: m.isHost,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            isSelf ? 'Kamu' : m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            // 4 circular action buttons
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _roomCircleAction(
                    context,
                    icon: CupertinoIcons.list_bullet,
                    label: 'Berikutnya',
                    badge: room.queue.length,
                    onTap: _openQueueSheet,
                  ),
                  _roomCircleAction(
                    context,
                    icon: CupertinoIcons.add,
                    label: 'Tambah lagu',
                    onTap: () => _openTrackPickerSheet(asRequest: !canControl),
                  ),
                  _roomCircleAction(
                    context,
                    icon: CupertinoIcons.tray_arrow_down,
                    label: 'Permintaan',
                    badge: room.requests.length,
                    onTap: _openRequestsSheet,
                  ),
                  _roomCircleAction(
                    context,
                    icon: CupertinoIcons.share,
                    label: 'Undang',
                    onTap: () => _openInviteSheet(room),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Divider(
              height: 0.7,
              thickness: 0.7,
              color: AppColors.hairlineOf(context),
            ),
            // Collapsible "Obrolan ruang" header
            InkWell(
              onTap: () =>
                  setState(() => _roomChatExpanded = !_roomChatExpanded),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Row(
                  children: [
                    Text(
                      'Obrolan ruang',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      _roomChatExpanded
                          ? CupertinoIcons.chevron_down
                          : CupertinoIcons.chevron_right,
                      size: 18,
                      color: sub,
                    ),
                  ],
                ),
              ),
            ),
            // Room chat list
            Expanded(
              child: _roomChatExpanded
                  ? (room.messages.isEmpty
                      ? Center(
                          child: Icon(
                            CupertinoIcons.headphones,
                            size: 38,
                            color: sub.withAlpha(140),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                          itemCount: room.messages.length,
                          itemBuilder: (_, i) {
                            final msg = room.messages[i];
                            final isSys = msg.type == 'system';
                            if (isSys) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Center(
                                  child: Text(
                                    msg.text,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: sub,
                                    ),
                                  ),
                                ),
                              );
                            }
                            final clock = _formatShortClock(msg.createdAtMs);
                            final bubbleCard =
                                (msg.type == 'track_share' && msg.track != null)
                                    ? _buildTrackShareCard(
                                        track: msg.track!,
                                        caption: msg.text,
                                        replyTo: msg.replyTo,
                                        isDark: isDark,
                                        ink: ink,
                                        sub: sub,
                                        contextLabel: room.effectiveName,
                                      )
                                    : LiquidGlassCard(
                                        radius: 16,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  msg.senderUsername.isNotEmpty
                                                      ? '@${msg.senderUsername}'
                                                      : msg.senderName,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: sub,
                                                  ),
                                                ),
                                                if (clock.isNotEmpty) ...[
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    clock,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: sub.withAlpha(170),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if (msg.replyTo != null) ...[
                                              const SizedBox(height: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? Colors.white
                                                          .withAlpha(14)
                                                      : Colors.black
                                                          .withAlpha(10),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '${msg.replyTo!.senderName}: ${msg.replyTo!.text}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color: sub,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 2),
                                            Text(
                                              msg.text,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                color: ink,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ArchysUserAvatar(
                                    name: msg.senderName,
                                    picture: msg.senderPicture,
                                    size: 30,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        GestureDetector(
                                          onLongPress: () =>
                                              _openRoomMessageMenu(
                                            room,
                                            msg,
                                            SizedBox(
                                              width: 280,
                                              child: bubbleCard,
                                            ),
                                          ),
                                          child: bubbleCard,
                                        ),
                                        _buildReactionPillsRow(
                                          msg.reactions,
                                          (emoji) => _toggleRoomReaction(
                                            room,
                                            msg.id,
                                            emoji,
                                          ),
                                          false,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ))
                  : const SizedBox.shrink(),
            ),
            if (_roomReplyTarget != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withAlpha(18)
                      : const Color(0xFFECEEF2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Membalas ${_roomReplyTarget!.senderName}: ${_roomReplyTarget!.text}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: ink),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(CupertinoIcons.xmark_circle_fill,
                          size: 17, color: sub),
                      onPressed: () => setState(() => _roomReplyTarget = null),
                    ),
                  ],
                ),
              ),
            // Sticky room message composer above mini player
            Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, bottomInset + 92),
              child: _buildStickyComposer(
                hint: 'Tulis pesan di ruang...',
                onSend: _sendRoomChat,
                onAttach: () => _openComposerAttachSheet(forGlobalChat: false),
                isDark: isDark,
                ink: ink,
                sub: sub,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roomCircleAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? Colors.white.withAlpha(20)
                      : const Color(0xFFF0F1F4),
                  border: Border.all(
                    color: AppColors.hairlineOf(context),
                    width: 0.65,
                  ),
                ),
                child: Icon(icon, size: 22, color: ink),
              ),
              if (badge > 0)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.iosRed,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyComposer({
    required String hint,
    required VoidCallback onSend,
    VoidCallback? onAttach,
    required bool isDark,
    required Color ink,
    required Color sub,
  }) {
    final hasText = _chatCtrl.text.trim().isNotEmpty;
    return Container(
      padding: EdgeInsets.fromLTRB(onAttach != null ? 6 : 16, 4, 6, 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withAlpha(18) : const Color(0xFFECEEF2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.hairlineOf(context),
          width: 0.7,
        ),
      ),
      child: Row(
        children: [
          if (onAttach != null) ...[
            GestureDetector(
              onTap: onAttach,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? Colors.white.withAlpha(22)
                      : Colors.black.withAlpha(12),
                ),
                child: Icon(CupertinoIcons.plus, size: 18, color: ink),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              controller: _chatCtrl,
              textInputAction: TextInputAction.send,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => onSend(),
              style: TextStyle(fontSize: 15, color: ink),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: sub),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          GestureDetector(
            onTap: hasText ? onSend : null,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasText
                    ? (isDark ? Colors.white : const Color(0xFF101216))
                    : (isDark
                        ? Colors.white.withAlpha(26)
                        : const Color(0xFFD5D8DF)),
              ),
              child: Icon(
                CupertinoIcons.arrow_up,
                size: 18,
                color: hasText
                    ? (isDark ? const Color(0xFF101216) : Colors.white)
                    : sub,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// EQUALIZER SCREEN ("Ekualiser")
// ---------------------------------------------------------------------------
class EqualizerScreen extends ConsumerStatefulWidget {
  const EqualizerScreen({super.key});

  @override
  ConsumerState<EqualizerScreen> createState() => _EqualizerScreenState();
}

class _EqualizerScreenState extends ConsumerState<EqualizerScreen> {
  static const Map<String, List<double>> _defaultPresets = {
    'Datar': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass kuat': [7.5, 4.5, 0.0, -1.0, 1.5],
    'Treble kuat': [-1.0, 0.5, 2.5, 6.0, 8.5],
    'Vokal jelas': [-2.5, 1.5, 6.5, 4.5, 0.5],
    'Elektronik': [5.5, 3.0, -1.5, 4.0, 6.0],
    'Rock': [4.5, 2.0, -1.0, 3.5, 5.5],
  };

  static const List<String> _freqLabels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
  bool _showPerFreq = false;
  Timer? _fxPollTimer;
  List<double> _liveSpectrum = const [];
  bool _hwEqSupported = true;
  int _hwBandsCount = 5;
  int _reverbPreset = 0;

  @override
  void initState() {
    super.initState();
    _pollAudioFxInfo();
    _fxPollTimer = Timer.periodic(
      const Duration(milliseconds: 95),
      (_) => _pollAudioFxInfo(),
    );
  }

  @override
  void dispose() {
    _fxPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _pollAudioFxInfo() async {
    final info = await ref.read(devicePermissionsProvider.notifier).getAudioFxInfo();
    if (!mounted || info == null) return;
    final rawSpec = info['spectrum'];
    final spec = rawSpec is List
        ? rawSpec.map((e) => (e is num) ? e.toDouble().clamp(0.0, 1.0) : 0.0).toList()
        : const <double>[];
    setState(() {
      _hwEqSupported = info['supported'] == true;
      _hwBandsCount = (info['numBands'] as num?)?.toInt() ?? 5;
      _reverbPreset = (info['reverbPreset'] as num?)?.toInt() ?? 0;
      _liveSpectrum = spec;
    });
  }

  void _promptSaveCustomPreset(List<double> bands) {
    final nameCtrl = TextEditingController();
    showArchysGlassDialog<void>(
      context: context,
      title: const Text('Simpan preset baru'),
      content: TextField(
        controller: nameCtrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Contoh: Malam Tenang'),
      ),
      actionsBuilder: (ctx) => [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        FilledButton(
          onPressed: () async {
            final label = nameCtrl.text.trim().isEmpty ? 'Kustom' : nameCtrl.text.trim();
            await ref.read(settingsProvider.notifier).saveCustomEqPreset(label, bands);
            if (ctx.mounted) Navigator.pop(ctx);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Preset "$label" disimpan permanen')),
              );
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    ).whenComplete(nameCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final bands = settings.eqBands;
    final allPresets = <String, List<double>>{
      ..._defaultPresets,
      ...settings.customEqPresets,
    };
    final headphoneProfile = settings.eqHeadphoneProfile == 'Bawaan'
        ? 'Default / Tanpa profil khusus'
        : settings.eqHeadphoneProfile;
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);

    final bassVal = ((bands[0] + bands[1]) / 2.0).clamp(-12.5, 12.5);
    final vocalVal = bands[2].clamp(-12.5, 12.5);
    final trebleVal = ((bands[3] + bands[4]) / 2.0).clamp(-12.5, 12.5);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ekualiser'),
        actions: [
          IconButton(
            icon: Icon(Icons.add_rounded, color: ink),
            tooltip: 'Tambah preset baru',
            onPressed: () => _promptSaveCustomPreset(bands),
          ),
        ],
      ),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            MediaQuery.of(context).padding.bottom + 176,
          ),
        children: [
          LiquidGlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: LiquidGlassSwitchTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Pakai ekualiser',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink),
              ),
              subtitle: Text(
                settings.eqEnabled ? 'Aktif (${settings.eqPreset})' : 'Mati',
                style: TextStyle(fontSize: 13, color: sub),
              ),
              value: settings.eqEnabled,
              onChanged: (v) => ref.read(settingsProvider.notifier).setEqEnabled(v),
            ),
          ),
          const SizedBox(height: 14),

          // Live Frequency Curve + Hardware FFT Spectrum Card (-12,5 to +12,5 dB across 100, 1k, 10k)
          LiquidGlassCard(
            radius: 22,
            chromaticAccent: settings.eqEnabled ? AppColors.horizonBlue : null,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, right: 4, bottom: 6),
                  child: Row(
                    children: [
                      Icon(
                        _hwEqSupported
                            ? CupertinoIcons.waveform
                            : CupertinoIcons.slider_horizontal_3,
                        size: 14,
                        color: _hwEqSupported ? AppColors.iosGreen : sub,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _hwEqSupported
                              ? 'Hardware DSP $_hwBandsCount-Band Aktif${_reverbPreset > 0 ? ' · Reverb On' : ''}'
                              : 'Putar lagu untuk mengaktifkan DSP Hardware',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: sub,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 184,
                  child: CustomPaint(
                    painter: _EqCurvePainter(
                      bands: bands,
                      spectrum: _liveSpectrum,
                      enabled: settings.eqEnabled,
                      isDark: isDark,
                      lineColor: ink,
                      gridColor: border,
                      textColor: sub,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Preset',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: sub),
            ),
          ),
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: allPresets.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final entry = allPresets.entries.elementAt(idx);
                final selected = settings.eqPreset == entry.key;
                final isCustom = settings.customEqPresets.containsKey(entry.key) &&
                    !_defaultPresets.containsKey(entry.key);
                return InputChip(
                  label: Text(entry.key),
                  selected: selected,
                  onSelected: (_) => ref
                      .read(settingsProvider.notifier)
                      .setEqPreset(entry.key, entry.value),
                  onDeleted: isCustom
                      ? () => ref
                          .read(settingsProvider.notifier)
                          .deleteCustomEqPreset(entry.key)
                      : null,
                  deleteIconColor: sub,
                );
              },
            ),
          ),
          const SizedBox(height: 18),

          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Nada',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: sub),
            ),
          ),
          LiquidGlassCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _toneSlider(
                  label: 'Bass',
                  value: bassVal,
                  ink: ink,
                  sub: sub,
                  onChanged: (v) {
                    final next = List<double>.from(bands);
                    next[0] = v;
                    next[1] = v * 0.7;
                    ref.read(settingsProvider.notifier).setEqPreset('Kustom', next);
                  },
                ),
                _toneSlider(
                  label: 'Vokal',
                  value: vocalVal,
                  ink: ink,
                  sub: sub,
                  onChanged: (v) => ref.read(settingsProvider.notifier).setEqBand(2, v),
                ),
                _toneSlider(
                  label: 'Treble',
                  value: trebleVal,
                  ink: ink,
                  sub: sub,
                  onChanged: (v) {
                    final next = List<double>.from(bands);
                    next[3] = v * 0.75;
                    next[4] = v;
                    ref.read(settingsProvider.notifier).setEqPreset('Kustom', next);
                  },
                ),
                const Divider(height: 20),
                InkWell(
                  onTap: () => setState(() => _showPerFreq = !_showPerFreq),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Atur per frekuensi',
                            style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                          ),
                        ),
                        Text(
                          _showPerFreq ? 'Sembunyikan' : 'Tampilkan',
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          _showPerFreq
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: sub,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showPerFreq) ...[
                  const SizedBox(height: 12),
                  ...List.generate(5, (i) {
                    return _toneSlider(
                      label: _freqLabels[i],
                      value: bands[i],
                      ink: ink,
                      sub: sub,
                      onChanged: (v) => ref.read(settingsProvider.notifier).setEqBand(i, v),
                    );
                  }),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () => ref
                          .read(settingsProvider.notifier)
                          .setEqPreset('Datar', _defaultPresets['Datar']!),
                      child: const Text(
                        'Setel ulang',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                          foregroundColor: isDark ? Colors.black : Colors.white,
                        ),
                        onPressed: () => _promptSaveCustomPreset(bands),
                        child: const Text(
                          'Simpan sebagai preset',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'Audio FX & Hardware DSP',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: sub),
            ),
          ),
          LiquidGlassCard(
            radius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _dspSlider(
                  label: 'Preamp',
                  valueLabel:
                      '+${settings.eqPreampDb.toStringAsFixed(1).replaceAll('.', ',')} dB',
                  value: settings.eqPreampDb,
                  min: 0.0,
                  max: 12.0,
                  ink: ink,
                  sub: sub,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setEqPreampDb(v),
                ),
                _dspSlider(
                  label: 'Bass Boost',
                  valueLabel: '${(settings.bassBoostLevel * 100).round()}%',
                  value: settings.bassBoostLevel,
                  min: 0.0,
                  max: 1.0,
                  ink: ink,
                  sub: sub,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setBassBoostLevel(v),
                ),
                _dspSlider(
                  label: '3D Spatial',
                  valueLabel: '${(settings.virtualizerLevel * 100).round()}%',
                  value: settings.virtualizerLevel,
                  min: 0.0,
                  max: 1.0,
                  ink: ink,
                  sub: sub,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setVirtualizerLevel(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Consumer(
            builder: (ctx, pRef, _) {
              final player = pRef.watch(playerProvider);
              return LiquidGlassCard(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        player.usbDacConnected
                            ? Icons.usb_rounded
                            : Icons.speaker_group_rounded,
                        color: player.usbDacConnected
                            ? AppColors.iosGreen
                            : ink,
                      ),
                      title: Text(
                        player.outputDeviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                      ),
                      subtitle: Text(
                        player.usbDacConnected
                            ? (player.bitPerfectActive
                                ? 'USB DAC Bit-Perfect aktif (DSP dilewati)'
                                : 'USB DAC terdeteksi')
                            : 'Output audio standar Android',
                        style: TextStyle(color: sub, fontSize: 12.5),
                      ),
                      trailing: IconButton(
                        icon: Icon(CupertinoIcons.refresh, size: 18, color: sub),
                        onPressed: () => pRef
                            .read(playerProvider.notifier)
                            .refreshAudioOutputInfo(),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    LiquidGlassSwitchTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Bit-Perfect USB DAC',
                        style: TextStyle(fontWeight: FontWeight.w600, color: ink),
                      ),
                      subtitle: Text(
                        'Lewati resampling mixer Android saat USB DAC tersambung',
                        style: TextStyle(fontSize: 12, color: sub),
                      ),
                      value: settings.bitPerfectUsbDac,
                      onChanged: (v) => pRef
                          .read(playerProvider.notifier)
                          .setBitPerfectUsbDac(v),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Profil headphone
          LiquidGlassCard(
            radius: 20,
            child: ListTile(
              leading: Icon(Icons.headphones_rounded, color: ink),
              title: Text('Profil headphone', style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
              subtitle: Text(headphoneProfile, style: TextStyle(color: sub, fontSize: 12.5)),
              trailing: Icon(Icons.chevron_right_rounded, color: sub),
              onTap: () => _pickHeadphoneProfile(context, headphoneProfile),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _dspSlider({
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required Color ink,
    required Color sub,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 78,
          child: Text(label,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink)),
        ),
        Expanded(
          child: LiquidGlassRangeSlider(
            min: min,
            max: max,
            compact: true,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 58,
          child: Text(
            valueLabel,
            textAlign: TextAlign.end,
            style: GoogleFonts.jetBrainsMono(fontSize: 12, color: sub),
          ),
        ),
      ],
    );
  }

  Widget _toneSlider({
    required String label,
    required double value,
    required Color ink,
    required Color sub,
    required ValueChanged<double> onChanged,
  }) {
    final isZero = value.abs() < 0.05;
    final valLabel = isZero
        ? '0 dB'
        : '${value > 0 ? '+' : ''}${value.toStringAsFixed(1).replaceAll('.', ',')} dB';
    return Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink)),
        ),
        Expanded(
          child: LiquidGlassRangeSlider(
            min: -12.5,
            max: 12.5,
            compact: true,
            value: value.clamp(-12.5, 12.5),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 58,
          child: Text(
            valLabel,
            textAlign: TextAlign.end,
            style: GoogleFonts.jetBrainsMono(fontSize: 12, color: sub),
          ),
        ),
      ],
    );
  }

  void _pickHeadphoneProfile(BuildContext context, String currentProfile) {
    final profiles = [
      'Default / Tanpa profil khusus',
      'Sony WH-1000XM5 (Balanced Warmth)',
      'Apple AirPods Pro 2 (Crisp Vocal)',
      'Sennheiser HD 600 (Reference Flat)',
      'In-Ear Monitor / IEM Bass Boost',
    ];
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: profiles
            .map(
              (p) => ListTile(
                title: Text(p),
                trailing: currentProfile == p
                    ? const Icon(Icons.check_rounded, color: AppColors.horizonBlue)
                    : null,
                onTap: () {
                  ref.read(settingsProvider.notifier).setEqHeadphoneProfile(p);
                  Navigator.pop(ctx);
                },
              ),
            )
            .toList(),
      ),
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  final List<double> bands;
  final List<double> spectrum;
  final bool enabled;
  final bool isDark;
  final Color lineColor;
  final Color gridColor;
  final Color textColor;

  _EqCurvePainter({
    required this.bands,
    this.spectrum = const [],
    required this.enabled,
    required this.isDark,
    required this.lineColor,
    required this.gridColor,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 42.0;
    const rightPad = 14.0;
    const bottomPad = 22.0;
    const topPad = 8.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - bottomPad - topPad;
    if (chartW <= 24 || chartH <= 24) return;
    final midY = topPad + chartH / 2;

    // Subtle shaded lower half below 0 dB
    canvas.drawRect(
      Rect.fromLTWH(leftPad, midY, chartW, chartH / 2),
      Paint()..color = isDark ? Colors.white.withAlpha(10) : Colors.black.withAlpha(14),
    );

    // Live hardware Visualizer FFT spectrum bars behind the EQ curve
    if (spectrum.isNotEmpty) {
      final barCount = spectrum.length;
      final slotW = chartW / barCount;
      final barPaint = Paint()
        ..color = (enabled ? AppColors.horizonBlue : lineColor).withAlpha(isDark ? 64 : 46);
      for (var i = 0; i < barCount; i++) {
        final amp = spectrum[i].clamp(0.0, 1.0);
        if (amp <= 0.01) continue;
        final bh = amp * (chartH * 0.82);
        final x = leftPad + i * slotW + slotW * 0.18;
        final w = slotW * 0.64;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, topPad + chartH - bh, w, bh),
          const Radius.circular(3),
        );
        canvas.drawRRect(rect, barPaint);
      }
    }

    final gridPaint = Paint()
      ..color = gridColor.withAlpha(170)
      ..strokeWidth = 0.7;

    const yLabels = ['12,5', '10', '7,5', '5', '2,5', '0', '-2,5', '-5', '-7,5', '-10', '-12,5'];
    for (var i = 0; i < yLabels.length; i++) {
      final y = topPad + chartH * (i / (yLabels.length - 1));
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: yLabels[i],
          style: TextStyle(fontSize: 9.5, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    // Vertical guide lines for 100, 1k, 10k
    for (final ratio in [0.22, 0.54, 0.88]) {
      final x = leftPad + chartW * ratio;
      canvas.drawLine(Offset(x, topPad), Offset(x, topPad + chartH), gridPaint);
    }

    void drawFreqLabel(String text, double x) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontSize: 10.5, color: textColor)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - 16));
    }

    drawFreqLabel('100', leftPad + chartW * 0.22);
    drawFreqLabel('1k', leftPad + chartW * 0.54);
    drawFreqLabel('10k', leftPad + chartW * 0.88);

    final points = <Offset>[];
    for (var i = 0; i < 5; i++) {
      final x = leftPad + (chartW * i / 4);
      final normalized = enabled ? (bands[i] / 12.5).clamp(-1.0, 1.0) : 0.0;
      final y = midY - normalized * (chartH * 0.48);
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      path.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    // Translucent area fill between curve and 0 dB baseline
    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, midY)
      ..lineTo(points.first.dx, midY)
      ..close();
    final areaColor = enabled ? AppColors.horizonBlue : lineColor;
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            areaColor.withAlpha(enabled ? 78 : 26),
            areaColor.withAlpha(12),
          ],
        ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = enabled ? lineColor : lineColor.withAlpha(150)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    if (enabled) {
      final haloPaint = Paint()..color = AppColors.horizonBlue.withAlpha(64);
      final dotPaint = Paint()..color = lineColor;
      for (final p in points) {
        canvas.drawCircle(p, 6.5, haloPaint);
        canvas.drawCircle(p, 3.8, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter old) =>
      old.bands != bands ||
      old.spectrum != spectrum ||
      old.enabled != enabled ||
      old.lineColor != lineColor;
}



