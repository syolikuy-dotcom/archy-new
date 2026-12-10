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
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/lunarellys_logo.dart';
import '../widgets/media_card.dart';
import '../widgets/subscreen_mini_player.dart';
import '../widgets/track_tile.dart';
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
// PROFILE SCREEN
// ---------------------------------------------------------------------------
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final library = ref.watch(libraryProvider);
    final user = auth.user;
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 132),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: AppColors.horizonBlue,
                  child: Text(
                    user?.initials ?? 'L',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user?.name ?? 'Pendengar Tamu',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink),
                ),
                const SizedBox(height: 4),
                Text(
                  auth.isSignedInGoogle ? (user?.email ?? 'Google Sync Aktif') : 'Profil Perangkat Lokal',
                  style: TextStyle(color: sub),
                ),
                const SizedBox(height: 16),
                if (auth.isSignedInGoogle)
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: auth.isSyncing
                              ? null
                              : () => ref.read(libraryProvider.notifier).syncWithCloud(),
                          icon: const Icon(Icons.sync_rounded),
                          label: Text(auth.isSyncing ? 'Menyinkron...' : 'Sinkron sekarang'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        onPressed: () async {
                          await ref.read(authProvider.notifier).signOut();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        child: const Text('Keluar'),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const YouTubeMusicLoginScreen(),
                        ),
                      ),
                      icon: const YouTubeMusicLogoIcon(size: 20),
                      label: const Text('Masuk dengan YouTube Music'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _statBadge('Disukai', '${library.likedSongs.length}', ink, sub),
                _statBadge('Playlist', '${library.playlists.length}', ink, sub),
                _statBadge('Diunduh', '${library.downloadedTracks.length}', ink, sub),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _statBadge(String label, String value, Color ink, Color sub) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)),
        Text(label, style: TextStyle(fontSize: 12.5, color: sub)),
      ],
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
// LISTEN TOGETHER SCREEN ("Dengar bersama")
// ---------------------------------------------------------------------------
class ListenTogetherScreen extends ConsumerStatefulWidget {
  const ListenTogetherScreen({super.key});

  @override
  ConsumerState<ListenTogetherScreen> createState() => _ListenTogetherScreenState();
}

class _ListenTogetherScreenState extends ConsumerState<ListenTogetherScreen> {
  final TextEditingController _userCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();

  ListenTogetherRoom? _room;
  bool _isHost = false;
  bool _busy = false;
  bool _pollInFlight = false;
  String? _statusMsg;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    final name = ref.read(authProvider).user?.name ?? 'Pendengar';
    _userCtrl.text = name;
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _userCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _connectOrHost() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    final name = _userCtrl.text.trim().isEmpty ? 'Pendengar' : _userCtrl.text.trim();
    setState(() {
      _busy = true;
      _statusMsg = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      if (code.isNotEmpty) {
        final joined = await api.joinListenTogetherRoom(code, name);
        _startPolling(joined.roomCode);
        setState(() {
          _room = joined;
          _isHost = false;
          _busy = false;
          _statusMsg = 'Terhubung ke ruangan ${joined.roomCode}';
        });
      } else {
        final created = await api.createListenTogetherRoom(name);
        _codeCtrl.text = created.roomCode;
        _startPolling(created.roomCode);
        setState(() {
          _room = created;
          _isHost = true;
          _busy = false;
          _statusMsg = 'Ruangan aktif: ${created.roomCode}';
        });
      }
    } catch (e) {
      setState(() {
        _busy = false;
        _statusMsg = e is MusicApiException ? e.message : e.toString();
      });
    }
  }

  void _startPolling(String code) {
    _pollTimer?.cancel();
    _pollInFlight = false;
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_pollInFlight || !mounted) return;
      _pollInFlight = true;
      try {
        final api = ref.read(apiClientProvider);
        if (_isHost && _room != null) {
          final p = ref.read(playerProvider);
          await api.syncListenTogetherRoom(
            roomCode: code,
            hostToken: _room!.hostToken,
            track: p.currentTrack,
            isPlaying: p.isPlaying,
            positionMs: p.position.inMilliseconds,
          );
        }
        final latest = await api.getListenTogetherState(code);
        if (!mounted) return;
        setState(() => _room = latest);
        if (!_isHost && latest.currentTrack != null) {
          final p = ref.read(playerProvider);
          final notifier = ref.read(playerProvider.notifier);
          final cur = p.currentTrack;
          if (cur?.id != latest.currentTrack!.id) {
            await notifier.playTrack(
              latest.currentTrack!,
              contextName: 'Dengar bersama · ${latest.roomCode}',
            );
          } else if (!p.isBuffering && p.errorMessage == null) {
            if (latest.isPlaying != p.isPlaying) {
              await notifier.togglePlayPause();
            }
            final driftMs = (p.position.inMilliseconds - latest.positionMs).abs();
            if (driftMs > 3000 && latest.positionMs >= 0) {
              await notifier.seek(Duration(milliseconds: latest.positionMs));
            }
          }
        }
      } catch (_) {
      } finally {
        _pollInFlight = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final connected = _room != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Dengar bersama')),
      body: SubscreenMiniPlayerLayer(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(context).padding.bottom + 156,
          ),
        children: [
          LiquidGlassCard(
            radius: 24,
            chromaticAccent: connected ? AppColors.horizonBlue : null,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: [
                Icon(
                  Icons.groups_rounded,
                  size: 56,
                  color: connected ? AppColors.horizonBlue : ink,
                ),
                const SizedBox(height: 12),
                Text(
                  'Dengar bersama',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink),
                ),
                const SizedBox(height: 4),
                Text(
                  connected ? 'Terhubung · ${_room!.roomCode} (${_room!.members.length} anggota)' : 'Terputus · Musik lokal tetap aktif',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: connected ? AppColors.horizonBlue : sub,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : const Color(0xFF111315),
                      foregroundColor: isDark ? Colors.black : Colors.white,
                    ),
                    onPressed: _busy
                        ? null
                        : () {
                            if (connected) {
                              _pollTimer?.cancel();
                              setState(() {
                                _room = null;
                                _isHost = false;
                                _statusMsg = null;
                              });
                            } else {
                              _connectOrHost();
                            }
                          },
                    child: _busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: isDark ? Colors.black : Colors.white,
                            ),
                          )
                        : Text(connected ? 'Putuskan' : 'Hubungkan'),
                  ),
                ),
                if (connected) ...[
                  const SizedBox(height: 12),
                  LiquidGlassTap(
                    onTap: () {
                      final code = _room!.roomCode;
                      Clipboard.setData(ClipboardData(text: code));
                      HapticFeedback.lightImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Kode ruang "$code" disalin')),
                      );
                    },
                    child: LiquidGlassCapsule(
                      blurSigma: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            CupertinoIcons.doc_on_clipboard,
                            size: 15,
                            color: AppColors.horizonBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Salin Kode ${_room!.roomCode}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.horizonBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (_statusMsg != null) ...[
                  const SizedBox(height: 12),
                  Text(_statusMsg!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: sub)),
                ],
                const SizedBox(height: 22),
                TextField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama pengguna',
                    hintText: 'Masukkan namamu',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Kode sesi',
                    hintText: 'Kosongkan untuk buat ruang baru',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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



