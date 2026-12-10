import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../models/music_models.dart';
import '../../state/library_provider.dart';
import '../../state/player_provider.dart';
import '../../state/settings_provider.dart';
import '../widgets/artwork_image.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/media_card.dart';
import '../widgets/track_tile.dart';
import 'detail_screens.dart';
import 'main_shell.dart';
import 'you_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  final PageController _speedDialPageCtrl = PageController();
  final PageController _quickPicksPageCtrl = PageController(viewportFraction: 0.90);

  List<MusicSection> _sections = const [];
  List<MusicMood> _moods = const [];
  String? _selectedMoodName;
  bool _loading = true;
  bool _loadingMood = false;
  String? _error;
  int _speedDialPage = 0;
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    final hasCache = _restoreCachedHome();
    if (hasCache) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _publishPlayablePool();
      });
    }
    unawaited(_loadData(silent: hasCache));
  }

  void _publishPlayablePool() {
    ref.read(homePlayablePoolProvider.notifier).state = _collectAllPlayable();
  }

  bool _restoreCachedHome() {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final rawSec = prefs.getString('cached_home_sections_v2');
      final rawMoods = prefs.getString('cached_home_moods_v2');
      if (rawSec == null || rawSec.isEmpty) return false;
      final decodedSec = jsonDecode(rawSec);
      if (decodedSec is! List) return false;
      final secs = decodedSec
          .whereType<Map>()
          .map((m) => MusicSection.fromJson(Map<String, dynamic>.from(m)))
          .where((s) => s.items.isNotEmpty)
          .toList();
      if (secs.isEmpty) return false;
      var moods = const <MusicMood>[];
      if (rawMoods != null && rawMoods.isNotEmpty) {
        final decodedMoods = jsonDecode(rawMoods);
        if (decodedMoods is List) {
          moods = decodedMoods
              .whereType<Map>()
              .map((m) => MusicMood.fromJson(Map<String, dynamic>.from(m)))
              .where((m) => m.name.isNotEmpty)
              .toList();
        }
      }
      _sections = secs;
      _moods = moods;
      _loading = false;
      return true;
    } catch (_) {
      return false;
    }
  }

  void _saveCachedHome(List<MusicSection> secs, List<MusicMood> moods) {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      if (secs.isNotEmpty) {
        prefs.setString(
          'cached_home_sections_v2',
          jsonEncode(secs.take(12).map((s) => s.toJson()).toList()),
        );
      }
      if (moods.isNotEmpty) {
        prefs.setString(
          'cached_home_moods_v2',
          jsonEncode(moods.take(24).map((m) => m.toJson()).toList()),
        );
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _scrollOffset.dispose();
    _speedDialPageCtrl.dispose();
    _quickPicksPageCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent || _sections.isEmpty) {
      setState(() {
        _loading = true;
        _error = null;
        _selectedMoodName = null;
      });
    } else {
      setState(() {
        _error = null;
        _selectedMoodName = null;
      });
    }

    final api = ref.read(apiClientProvider);
    try {
      final results = await Future.wait<dynamic>([
        api.getHome(),
        api.getMoods().catchError((_) => const <MusicMood>[]),
      ]);
      if (!mounted) return;
      final secs = results[0] as List<MusicSection>;
      final moods = results[1] as List<MusicMood>;
      setState(() {
        if (secs.isNotEmpty) _sections = secs;
        if (moods.isNotEmpty) _moods = moods;
        _loading = false;
      });
      _publishPlayablePool();
      _saveCachedHome(secs, moods);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        if (_sections.isEmpty) _error = err.toString();
        _loading = false;
      });
    }
  }

  Future<void> _selectMood(MusicMood? mood) async {
    if (mood == null || mood.name == _selectedMoodName) {
      await _loadData();
      return;
    }
    setState(() {
      _selectedMoodName = mood.name;
      _loadingMood = true;
    });
    try {
      final secs = await ref.read(apiClientProvider).getMoodPlaylists(mood.browseId, mood.params);
      if (!mounted) return;
      setState(() {
        if (secs.isNotEmpty) _sections = secs;
        _loadingMood = false;
      });
      _publishPlayablePool();
    } catch (_) {
      if (mounted) {
        setState(() => _loadingMood = false);
      }
    }
  }

  bool _isAllowedHomeItem(MusicItem item, AppSettingsState settings) {
    if (settings.hideExplicitContent && item.isExplicitContent) return false;
    if (settings.hideMusicVideos && item.type == 'video') return false;
    if (settings.hideYouTubeShorts &&
        (item.title.toLowerCase().contains('#shorts') ||
            item.subtitle.toLowerCase().contains('shorts'))) {
      return false;
    }
    return true;
  }

  List<MusicItem> _collectAllPlayable() {
    final settings = ref.read(settingsProvider);
    final seen = <String>{};
    final out = <MusicItem>[];
    bool allowed(MusicItem item) {
      if (!item.isPlayable || item.id.isEmpty) return false;
      return _isAllowedHomeItem(item, settings);
    }

    for (final s in _sections) {
      for (final item in s.items) {
        if (allowed(item) && seen.add(item.id)) {
          out.add(item);
        }
      }
    }
    for (final r in ref.read(libraryProvider).recentlyPlayed) {
      if (allowed(r) && seen.add(r.id)) out.add(r);
    }
    return out;
  }

  void _openItem(MusicItem item, List<MusicItem> queue, String contextLabel) {
    HapticFeedback.selectionClick();
    if (item.type == 'artist') {
      if (item.id.startsWith('UC') || item.id.startsWith('MPRE')) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => ArtistScreen(artistId: item.id)),
        );
      } else {
        final artistName = item.title.toLowerCase();
        final matching = _collectAllPlayable()
            .where((t) => t.artistDisplay.toLowerCase().contains(artistName))
            .toList();
        if (matching.isNotEmpty) {
          _showSectionBrowseSheet(context, item.title, matching);
        } else {
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => ArtistScreen(artistId: item.id)),
          );
        }
      }
    } else if (item.type == 'album' || item.type == 'single' || item.type == 'ep') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => AlbumScreen(albumId: item.id)),
      );
    } else if (item.type == 'playlist') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PlaylistScreen(playlistId: item.id)),
      );
    } else {
      ref.read(playerProvider.notifier).playTrack(
            item,
            queue: queue.where((e) => e.isPlayable).toList(),
            contextName: contextLabel,
          );
    }
  }

  List<MusicItem> _collectContinueArtists(
    LibraryState library,
    List<MusicItem> allTracks,
  ) {
    final seenNames = <String>{};
    final out = <MusicItem>[];

    void tryAddArtist({
      required String id,
      required String name,
      required List<MusicThumbnail> thumbs,
    }) {
      final cleanName = name.trim();
      if (cleanName.isEmpty ||
          cleanName.toLowerCase() == 'unknown artist' ||
          !seenNames.add(cleanName.toLowerCase())) {
        return;
      }
      out.add(
        MusicItem(
          id: id,
          title: cleanName,
          type: 'artist',
          thumbnails: thumbs,
        ),
      );
    }

    for (final a in library.followedArtists) {
      tryAddArtist(id: a.id, name: a.title, thumbs: a.thumbnails);
    }
    for (final sec in _sections) {
      for (final item in sec.items) {
        if (item.type == 'artist') {
          tryAddArtist(id: item.id, name: item.title, thumbs: item.thumbnails);
        }
      }
    }
    for (final t in [...library.recentlyPlayed, ...library.likedSongs, ...allTracks]) {
      if (t.artists.isNotEmpty) {
        final primary = t.artists.first;
        tryAddArtist(
          id: primary.id ?? t.id,
          name: primary.name,
          thumbs: t.thumbnails,
        );
      } else if (t.artistDisplay.isNotEmpty) {
        tryAddArtist(
          id: t.id,
          name: t.artistDisplay,
          thumbs: t.thumbnails,
        );
      }
      if (out.length >= 10) break;
    }
    return out;
  }

  Widget _buildCircularPlayAction({
    required Color ink,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return LiquidGlassTap(
      onTap: onTap,
      pressedScale: 0.90,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(10),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            CupertinoIcons.play_fill,
            color: ink,
            size: 15,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = ref.watch(
      settingsProvider.select((s) => s.appLanguage),
    );
    final showStreakOnHome = ref.watch(
      settingsProvider.select((s) => s.showStreakOnHome),
    );
    final library = ref.watch(libraryProvider);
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
    ref.listen<(int, int)>(tabReselectSignalProvider, (_, next) {
      if (next.$1 == 0 && _scrollCtrl.hasClients && _scrollCtrl.offset > 8) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
        );
      }
    });

    final T = AppStrings.of(appLanguage);
    final greeting = T.greeting(DateTime.now().hour);
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final pill = AppColors.pillOf(context);
    final topPad = MediaQuery.of(context).padding.top;

    final currentSettings = ref.watch(
      settingsProvider.select(
        (s) => (
          s.hideExplicitContent,
          s.hideMusicVideos,
          s.hideYouTubeShorts,
        ),
      ),
    );
    final fullSettings = ref.read(settingsProvider);
    final allTracks = _collectAllPlayable();

    // Quick-Resume 2-col compact cards directly below greeting (up to 4 cards)
    final compactResumeItems = <MusicItem>[];
    final resumeSeen = <String>{};
    for (final item in [
      ...library.recentlyPlayed,
      ...library.likedSongs,
      ...allTracks,
    ]) {
      if (item.id.isNotEmpty &&
          _isAllowedHomeItem(item, fullSettings) &&
          resumeSeen.add(item.id)) {
        compactResumeItems.add(item);
      }
      if (compactResumeItems.length >= 4) break;
    }

    // Lanjutkan circular artist rail
    final continueArtists = _collectContinueArtists(library, allTracks);

    // Speed Dial 3x3 (up to 27 items -> 3 pages)
    final speedDialPool = <MusicItem>[];
    final seenIds = <String>{};
    for (final p in [
      ...library.pinnedSpeedDialItems,
      ...library.recentlyPlayed,
      ...library.likedSongs,
      for (final s in _sections) ...s.items,
    ]) {
      if (p.id.isNotEmpty &&
          _isAllowedHomeItem(p, fullSettings) &&
          seenIds.add(p.id)) {
        speedDialPool.add(p);
      }
      if (speedDialPool.length >= 27) break;
    }

    // Pilihan untuk kamu (3-row vertical paged track columns)
    final quickPickTracks = allTracks.take(24).toList();

    // "Mirip dengan [Artis / Lagu]" spotlight rails
    final MusicItem? similarArtistSeed =
        continueArtists.isNotEmpty ? continueArtists.first : null;
    final List<MusicItem> similarArtistItems = similarArtistSeed == null
        ? const []
        : [
            ...allTracks.where(
              (t) => t.artistDisplay
                  .toLowerCase()
                  .contains(similarArtistSeed.title.toLowerCase()),
            ),
            ...allTracks.where(
              (t) => !t.artistDisplay
                  .toLowerCase()
                  .contains(similarArtistSeed.title.toLowerCase()),
            ),
          ].take(10).toList();

    final MusicItem? similarTrackSeed = compactResumeItems.isNotEmpty
        ? compactResumeItems.first
        : (allTracks.isNotEmpty ? allTracks.first : null);
    final List<MusicItem> similarTrackItems = similarTrackSeed == null
        ? const []
        : allTracks
            .where((t) => t.id != similarTrackSeed.id)
            .take(10)
            .toList();

    // New releases / editorial sections extracted cleanly
    final newReleaseItems = _sections
        .where((s) =>
            s.title.toLowerCase().contains('rilis') ||
            s.title.toLowerCase().contains('release') ||
            s.title.toLowerCase().contains('baru'))
        .expand((s) => s.items)
        .where((item) => _isAllowedHomeItem(item, fullSettings))
        .toList();
    // Silence unused-variable lint while keeping reactive watch tuple active
    assert(currentSettings.$1 == fullSettings.hideExplicitContent || true);

    final usedIndices = <int>{};
    for (var i = 0; i < _sections.length; i++) {
      final low = _sections[i].title.toLowerCase();
      if (low.contains('rilis') || low.contains('release') || low.contains('baru')) {
        usedIndices.add(i);
      }
    }

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical) {
              _scrollOffset.value = n.metrics.pixels;
            }
            return false;
          },
          child: RefreshIndicator(
            color: ink,
            onRefresh: _loadData,
            child: ListView(
              controller: _scrollCtrl,
              cacheExtent: 720,
              padding: EdgeInsets.fromLTRB(
                0,
                topPad + 14 + islandClearance,
                0,
                MediaQuery.of(context).padding.bottom + 210,
              ),
              children: [
                // Clean full-width Greeting header (Image 7)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Text(
                    greeting,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),

                if (_loading)
                  _buildLoadingSkeleton(context)
                else if (_error != null && _sections.isEmpty)
                  _buildErrorState(context)
                else ...[
                  if (_loadingMood)
                    const LinearProgressIndicator(minHeight: 2),

                  // 1. 2-col Compact Quick-Resume Grid right below Greeting (Image 7)
                  if (compactResumeItems.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: compactResumeItems.length,
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          mainAxisExtent: 56,
                        ),
                        itemBuilder: (context, idx) {
                          final item = compactResumeItems[idx];
                          return _CompactResumeTile(
                            item: item,
                            onTap: () => _openItem(item, compactResumeItems, T.navHome),
                            onLongPress: () {
                              if (item.isPlayable) {
                                showTrackOptionsSheet(context, ref, item);
                              }
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 2. Percikan Streak Banner directly below Quick-Resume (Image 7)
                  if (showStreakOnHome) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: PercikanBannerCard(
                        streakDays: library.currentStreak,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const StatsRecapScreen(),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // 3. Mood filter chips directly below Percikan (Image 7)
                  SizedBox(
                    height: 38,
                    child: _loading && _moods.isEmpty
                        ? ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: 5,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, i) => _shimmerBox(
                              context,
                              width: 78 + (i % 3) * 20,
                              height: 36,
                              radius: 999,
                            ),
                          )
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _moods.length.clamp(0, 12),
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final mood = _moods[index];
                              final selected = _selectedMoodName == mood.name;
                              return LiquidGlassTap(
                                onTap: () => _selectMood(mood),
                                pressedScale: 0.94,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 15,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? ink
                                        : (isDark
                                            ? pill
                                            : Colors.black.withAlpha(11)),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Center(
                                    child: Text(
                                      mood.name,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: selected
                                            ? (isDark ? Colors.black : Colors.white)
                                            : ink,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 22),

                  // 4. LANJUTKAN — Horizontal Circular Artists Rail (Image 7 & 11)
                  if (continueArtists.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        'Lanjutkan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    SizedBox(
                      height: 176,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: continueArtists.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (context, i) {
                          final artist = continueArtists[i];
                          return LiquidGlassTap(
                            onTap: () => _openItem(artist, allTracks, 'Lanjutkan'),
                            child: SizedBox(
                              width: 138,
                              child: Column(
                                children: [
                                  ArtworkImage(
                                    url: artist.bestThumbUrl(size: 360),
                                    size: 138,
                                    isCircle: true,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    artist.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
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
                    const SizedBox(height: 22),
                  ],

                  // 5. PILIHAN UNTUK KAMU (3-row paged track columns + circular Play button — Image 11)
                  if (quickPickTracks.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Pilihan untuk kamu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildCircularPlayAction(
                            ink: ink,
                            isDark: isDark,
                            onTap: () {
                              ref.read(playerProvider.notifier).playTrack(
                                    quickPickTracks.first,
                                    queue: quickPickTracks,
                                    contextName: 'Pilihan untuk kamu',
                                  );
                            },
                          ),
                        ],
                      ),
                    ),
                    RepaintBoundary(
                      child: _buildQuickPicksPager(
                        context,
                        quickPickTracks,
                        'Pilihan untuk kamu',
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 6. ANDALAN KAMU (3x3 Speed Dial Grid + pagination dots — Image 11 & 9)
                  if (speedDialPool.isNotEmpty) ...[
                    InkWell(
                      onTap: () => _showSectionBrowseSheet(
                        context,
                        T.speedDial,
                        speedDialPool,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Text(
                          T.speedDial,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: _buildSpeedDialPager(context, speedDialPool),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 7. MIRIP DENGAN [Artist] > (Image 9)
                  if (similarArtistSeed != null && similarArtistItems.isNotEmpty) ...[
                    _buildSimilarHeader(
                      context: context,
                      seed: similarArtistSeed,
                      isArtist: true,
                      ink: ink,
                      sub: sub,
                      onTap: () => _openItem(
                        similarArtistSeed,
                        similarArtistItems,
                        'Mirip dengan ${similarArtistSeed.title}',
                      ),
                    ),
                    SizedBox(
                      height: 204,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: similarArtistItems.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (context, i) => MediaCard(
                          item: similarArtistItems[i],
                          contextQueue: similarArtistItems,
                          width: 148,
                          showPlayOverlay: true,
                          contextLabel: 'Mirip dengan ${similarArtistSeed.title}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 8. MIRIP DENGAN [Track] > (Image 10)
                  if (similarTrackSeed != null && similarTrackItems.isNotEmpty) ...[
                    _buildSimilarHeader(
                      context: context,
                      seed: similarTrackSeed,
                      isArtist: false,
                      ink: ink,
                      sub: sub,
                      onTap: () => _openItem(
                        similarTrackSeed,
                        similarTrackItems,
                        'Mirip dengan ${similarTrackSeed.title}',
                      ),
                    ),
                    SizedBox(
                      height: 204,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: similarTrackItems.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (context, i) => MediaCard(
                          item: similarTrackItems[i],
                          contextQueue: similarTrackItems,
                          width: 148,
                          showPlayOverlay: true,
                          contextLabel: 'Mirip dengan ${similarTrackSeed.title}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 9. API FEED SECTIONS (with Cover & Remix paged rails, community cards, & eyebrows)
                  ..._sections.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final sec = entry.value;
                    final secItems = sec.items
                        .where((e) => _isAllowedHomeItem(e, fullSettings))
                        .toList();
                    if (secItems.isEmpty || usedIndices.contains(idx)) {
                      return const SizedBox.shrink();
                    }

                    final lowTitle = sec.title.toLowerCase();
                    final allPlayableSec = secItems.where((e) => e.isPlayable).toList();
                    final isTrackColumnSection =
                        (lowTitle.contains('cover') ||
                            lowTitle.contains('remix') ||
                            lowTitle.contains('pilihan') ||
                            idx.isOdd) &&
                        allPlayableSec.length >= 3 &&
                        !lowTitle.contains('pendengar') &&
                        !lowTitle.contains('komunitas');

                    if (isTrackColumnSection) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _showSectionBrowseSheet(
                                        context,
                                        sec.title,
                                        allPlayableSec,
                                      ),
                                      child: Text(
                                        sec.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context).textTheme.headlineMedium,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _buildCircularPlayAction(
                                    ink: ink,
                                    isDark: isDark,
                                    onTap: () => ref.read(playerProvider.notifier).playTrack(
                                          allPlayableSec.first,
                                          queue: allPlayableSec,
                                          contextName: sec.title,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            _buildQuickPicksPager(context, allPlayableSec, sec.title),
                          ],
                        ),
                      );
                    }

                    final eyebrow = _eyebrowForSection(sec.title, idx);
                    final isListenerOrCommunity =
                        lowTitle.contains('pendengar') ||
                        lowTitle.contains('komunitas') ||
                        lowTitle.contains('community');

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => _showSectionBrowseSheet(
                              context,
                              sec.title,
                              sec.items,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (eyebrow != null)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: Text(
                                        eyebrow,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                          color: sub,
                                        ),
                                      ),
                                    ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          sec.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context).textTheme.headlineMedium,
                                        ),
                                      ),
                                      if (!isListenerOrCommunity)
                                        Icon(
                                          CupertinoIcons.chevron_forward,
                                          color: sub,
                                          size: 20,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          RepaintBoundary(
                            child: SizedBox(
                              height: 206,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                cacheExtent: 320,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: secItems.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 14),
                                itemBuilder: (context, itemIdx) {
                                  final item = secItems[itemIdx];
                                  return MediaCard(
                                    item: item,
                                    contextQueue: allPlayableSec,
                                    width: 148,
                                    showPlayOverlay: isListenerOrCommunity,
                                    contextLabel: sec.title,
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // 10. RILIS BARU > (Image 3)
                  if (newReleaseItems.isNotEmpty) ...[
                    InkWell(
                      onTap: () => _showSectionBrowseSheet(
                        context,
                        T.newReleases,
                        newReleaseItems,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                T.newReleases,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.headlineMedium,
                              ),
                            ),
                            Icon(CupertinoIcons.chevron_forward, color: sub, size: 20),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 206,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: newReleaseItems.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 14),
                        itemBuilder: (context, i) => MediaCard(
                          item: newReleaseItems[i],
                          contextQueue: newReleaseItems.where((e) => e.isPlayable).toList(),
                          width: 148,
                          showPlayOverlay: true,
                          contextLabel: T.newReleases,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // 11. MOOD DAN GENRE > (3-row horizontal scrollable pill-cards — Image 3)
                  if (_moods.isNotEmpty) ...[
                    InkWell(
                      onTap: () => _showAllMoodsSheet(context),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Mood dan genre',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.headlineMedium,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(CupertinoIcons.chevron_forward, color: sub, size: 20),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 174,
                      child: GridView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _moods.length.clamp(0, 18),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.31,
                        ),
                        itemBuilder: (context, index) {
                          final mood = _moods[index];
                          return LiquidGlassTap(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => MoodPlaylistsScreen(mood: mood),
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : const Color(0xFFF3F4F6),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.borderOf(context),
                                  width: 0.65,
                                ),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                mood.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ink,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),

        // Soft-fade translucent sticky "Beranda" top header on scroll (Images 3-11)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _scrollOffset,
            builder: (context, offset, child) {
              final stickyOpacity = ((offset - 16) / 30).clamp(0.0, 1.0);
              if (stickyOpacity <= 0.02) return const SizedBox.shrink();
              return IgnorePointer(
                ignoring: stickyOpacity < 0.2,
                child: stickyOpacity >= 0.98
                    ? child
                    : Opacity(
                        opacity: stickyOpacity,
                        child: child,
                      ),
              );
            },
            child: LiquidGlassTopEdgeBar(
              softFadeMask: true,
              showBorder: false,
              padding: EdgeInsets.fromLTRB(
                16,
                topPad + (islandShown ? 44 : 10),
                16,
                16,
              ),
              child: Text(
                T.navHome,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.65,
                  color: ink,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String? _eyebrowForSection(String title, int idx) {
    final low = title.toLowerCase();
    if (low.contains('hujan') && low.contains('perasaan')) {
      return 'TEMAN NYAMAN-MU UNTUK MUSIM HUJAN INI';
    }
    if (low.contains('mendung') || low.contains('kesedihan')) {
      return 'LAGU-LAGU UNTUK HARI YANG MENDUNG';
    }
    if (low.contains('sepanjang masa') || low.contains('terbaik')) {
      return 'LAGU TERBAIK SEPANJANG MASA.';
    }
    if (idx == 4) return 'PILIHAN KHUSUS UNTUK KAMU';
    return null;
  }

  Widget _buildSimilarHeader({
    required BuildContext context,
    required MusicItem seed,
    required bool isArtist,
    required Color ink,
    required Color sub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Row(
          children: [
            ArtworkImage(
              url: seed.bestThumbUrl(size: 160),
              size: 40,
              radius: 10,
              isCircle: isArtist,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mirip dengan',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: sub,
                    ),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          seed.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(CupertinoIcons.chevron_forward, color: sub, size: 18),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpeedDialPager(BuildContext context, List<MusicItem> items) {
    final pageCount = ((items.length + 8) ~/ 9).clamp(1, 3);
    final width = MediaQuery.of(context).size.width;
    final tileW = (width - 32 - 20) / 3;
    final cellH = tileW / 0.78;
    final gridHeight = cellH * 3 + 22;
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final currentId = ref.watch(playerProvider.select((s) => s.currentTrack?.id));
    final isPlaying = ref.watch(playerProvider.select((s) => s.isPlaying));

    return Column(
      children: [
        SizedBox(
          height: gridHeight,
          child: PageView.builder(
            controller: _speedDialPageCtrl,
            itemCount: pageCount,
            onPageChanged: (p) => setState(() => _speedDialPage = p),
            itemBuilder: (context, pageIdx) {
              final start = pageIdx * 9;
              final end = (start + 9).clamp(0, items.length);
              final pageItems = items.sublist(start, end);

              return GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: pageItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.78,
                ),
                itemBuilder: (context, i) {
                  final item = pageItems[i];
                  final isCurrent = currentId != null && item.id == currentId;
                  return LiquidGlassTap(
                    onTap: () => _openItem(item, items, 'Andalan kamu'),
                    onLongPress: () {
                      HapticFeedback.mediumImpact();
                      if (item.isPlayable) {
                        showTrackOptionsSheet(context, ref, item);
                      } else {
                        ref.read(libraryProvider.notifier).togglePinSpeedDial(item);
                      }
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: LayoutBuilder(
                              builder: (ctx, c) => ArtworkImage(
                                url: item.bestThumbUrl(size: 320),
                                width: c.maxWidth,
                                height: c.maxHeight,
                                size: c.maxWidth,
                                radius: 12,
                                isCircle: item.type == 'artist',
                                preserveFull: item.type != 'artist',
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (isCurrent) ...[
                              Icon(
                                isPlaying
                                    ? CupertinoIcons.pause_fill
                                    : CupertinoIcons.play_fill,
                                size: 11,
                                color: ink,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.8,
                                  fontWeight: isCurrent
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: ink,
                                ),
                              ),
                            ),
                            if (item.type == 'artist') ...[
                              const SizedBox(width: 2),
                              Icon(CupertinoIcons.chevron_forward, size: 12, color: sub),
                            ],
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (pageCount > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(pageCount, (i) {
              final active = i == _speedDialPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? ink : sub.withAlpha(85),
                  shape: BoxShape.circle,
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildQuickPicksPager(
    BuildContext context,
    List<MusicItem> tracks,
    String contextLabel,
  ) {
    final columnCount = ((tracks.length + 2) ~/ 3).clamp(1, 8);
    return SizedBox(
      height: 212,
      child: PageView.builder(
        controller: _quickPicksPageCtrl,
        padEnds: false,
        itemCount: columnCount,
        itemBuilder: (context, colIdx) {
          final start = colIdx * 3;
          final end = (start + 3).clamp(0, tracks.length);
          final colTracks = tracks.sublist(start, end);
          return Padding(
            padding: EdgeInsets.only(
              left: colIdx == 0 ? 12 : 4,
              right: 8,
            ),
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: Column(
                children: colTracks
                    .map(
                      (t) => TrackTile(
                        track: t,
                        queue: tracks,
                        compact: true,
                        onTapOverride: () {
                          HapticFeedback.selectionClick();
                          ref.read(playerProvider.notifier).playTrack(
                                t,
                                queue: tracks,
                                contextName: contextLabel,
                              );
                        },
                      ),
                    )
                    .toList(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _shimmerBox(
    BuildContext context, {
    required double width,
    required double height,
    double radius = 14,
  }) {
    final isDark = AppColors.isDark(context);
    return Shimmer.fromColors(
      baseColor: isDark ? const Color(0xFF1D222B) : const Color(0xFFE7E9EE),
      highlightColor: isDark ? const Color(0xFF2B313D) : const Color(0xFFF6F7FA),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }

  Widget _buildLoadingSkeleton(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final tileW = (width - 32 - 20) / 3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _shimmerBox(context, width: 130, height: 26, radius: 8),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 14,
            children: List.generate(
              9,
              (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmerBox(context, width: tileW, height: tileW, radius: 14),
                  const SizedBox(height: 6),
                  _shimmerBox(context, width: tileW * 0.72, height: 11, radius: 4),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          _shimmerBox(context, width: 150, height: 24, radius: 8),
          const SizedBox(height: 12),
          ...List.generate(
            4,
            (_) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  _shimmerBox(context, width: 50, height: 50, radius: 8),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _shimmerBox(context, width: 180, height: 13, radius: 4),
                      const SizedBox(height: 6),
                      _shimmerBox(context, width: 110, height: 11, radius: 4),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 46, color: AppColors.subOf(context)),
            const SizedBox(height: 12),
            Text(
              _error ?? 'Gagal memuat beranda',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Muat ulang'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSectionBrowseSheet(
    BuildContext context,
    String title,
    List<MusicItem> items,
  ) {
    final ink = AppColors.inkOf(context);
    final playable = items.where((e) => e.isPlayable).toList();
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink),
                    ),
                  ),
                  if (playable.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        ref.read(playerProvider.notifier).playTrack(
                              playable.first,
                              queue: playable,
                              contextName: title,
                            );
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Putar Semua'),
                    ),
                ],
              ),
            ),
            Divider(height: 0.6, thickness: 0.6, color: AppColors.hairlineOf(ctx)),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 20),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final item = items[i];
                  if (item.isPlayable) {
                    return TrackTile(track: item, queue: playable);
                  }
                  return ListTile(
                    leading: ArtworkImage(
                      url: item.bestThumbUrl(size: 160),
                      size: 48,
                      radius: 10,
                      isCircle: item.type == 'artist',
                    ),
                    title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      item.subtitle.isNotEmpty ? item.subtitle : item.artistDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.pop(ctx);
                      _openItem(item, playable, title);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAllMoodsSheet(BuildContext context) {
    final ink = AppColors.inkOf(context);
    showLiquidGlassSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: Row(
                children: [
                  Text(
                    'Semua Suasana & Genre',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink),
                  ),
                ],
              ),
            ),
            Divider(height: 0.6, thickness: 0.6, color: AppColors.hairlineOf(ctx)),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
                itemCount: _moods.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 2.5,
                ),
                itemBuilder: (_, i) {
                  final m = _moods[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MoodPlaylistsScreen(mood: m),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: AppColors.pillOf(ctx),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        m.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, color: ink),
                      ),
                    ),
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

class _CompactResumeTile extends StatelessWidget {
  final MusicItem item;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _CompactResumeTile({
    required this.item,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.inkOf(context);

    return LiquidGlassTap(
      onTap: onTap,
      onLongPress: onLongPress,
      pressedScale: 0.96,
      child: LiquidGlassCard(
        radius: 15,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Row(
            children: [
              ArtworkImage(
                url: item.bestThumbUrl(size: 160),
                size: 58,
                radius: 0,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.18,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
