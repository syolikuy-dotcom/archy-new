import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../services/local_music_service.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/media_card.dart';
import '../widgets/track_tile.dart';
import 'detail_screens.dart';
import 'you_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  static const List<String> _mainTabs = [
    'Semua',
    'Playlist',
    'Lagu',
    'Album',
    'Artis',
    'Episode',
    'Saluran',
    'Diunduh',
    'Lokal',
  ];

  int _tabIndex = 0;
  int _songSubFilter = 0;
  int _artistSubFilter = 0;
  int _episodeSubFilter = 0;
  String _sortMode = 'Tanggal ditambahkan';
  bool _sortAscending = false;
  bool _gridMode = false;
  bool _showInlineSearch = false;
  final TextEditingController _filterCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final startTab = ref.read(settingsProvider).libraryStartTab;
    _tabIndex = switch (startTab) {
      'playlist' => 1,
      'lagu' => 2,
      'album' => 3,
      'artis' => 4,
      'diunduh' => 7,
      'lokal' => 8,
      _ => 0,
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(localMusicProvider.notifier).scan(requestPermissionIfNeeded: false);
      }
    });
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(libraryProvider);
    final appLanguage = ref.watch(
      settingsProvider.select((s) => s.appLanguage),
    );
    final topSongsCount = ref.watch(
      settingsProvider.select((s) => s.topSongsCount),
    );
    final topSongsEnabled = ref.watch(
      settingsProvider.select((s) => s.topSongsPlaylistEnabled),
    );
    final hasTrack = ref.watch(playerProvider.select((s) => s.currentTrack != null));
    final islandEnabled = ref.watch(
      settingsProvider.select((s) => s.dynamicIslandEnabled),
    );
    final islandAlways = ref.watch(
      settingsProvider.select((s) => s.dynamicIslandAlwaysVisible),
    );
    final islandPosition = ref.watch(
      settingsProvider.select((s) => s.dynamicIslandPosition),
    );
    final islandShown = islandEnabled && (islandAlways || hasTrack);
    final islandClearance =
        islandShown ? (islandPosition == 'notch' ? 8.0 : 42.0) : 0.0;
    final T = AppStrings.of(appLanguage);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final isDark = AppColors.isDark(context);
    final activeTint = ink;

    final query = _filterCtrl.text.trim().toLowerCase();

    List<MusicItem> sortTracks(List<MusicItem> input) {
      var list = input
          .where((t) =>
              query.isEmpty || '${t.title} ${t.artistDisplay}'.toLowerCase().contains(query))
          .toList();
      if (_sortMode == 'Judul') {
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      } else if (_sortMode == 'Terbanyak diputar') {
        list.sort(
          (a, b) => (library.playCounts[b.id] ?? 0).compareTo(library.playCounts[a.id] ?? 0),
        );
      }
      if (_sortAscending) {
        list = list.reversed.toList();
      }
      return list;
    }

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, 16 + islandClearance, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    T.yourLibrary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
                if (_showInlineSearch)
                  IconButton(
                    icon: Icon(CupertinoIcons.xmark_circle_fill, color: sub),
                    onPressed: () {
                      _filterCtrl.clear();
                      setState(() => _showInlineSearch = false);
                    },
                  ),
              ],
            ),
          ),

              if (_showInlineSearch)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    controller: _filterCtrl,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Filter koleksi di pustaka...',
                      prefixIcon: Icon(CupertinoIcons.search),
                    ),
                  ),
                ),

              // Underline scrollable tabs
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _mainTabs.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 20),
                  itemBuilder: (context, idx) {
                    final selected = _tabIndex == idx;
                    return GestureDetector(
                      onTap: () => setState(() => _tabIndex = idx),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            _mainTabs[idx],
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? activeTint : sub,
                            ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 2.4,
                            width: selected ? 44 : 0,
                            decoration: BoxDecoration(
                              color: activeTint,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              if (_tabIndex == 2)
                _subChipBar(
                  labels: const ['Disukai', 'Pustaka', 'Diunggah', 'Diunduh'],
                  selectedIndex: _songSubFilter,
                  onSelected: (i) => setState(() => _songSubFilter = i),
                ),
              if (_tabIndex == 4)
                _subChipBar(
                  labels: const ['Disukai', 'Pustaka'],
                  selectedIndex: _artistSubFilter,
                  onSelected: (i) => setState(() => _artistSubFilter = i),
                ),
              if (_tabIndex == 5)
                _subChipBar(
                  labels: const ['Episode', 'Saluran', 'Diunduh'],
                  selectedIndex: _episodeSubFilter,
                  onSelected: (i) => setState(() => _episodeSubFilter = i),
                ),

              // Sort & view bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
                child: Row(
                  children: [
                    PopupMenuButton<String>(
                      initialValue: _sortMode,
                      onSelected: (v) => setState(() => _sortMode = v),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'Tanggal ditambahkan', child: Text('Tanggal ditambahkan')),
                        PopupMenuItem(value: 'Judul', child: Text('Judul')),
                        PopupMenuItem(
                            value: 'Terbanyak diputar', child: Text('Terbanyak diputar')),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.pillOf(context)
                              : Colors.white.withAlpha(140),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isDark
                                ? Colors.white.withAlpha(32)
                                : Colors.black.withAlpha(24),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _sortMode,
                              style: TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w600, color: ink),
                            ),
                            const SizedBox(width: 6),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: ink),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => setState(() => _sortAscending = !_sortAscending),
                              child: Icon(
                                _sortAscending
                                    ? Icons.arrow_upward_rounded
                                    : Icons.arrow_downward_rounded,
                                size: 16,
                                color: ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _showInlineSearch = !_showInlineSearch),
                      icon: Icon(CupertinoIcons.search, size: 22, color: ink),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _gridMode = !_gridMode),
                      icon: Icon(
                        _gridMode
                            ? CupertinoIcons.list_bullet
                            : Icons.grid_view_outlined,
                        size: 22,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _buildTabContent(
                  context,
                  library,
                  sortTracks,
                  T,
                  topSongsCount: topSongsCount,
                  topSongsEnabled: topSongsEnabled,
                ),
              ),
            ],
          ),
    );
  }

  Widget _subChipBar({
    required List<String> labels,
    required int selectedIndex,
    required ValueChanged<int> onSelected,
  }) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          return ChoiceChip(
            label: Text(labels[index]),
            selected: selectedIndex == index,
            onSelected: (_) => onSelected(index),
          );
        },
      ),
    );
  }

  Widget _buildTabContent(
    BuildContext context,
    LibraryState library,
    List<MusicItem> Function(List<MusicItem>) sortTracks,
    AppStrings T, {
    required int topSongsCount,
    required bool topSongsEnabled,
  }) {
    final allCached = <MusicItem>{
      ...library.recentlyPlayed,
      ...library.likedSongs,
      ...library.downloadedTracks,
    }.toList();

    switch (_tabIndex) {
      case 1:
        return _buildPlaylistsBody(context, library);
      case 2:
        final source = switch (_songSubFilter) {
          0 => library.likedSongs,
          1 => allCached,
          2 => const <MusicItem>[],
          _ => library.downloadedTracks,
        };
        return _buildTrackCollectionView(context, sortTracks(source));
      case 3:
        return _buildMediaList(
          context,
          library.savedAlbums,
          emptyMessage: 'Belum ada album tersimpan',
        );
      case 4:
        return _buildMediaList(
          context,
          library.followedArtists,
          emptyMessage: 'Belum ada artis diikuti',
        );
      case 5:
      case 6:
        return Center(
          child: Text(
            _tabIndex == 5 ? 'Belum ada episode tersimpan' : 'Belum ada saluran diikuti',
            style: TextStyle(color: AppColors.subOf(context)),
          ),
        );
      case 7:
        return _buildTrackCollectionView(
          context,
          sortTracks(library.downloadedTracks),
          emptyText: 'Belum ada lagu yang diunduh',
        );
      case 8:
        return _buildLocalAudioBody(context, sortTracks);
      default: // 0: Semua (matches Screenshot 3 Pustaka)
        final monthlyTracks = library.top50Tracks.take(topSongsCount).toList();
        final weeklyTracks = library.recentlyPlayed.take(20).toList();

        return ListView(
          cacheExtent: 560,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 170),
          children: [
            Text(
              T.collections,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            _collectionRow(
              context,
              icon: CupertinoIcons.heart_fill,
              title: T.likedSongs,
              onTap: () => _openTracksSheet(context, T.likedSongs, library.likedSongs),
            ),
            _collectionRow(
              context,
              icon: Icons.cloud_off_outlined,
              title: T.downloaded,
              onTap: () => _openTracksSheet(context, T.downloaded, library.downloadedTracks),
            ),
            _collectionRow(
              context,
              icon: Icons.cloud_done_outlined,
              title: T.cached,
              onTap: () => _openTracksSheet(context, T.cached, allCached),
            ),
            _collectionRow(
              context,
              icon: Icons.storage_outlined,
              title: T.isIndonesian ? 'Di ponsel' : 'On device',
              onTap: () {
                setState(() => _tabIndex = 8);
                ref.read(localMusicProvider.notifier).scan(requestPermissionIfNeeded: true);
              },
            ),
            if (topSongsEnabled)
              _collectionRow(
                context,
                icon: Icons.trending_up_rounded,
                title: T.isIndonesian ? 'Top $topSongsCount kamu' : 'My Top $topSongsCount',
                onTap: () => _openTracksSheet(
                  context,
                  T.isIndonesian ? 'Top $topSongsCount kamu' : 'My Top $topSongsCount',
                  library.top50Tracks.take(topSongsCount).toList(),
                ),
              ),
            _collectionRow(
              context,
              icon: Icons.file_upload_outlined,
              title: T.uploaded,
              onTap: () => _openTracksSheet(context, T.uploaded, const []),
            ),
            const SizedBox(height: 22),

            // Side-by-side large square mix cards: Terpopuler Bulanan & Terpopuler Mingguan
            Row(
              children: [
                Expanded(
                  child: _autoMixGridCard(
                    context,
                    title: 'Terpopuler Bulanan',
                    tracks: monthlyTracks,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _autoMixGridCard(
                    context,
                    title: 'Terpopuler Mingguan',
                    tracks: weeklyTracks,
                  ),
                ),
              ],
            ),

            if (library.playlists.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                'Playlist Kamu',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (_gridMode)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: library.playlists.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.85,
                  ),
                  itemBuilder: (_, i) => _playlistGridCard(context, library.playlists[i]),
                )
              else
                ...library.playlists.map((pl) => _playlistListTile(context, pl)),
            ],
            if (library.savedPlaylists.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Playlist Tersimpan',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              ...library.savedPlaylists.map(
                (pl) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: ArtworkImage(
                      url: pl.bestThumbUrl(size: 160), size: 50, radius: 10),
                  title: Text(pl.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(pl.subtitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => PlaylistScreen(playlistId: pl.id)),
                  ),
                ),
              ),
            ],
          ],
        );
    }
  }

  Widget _autoMixGridCard(
    BuildContext context, {
    required String title,
    required List<MusicItem> tracks,
  }) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    return LiquidGlassTap(
      onTap: () => _openTracksSheet(context, title, tracks),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.0,
            child: LiquidGlassCard(
              radius: 18,
              child: tracks.isEmpty
                  ? Center(
                      child: Icon(
                        Icons.format_list_bulleted_rounded,
                        size: 54,
                        color: sub.withAlpha(180),
                      ),
                    )
                  : tracks.length >= 4
                      ? GridView.count(
                          crossAxisCount: 2,
                          physics: const NeverScrollableScrollPhysics(),
                          children: tracks
                              .take(4)
                              .map(
                                (t) => ArtworkImage(
                                  url: t.bestThumbUrl(size: 200),
                                  size: 90,
                                  radius: 0,
                                ),
                              )
                              .toList(),
                        )
                      : ArtworkImage(
                          url: tracks.first.bestThumbUrl(size: 360),
                          size: 180,
                          radius: 0,
                        ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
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
            '${tracks.length} lagu',
            style: TextStyle(fontSize: 13, color: sub),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaylistsBody(BuildContext context, LibraryState library) {
    final playlists = library.playlists;
    if (playlists.isEmpty && library.savedPlaylists.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.queue_music_rounded, size: 48, color: AppColors.subOf(context)),
              const SizedBox(height: 10),
              Text(
                'Belum ada playlist',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Ketuk tombol + untuk membuat playlist baru.',
                style: TextStyle(color: AppColors.subOf(context)),
              ),
            ],
          ),
        ),
      );
    }

    if (_gridMode) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 170),
        itemCount: playlists.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 14,
          childAspectRatio: 0.84,
        ),
        itemBuilder: (_, i) => _playlistGridCard(context, playlists[i]),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 170),
      children: [
        ...playlists.map((pl) => _playlistListTile(context, pl)),
        ...library.savedPlaylists.map(
          (pl) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: ArtworkImage(url: pl.bestThumbUrl(size: 160), size: 50, radius: 10),
            title: Text(pl.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(pl.subtitle),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) => PlaylistScreen(playlistId: pl.id)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTrackCollectionView(
    BuildContext context,
    List<MusicItem> tracks, {
    String emptyText = 'Belum ada lagu di koleksi ini',
  }) {
    if (tracks.isEmpty) {
      return Center(
        child: Text(emptyText, style: TextStyle(color: AppColors.subOf(context))),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 170),
      itemCount: tracks.length,
      itemBuilder: (_, i) => TrackTile(track: tracks[i], queue: tracks),
    );
  }

  Widget _buildLocalAudioBody(
    BuildContext context,
    List<MusicItem> Function(List<MusicItem>) sortTracks,
  ) {
    final local = ref.watch(localMusicProvider);
    final notifier = ref.read(localMusicProvider.notifier);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final filtered = sortTracks(local.filteredTracks);

    const filters = <(String key, String label)>[
      ('all', 'Semua'),
      ('lossless', 'Lossless'),
      ('hires', 'Hi-Res'),
      ('mp3', 'MP3'),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: filters.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final f = filters[i];
                      return ChoiceChip(
                        label: Text(f.$2),
                        selected: local.filterCodec == f.$1,
                        onSelected: (_) => notifier.setFilterCodec(f.$1),
                      );
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Pindai ulang file lokal',
                onPressed: local.loading
                    ? null
                    : () => notifier.scan(requestPermissionIfNeeded: true),
                icon: local.loading
                    ? const CupertinoActivityIndicator(radius: 9)
                    : Icon(CupertinoIcons.refresh, size: 19, color: ink),
              ),
            ],
          ),
        ),
        if (local.permissionDenied)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const IosSquircleBadge(
                      icon: CupertinoIcons.folder_fill,
                      color: AppColors.iosTeal,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Izinkan Akses Audio Perangkat',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Putar file MP3, FLAC, ALAC & WAV Hi-Res yang tersimpan langsung di HP-mu.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: sub),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => notifier.scan(requestPermissionIfNeeded: true),
                      icon: const Icon(CupertinoIcons.music_note_list, size: 18),
                      label: const Text('Izinkan & Pindai Audio'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else if (local.loading && local.tracks.isEmpty)
          const Expanded(
            child: Center(child: CupertinoActivityIndicator(radius: 14)),
          )
        else if (filtered.isEmpty)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      local.hasScanned
                          ? 'Tidak ada file audio lokal yang cocok.'
                          : 'Ketuk Pindai untuk mendeteksi musik di HP.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: sub),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => notifier.scan(requestPermissionIfNeeded: true),
                      icon: const Icon(CupertinoIcons.refresh, size: 17),
                      label: const Text('Pindai File Lokal'),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 170),
              itemCount: filtered.length,
              itemBuilder: (_, i) => TrackTile(track: filtered[i], queue: filtered),
            ),
          ),
      ],
    );
  }

  Widget _buildMediaList(
    BuildContext context,
    List<MusicItem> items, {
    required String emptyMessage,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Text(emptyMessage, style: TextStyle(color: AppColors.subOf(context))),
      );
    }
    if (_gridMode) {
      return GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 170),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 16,
          childAspectRatio: 0.78,
        ),
        itemBuilder: (_, i) => MediaCard(item: items[i], width: 160),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 170),
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          leading: ArtworkImage(
            url: item.bestThumbUrl(size: 160),
            size: 52,
            radius: 10,
            isCircle: item.type == 'artist',
          ),
          title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle:
              Text(item.artistDisplay, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () {
            if (item.type == 'artist') {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => ArtistScreen(artistId: item.id)),
              );
            } else {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                    builder: (_) => AlbumScreen(albumId: item.id)),
              );
            }
          },
        );
      },
    );
  }

  Widget _collectionRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Icon(icon, size: 22, color: ink),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: 16.5,
                  color: ink,
                ),
              ),
            ),
            Icon(CupertinoIcons.chevron_forward, color: sub.withAlpha(180), size: 17),
          ],
        ),
      ),
    );
  }

  Widget _playlistArtworkThumb(BuildContext context, UserPlaylist pl, {required double size, required double radius}) {
    if (pl.tracks.length >= 4) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size,
          height: size,
          child: GridView.count(
            crossAxisCount: 2,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: pl.tracks
                .take(4)
                .map(
                  (t) => ArtworkImage(
                    url: t.bestThumbUrl(size: 180),
                    size: size / 2,
                    radius: 0,
                  ),
                )
                .toList(),
          ),
        ),
      );
    }
    return ArtworkImage(
      url: pl.tracks.isNotEmpty ? pl.tracks.first.bestThumbUrl(size: 260) : null,
      size: size,
      radius: radius,
    );
  }

  Widget _playlistListTile(BuildContext context, UserPlaylist pl) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      leading: _playlistArtworkThumb(context, pl, size: 50, radius: 10),
      title: Text(
        pl.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w700, color: ink),
      ),
      subtitle:
          Text('Playlist · ${pl.tracks.length} lagu', style: TextStyle(color: sub)),
      trailing: Icon(Icons.chevron_right_rounded, color: sub),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
            builder: (_) => LocalPlaylistScreen(playlistId: pl.id)),
      ),
    );
  }

  Widget _playlistGridCard(BuildContext context, UserPlaylist pl) {
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    return LiquidGlassTap(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
            builder: (_) => LocalPlaylistScreen(playlistId: pl.id)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) => _playlistArtworkThumb(
                context,
                pl,
                size: c.maxWidth,
                radius: 14,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            pl.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700, color: ink),
          ),
          Text(
            '${pl.tracks.length} lagu',
            style: TextStyle(fontSize: 12, color: sub),
          ),
        ],
      ),
    );
  }

  void _openTracksSheet(BuildContext context, String title, List<MusicItem> tracks) {
    final ink = AppColors.inkOf(context);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style:
                        TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink),
                  ),
                ),
                if (tracks.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ref.read(playerProvider.notifier).playTrack(
                            tracks.first,
                            queue: tracks,
                            contextName: title,
                          );
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Putar'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (tracks.isEmpty)
            const Padding(
              padding: EdgeInsets.all(36),
              child: Text('Belum ada lagu di koleksi ini.'),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 18),
                itemCount: tracks.length,
                itemBuilder: (_, i) => TrackTile(track: tracks[i], queue: tracks),
              ),
            ),
        ],
      ),
    );
  }

  void _showCreatePlaylistDialog(BuildContext context, WidgetRef ref) =>
      showCreatePlaylistDialog(context, ref);

  static void showCreatePlaylistDialog(BuildContext context, WidgetRef ref) {
    final lib = ref.read(libraryProvider);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);

    showLiquidGlassSheet<void>(
      context: context,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tambah ke Pustaka',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: AppColors.pillOf(sheetCtx),
                child: Icon(Icons.playlist_add_rounded, color: ink),
              ),
              title: Text('Buat Playlist Kosong',
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
              subtitle: Text('Beri nama lalu tambahkan lagu pilihanmu',
                  style: TextStyle(color: sub, fontSize: 12.5)),
              onTap: () {
                Navigator.pop(sheetCtx);
                _showPlainNameDialog(context, ref);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(0xFF1DB954).withAlpha(28),
                child: const Icon(CupertinoIcons.link, color: Color(0xFF1DB954)),
              ),
              title: Text('Impor dari Spotify / Apple Music',
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
              subtitle: Text('Tempel tautan playlist atau album',
                  style: TextStyle(color: sub, fontSize: 12.5)),
              onTap: () {
                Navigator.pop(sheetCtx);
                showSpotifyAppleLinkImportDialog(context, ref);
              },
            ),
            const Divider(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Smart Mix Otomatis',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: sub,
                ),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: AppColors.horizonBlue.withAlpha(35),
                child: const Icon(Icons.trending_up_rounded, color: AppColors.horizonBlue),
              ),
              title: Text('Smart Mix: Top 25 Terbanyak Diputar',
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
              subtitle: Text('${lib.top50Tracks.take(25).length} lagu paling sering kamu dengar',
                  style: TextStyle(color: sub, fontSize: 12.5)),
              onTap: () async {
                Navigator.pop(sheetCtx);
                await _generateSmartMixPlaylist(
                  context,
                  ref,
                  title: 'Top 25 Mix',
                  tracks: lib.top50Tracks.take(25).toList(),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFE11D48).withAlpha(30),
                child: const Icon(Icons.favorite_rounded, color: Color(0xFFE11D48)),
              ),
              title: Text('Smart Mix: Favorit Acak',
                  style: TextStyle(fontWeight: FontWeight.w700, color: ink)),
              subtitle: Text('${lib.likedSongs.length} lagu disukai diacak rapi',
                  style: TextStyle(color: sub, fontSize: 12.5)),
              onTap: () async {
                Navigator.pop(sheetCtx);
                final shuffled = List<MusicItem>.from(lib.likedSongs)..shuffle();
                await _generateSmartMixPlaylist(
                  context,
                  ref,
                  title: 'Favorit Mix',
                  tracks: shuffled.take(30).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static void _showPlainNameDialog(BuildContext context, WidgetRef ref) {
    final ctrl = TextEditingController();
    showArchysGlassDialog<void>(
      context: context,
      title: const Text('Buat playlist'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Masukkan nama playlist'),
      ),
      actionsBuilder: (ctx) => [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () async {
            final name = ctrl.text.trim();
            if (name.isEmpty) return;
            await ref.read(libraryProvider.notifier).createPlaylist(name);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('Buat'),
        ),
      ],
    ).whenComplete(ctrl.dispose);
  }

  static Future<void> _generateSmartMixPlaylist(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required List<MusicItem> tracks,
  }) async {
    if (tracks.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Putar atau sukai beberapa lagu dulu untuk membuat Smart Mix.')),
        );
      }
      return;
    }
    final notifier = ref.read(libraryProvider.notifier);
    final pl = await notifier.createPlaylist(title, initialTracks: tracks);
    if (pl != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Smart Mix "$title" (${pl.tracks.length} lagu) berhasil dibuat')),
      );
    }
  }
}

Future<void> showCreatePlaylistDialog(BuildContext context, WidgetRef ref) async {
  _LibraryScreenState.showCreatePlaylistDialog(context, ref);
}
