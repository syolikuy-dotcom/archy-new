import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_config.dart';
import '../services/api_client.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main');
});

class AppSettingsState {
  final AudioQuality audioQuality;
  final bool dynamicAlbumColors;
  final bool autoRadio;
  final AppAppearanceStyle appearanceStyle;
  final double liquidGlassOpacity;
  final AppThemePreference themePreference;
  final PlayerBackgroundStyle playerBackgroundStyle;
  final MiniPlayerBackgroundStyle miniPlayerBackgroundStyle;
  final bool miniPlayerDynamicBg;
  final PlayerSliderStyle sliderStyle;
  final bool autoSkipOnError;
  final bool persistentQueue;
  final AppLanguageOption appLanguage;
  final int lyricsOffsetMs;
  final bool showIntervalIndicator;
  final bool aiTranslateLyrics;
  final bool agentPositionSync;
  final bool romanizeLyrics;
  final String lyricsSourceName;
  final int defaultSleepMinutes;
  final bool pauseWatchHistory;
  final bool pauseSearchHistory;
  final bool androidAutoEnabled;
  final bool spotifyConnected;
  final String spotifyDisplayName;
  final bool eqEnabled;
  final String eqPreset;
  final List<double> eqBands;
  final Map<String, List<double>> customEqPresets;
  final String eqHeadphoneProfile;
  final bool showStreakOnHome;
  final bool dynamicIslandEnabled;
  final bool dynamicIslandAlwaysVisible;
  final bool dynamicIslandSystemOverlay;
  final String dynamicIslandPosition;
  final bool lockScreenLyricsEnabled;
  final bool hapticsEnabled;
  final String appIconKey;
  final DynamicIslandPreset dynamicIslandPreset;
  final int dynamicIslandAccentValue;
  final double dynamicIslandScale;
  final double dynamicIslandYOffset;
  final bool dynamicIslandShowLyrics;
  final bool chordsEnabled;
  final String chordMode; // 'easy' | 'key_c' | 'original'
  final int chordTranspose;
  final int chordCapo;
  final bool glassBlurEnabled;
  final bool glassLensEnabled;
  final bool collapseNavOnScroll;
  final bool iosAnimationsEnabled;
  final bool highRefreshRate;
  final bool landscapeScale;
  final bool skipSilence;
  final bool autoResumeInterruption;
  final double crossfadeSeconds;
  final bool gaplessPlayback;
  final bool automixEnabled;
  final bool bitPerfectUsbDac;
  final double eqPreampDb;
  final double bassBoostLevel;
  final double virtualizerLevel;
  final bool syllableLyricsEnabled;
  final bool lastFmEnabled;
  final String lastFmApiKey;
  final String lastFmApiSecret;
  final String lastFmUsername;
  final String lastFmSessionKey;
  final bool listenBrainzEnabled;
  final String listenBrainzToken;
  final bool discordRpcEnabled;
  final String discordUserToken;

  // ── Umum (Archys 5.0.0) ──
  final String contentLanguage; // 'id' | 'en' | 'auto'
  final String contentRegion; // 'ID' | 'US' | 'JP' | 'KR' | 'GB'
  final bool hideExplicitContent;
  final bool hideMusicVideos;
  final bool hideVideosInSearch;
  final bool preferAudioVersion;
  final bool hideYouTubeShorts;
  final String startTab; // 'home' | 'search' | 'library' | 'you'
  final String libraryStartTab; // 'all' | 'playlists' | 'songs' | 'albums' | 'artists'
  final String playlistInsertPosition; // 'top' | 'bottom'
  final int topSongsCount;
  final bool topSongsPlaylistEnabled;
  final bool trackSwipeGesture;
  final bool swipeToRemoveFromPlaylist;
  final bool showArtistDescription;
  final bool openYtLinksInApp;

  // ── Pemutaran ──
  final AudioQuality cellularAudioQuality;
  final AudioQuality downloadAudioQuality;
  final bool dataSaverMode;
  final bool normalizeVolume;
  final String normalizeTargetLufs; // 'agresif' | 'normal' | 'tenang'
  final bool disableEqOnPhoneSpeaker;
  final String audioOutputPrecision; // '16bit' | '24bit' | '32float'
  final bool autoAddQueueTracks;
  final bool noRepeatsInAutoplay;
  final bool noDuplicatesInQueue;
  final int doubleTapSeekSec;
  final bool shufflePersists;
  final bool autoSleepEnabled;
  final String autoSleepSchedule;
  final bool sleepWaitTrackEnd;
  final bool sleepFadeOut;
  final String scheduledAlarmsJson;
  final bool resumeOnBluetooth;
  final bool stopOnAppClose;
  final bool pauseAtZeroVolume;
  final bool keepPlayingWhileGaming;
  final bool keepScreenOn;
  final bool videoModeDefault;
  final bool playVideoResultsAsVideo;

  // ── Performa ──
  final String performanceMode; // 'auto' | 'save' | 'balanced' | 'max' | 'custom'
  final bool perfSparklesEnabled;
  final bool perfMeshPlayerEnabled;
  final bool perfCoverPreloadEnabled;
  final bool perfVinylSpinEnabled;
  final double perfLastBenchmarkFps;
  final String perfLastBenchmarkSummary;

  // ── Lirik ──
  final List<String> lyricsSourceOrder;
  final double lyricsFontSize;
  final double lyricsLineSpacing;
  final String lyricsAlignment; // 'left' | 'center' | 'right'
  final bool lyricsBlurOtherLines;
  final bool lyricsSingerPositionSync;
  final bool lyricsTapToSeek;
  final bool lyricsAutoScroll;
  final bool lyricsHideStatusBarFullscreen;
  final bool lyricsMiniOnPlayer;

  // ── Dynamic Island & Widget ──
  final String diStyleMode; // 'kapsul' | 'datar' | 'kaca'
  final int diCornerRadiusPct;
  final int diOpacityPct;
  final int diTextColorValue;
  final double diBorderWidth;
  final int diBorderColorValue;
  final bool diGlowEnabled;
  final int diGlowIntensityPct;
  final int diGlowColorValue;
  final String diCoverShape; // 'bulat' | 'kotak' | 'lingkaran'
  final int diCompactWidthDp;
  final int diCompactHeightDp;
  final String diCompactContent; // 'lengkap' | 'sampul_judul' | 'eq_saja'
  final bool diMatchLyricsWithCamera;
  final int diCameraGapDp;
  final String diEqStyle; // 'gelombang' | 'batang' | 'titik'
  final int diEqColorValue;
  final String diExpandedLayout; // 'standar' | 'kompak' | 'klasik'
  final int diExpandedWidthDp;
  final bool diExpandedMatchCorner;
  final int diExpandedCoverPct;
  final int diExpandedTextPct;
  final int diAutoCollapseSec;
  final String diTapAction; // 'perluas' | 'putar_jeda' | 'buka_pemutar'
  final String diLongPressAction; // 'buka_pemutar' | 'berikutnya' | 'perluas'
  final String diHorizontalAlign; // 'tengah' | 'kiri' | 'kanan'
  final double diHorizontalShiftDp;
  final double diTopGapDp;
  final bool diMatchFrontCamera;
  final String pinnedWidgetSize;

  // ── Data ──
  final bool autoDownloadLiked;
  final bool songCacheEnabled;
  final int songCacheLimitMb;
  final int imageCacheLimitMb;
  final bool mergeYtmHistory;
  final String crashReportMode; // 'ask' | 'always' | 'never'
  final bool notifyUpdates;
  final int dismissedUpdateBuildCode;
  final String installClientId;
  final String customServerUrl;

  String get effectiveBaseUrl => AppConfig.sanitizeCompiledUrl(
        customServerUrl.trim().isNotEmpty
            ? customServerUrl
            : AppConfig.defaultBaseUrl,
      );

  const AppSettingsState({
    required this.audioQuality,
    required this.dynamicAlbumColors,
    required this.autoRadio,
    this.appearanceStyle = AppAppearanceStyle.glass,
    this.liquidGlassOpacity = 0.48,
    this.themePreference = AppThemePreference.light,
    required this.playerBackgroundStyle,
    this.miniPlayerBackgroundStyle = MiniPlayerBackgroundStyle.blur,
    required this.miniPlayerDynamicBg,
    required this.sliderStyle,
    required this.autoSkipOnError,
    required this.persistentQueue,
    required this.appLanguage,
    this.lyricsOffsetMs = 0,
    this.showIntervalIndicator = true,
    this.aiTranslateLyrics = false,
    this.agentPositionSync = false,
    this.romanizeLyrics = true,
    this.lyricsSourceName = 'Auto Terbaik',
    this.defaultSleepMinutes = 30,
    this.pauseWatchHistory = false,
    this.pauseSearchHistory = false,
    this.androidAutoEnabled = true,
    this.spotifyConnected = false,
    this.spotifyDisplayName = '',
    this.eqEnabled = false,
    this.eqPreset = 'Datar',
    this.eqBands = const [0.0, 0.0, 0.0, 0.0, 0.0],
    this.customEqPresets = const {},
    this.eqHeadphoneProfile = 'Bawaan',
    this.showStreakOnHome = true,
    this.dynamicIslandEnabled = false,
    this.dynamicIslandAlwaysVisible = true,
    this.dynamicIslandSystemOverlay = true,
    this.dynamicIslandPosition = 'below',
    this.lockScreenLyricsEnabled = false,
    this.hapticsEnabled = true,
    this.appIconKey = 'malam',
    this.dynamicIslandPreset = DynamicIslandPreset.classicBlack,
    this.dynamicIslandAccentValue = 0,
    this.dynamicIslandScale = 1.0,
    this.dynamicIslandYOffset = 0.0,
    this.dynamicIslandShowLyrics = true,
    this.chordsEnabled = false,
    this.chordMode = 'easy',
    this.chordTranspose = 0,
    this.chordCapo = 1,
    this.glassBlurEnabled = true,
    this.glassLensEnabled = true,
    this.collapseNavOnScroll = true,
    this.iosAnimationsEnabled = true,
    this.highRefreshRate = true,
    this.landscapeScale = false,
    this.skipSilence = false,
    this.autoResumeInterruption = true,
    this.crossfadeSeconds = 0.0,
    this.gaplessPlayback = true,
    this.automixEnabled = false,
    this.bitPerfectUsbDac = false,
    this.eqPreampDb = 0.0,
    this.bassBoostLevel = 0.0,
    this.virtualizerLevel = 0.0,
    this.syllableLyricsEnabled = true,
    this.lastFmEnabled = false,
    this.lastFmApiKey = '',
    this.lastFmApiSecret = '',
    this.lastFmUsername = '',
    this.lastFmSessionKey = '',
    this.listenBrainzEnabled = false,
    this.listenBrainzToken = '',
    this.discordRpcEnabled = false,
    this.discordUserToken = '',
    this.contentLanguage = 'id',
    this.contentRegion = 'ID',
    this.hideExplicitContent = false,
    this.hideMusicVideos = false,
    this.hideVideosInSearch = false,
    this.preferAudioVersion = true,
    this.hideYouTubeShorts = true,
    this.startTab = 'home',
    this.libraryStartTab = 'all',
    this.playlistInsertPosition = 'top',
    this.topSongsCount = 50,
    this.topSongsPlaylistEnabled = true,
    this.trackSwipeGesture = true,
    this.swipeToRemoveFromPlaylist = true,
    this.showArtistDescription = true,
    this.openYtLinksInApp = true,
    this.cellularAudioQuality = AudioQuality.medium,
    this.downloadAudioQuality = AudioQuality.hires,
    this.dataSaverMode = false,
    this.normalizeVolume = true,
    this.normalizeTargetLufs = 'normal',
    this.disableEqOnPhoneSpeaker = false,
    this.audioOutputPrecision = '24bit',
    this.autoAddQueueTracks = true,
    this.noRepeatsInAutoplay = true,
    this.noDuplicatesInQueue = true,
    this.doubleTapSeekSec = 10,
    this.shufflePersists = true,
    this.autoSleepEnabled = false,
    this.autoSleepSchedule = '22:00 - 06:00',
    this.sleepWaitTrackEnd = false,
    this.sleepFadeOut = true,
    this.scheduledAlarmsJson = '[]',
    this.resumeOnBluetooth = false,
    this.stopOnAppClose = false,
    this.pauseAtZeroVolume = false,
    this.keepPlayingWhileGaming = true,
    this.keepScreenOn = false,
    this.videoModeDefault = false,
    this.playVideoResultsAsVideo = true,
    this.performanceMode = 'auto',
    this.perfSparklesEnabled = true,
    this.perfMeshPlayerEnabled = true,
    this.perfCoverPreloadEnabled = true,
    this.perfVinylSpinEnabled = true,
    this.perfLastBenchmarkFps = 0.0,
    this.perfLastBenchmarkSummary = '',
    this.lyricsSourceOrder = const ['Auto Terbaik', 'Archys Sync', 'LRCLIB Sync', 'YouTube Music'],
    this.lyricsFontSize = 24.0,
    this.lyricsLineSpacing = 1.2,
    this.lyricsAlignment = 'left',
    this.lyricsBlurOtherLines = true,
    this.lyricsSingerPositionSync = true,
    this.lyricsTapToSeek = true,
    this.lyricsAutoScroll = true,
    this.lyricsHideStatusBarFullscreen = true,
    this.lyricsMiniOnPlayer = true,
    this.diStyleMode = 'kapsul',
    this.diCornerRadiusPct = 100,
    this.diOpacityPct = 100,
    this.diTextColorValue = 0,
    this.diBorderWidth = 0.8,
    this.diBorderColorValue = 0,
    this.diGlowEnabled = true,
    this.diGlowIntensityPct = 60,
    this.diGlowColorValue = 0,
    this.diCoverShape = 'bulat',
    this.diCompactWidthDp = 190,
    this.diCompactHeightDp = 38,
    this.diCompactContent = 'lengkap',
    this.diMatchLyricsWithCamera = true,
    this.diCameraGapDp = 36,
    this.diEqStyle = 'gelombang',
    this.diEqColorValue = 0,
    this.diExpandedLayout = 'standar',
    this.diExpandedWidthDp = 360,
    this.diExpandedMatchCorner = true,
    this.diExpandedCoverPct = 100,
    this.diExpandedTextPct = 100,
    this.diAutoCollapseSec = 4,
    this.diTapAction = 'perluas',
    this.diLongPressAction = 'buka_pemutar',
    this.diHorizontalAlign = 'tengah',
    this.diHorizontalShiftDp = 0.0,
    this.diTopGapDp = 6.0,
    this.diMatchFrontCamera = false,
    this.pinnedWidgetSize = '4x2',
    this.autoDownloadLiked = false,
    this.songCacheEnabled = true,
    this.songCacheLimitMb = 1126,
    this.imageCacheLimitMb = 537,
    this.mergeYtmHistory = true,
    this.crashReportMode = 'ask',
    this.notifyUpdates = true,
    this.dismissedUpdateBuildCode = 0,
    this.installClientId = '',
    this.customServerUrl = '',
  });

  int get activePerformanceFeaturesCount {
    int count = 0;
    if (glassBlurEnabled) count++;
    if (glassLensEnabled) count++;
    if (perfMeshPlayerEnabled) count++;
    if (syllableLyricsEnabled) count++;
    if (perfSparklesEnabled) count++;
    if (hapticsEnabled) count++;
    if (perfCoverPreloadEnabled) count++;
    if (perfVinylSpinEnabled) count++;
    if (highRefreshRate) count++;
    return count;
  }

  AppSettingsState copyWith({
    AudioQuality? audioQuality,
    bool? dynamicAlbumColors,
    bool? autoRadio,
    AppAppearanceStyle? appearanceStyle,
    double? liquidGlassOpacity,
    AppThemePreference? themePreference,
    PlayerBackgroundStyle? playerBackgroundStyle,
    MiniPlayerBackgroundStyle? miniPlayerBackgroundStyle,
    bool? miniPlayerDynamicBg,
    PlayerSliderStyle? sliderStyle,
    bool? autoSkipOnError,
    bool? persistentQueue,
    AppLanguageOption? appLanguage,
    int? lyricsOffsetMs,
    bool? showIntervalIndicator,
    bool? aiTranslateLyrics,
    bool? agentPositionSync,
    bool? romanizeLyrics,
    String? lyricsSourceName,
    int? defaultSleepMinutes,
    bool? pauseWatchHistory,
    bool? pauseSearchHistory,
    bool? androidAutoEnabled,
    bool? spotifyConnected,
    String? spotifyDisplayName,
    bool? eqEnabled,
    String? eqPreset,
    List<double>? eqBands,
    Map<String, List<double>>? customEqPresets,
    String? eqHeadphoneProfile,
    bool? showStreakOnHome,
    bool? dynamicIslandEnabled,
    bool? dynamicIslandAlwaysVisible,
    bool? dynamicIslandSystemOverlay,
    String? dynamicIslandPosition,
    bool? lockScreenLyricsEnabled,
    bool? hapticsEnabled,
    String? appIconKey,
    DynamicIslandPreset? dynamicIslandPreset,
    int? dynamicIslandAccentValue,
    double? dynamicIslandScale,
    double? dynamicIslandYOffset,
    bool? dynamicIslandShowLyrics,
    bool? chordsEnabled,
    String? chordMode,
    int? chordTranspose,
    int? chordCapo,
    bool? glassBlurEnabled,
    bool? glassLensEnabled,
    bool? collapseNavOnScroll,
    bool? iosAnimationsEnabled,
    bool? highRefreshRate,
    bool? landscapeScale,
    bool? skipSilence,
    bool? autoResumeInterruption,
    double? crossfadeSeconds,
    bool? gaplessPlayback,
    bool? automixEnabled,
    bool? bitPerfectUsbDac,
    double? eqPreampDb,
    double? bassBoostLevel,
    double? virtualizerLevel,
    bool? syllableLyricsEnabled,
    bool? lastFmEnabled,
    String? lastFmApiKey,
    String? lastFmApiSecret,
    String? lastFmUsername,
    String? lastFmSessionKey,
    bool? listenBrainzEnabled,
    String? listenBrainzToken,
    bool? discordRpcEnabled,
    String? discordUserToken,
    String? contentLanguage,
    String? contentRegion,
    bool? hideExplicitContent,
    bool? hideMusicVideos,
    bool? hideVideosInSearch,
    bool? preferAudioVersion,
    bool? hideYouTubeShorts,
    String? startTab,
    String? libraryStartTab,
    String? playlistInsertPosition,
    int? topSongsCount,
    bool? topSongsPlaylistEnabled,
    bool? trackSwipeGesture,
    bool? swipeToRemoveFromPlaylist,
    bool? showArtistDescription,
    bool? openYtLinksInApp,
    AudioQuality? cellularAudioQuality,
    AudioQuality? downloadAudioQuality,
    bool? dataSaverMode,
    bool? normalizeVolume,
    String? normalizeTargetLufs,
    bool? disableEqOnPhoneSpeaker,
    String? audioOutputPrecision,
    bool? autoAddQueueTracks,
    bool? noRepeatsInAutoplay,
    bool? noDuplicatesInQueue,
    int? doubleTapSeekSec,
    bool? shufflePersists,
    bool? autoSleepEnabled,
    String? autoSleepSchedule,
    bool? sleepWaitTrackEnd,
    bool? sleepFadeOut,
    String? scheduledAlarmsJson,
    bool? resumeOnBluetooth,
    bool? stopOnAppClose,
    bool? pauseAtZeroVolume,
    bool? keepPlayingWhileGaming,
    bool? keepScreenOn,
    bool? videoModeDefault,
    bool? playVideoResultsAsVideo,
    String? performanceMode,
    bool? perfSparklesEnabled,
    bool? perfMeshPlayerEnabled,
    bool? perfCoverPreloadEnabled,
    bool? perfVinylSpinEnabled,
    double? perfLastBenchmarkFps,
    String? perfLastBenchmarkSummary,
    List<String>? lyricsSourceOrder,
    double? lyricsFontSize,
    double? lyricsLineSpacing,
    String? lyricsAlignment,
    bool? lyricsBlurOtherLines,
    bool? lyricsSingerPositionSync,
    bool? lyricsTapToSeek,
    bool? lyricsAutoScroll,
    bool? lyricsHideStatusBarFullscreen,
    bool? lyricsMiniOnPlayer,
    String? diStyleMode,
    int? diCornerRadiusPct,
    int? diOpacityPct,
    int? diTextColorValue,
    double? diBorderWidth,
    int? diBorderColorValue,
    bool? diGlowEnabled,
    int? diGlowIntensityPct,
    int? diGlowColorValue,
    String? diCoverShape,
    int? diCompactWidthDp,
    int? diCompactHeightDp,
    String? diCompactContent,
    bool? diMatchLyricsWithCamera,
    int? diCameraGapDp,
    String? diEqStyle,
    int? diEqColorValue,
    String? diExpandedLayout,
    int? diExpandedWidthDp,
    bool? diExpandedMatchCorner,
    int? diExpandedCoverPct,
    int? diExpandedTextPct,
    int? diAutoCollapseSec,
    String? diTapAction,
    String? diLongPressAction,
    String? diHorizontalAlign,
    double? diHorizontalShiftDp,
    double? diTopGapDp,
    bool? diMatchFrontCamera,
    String? pinnedWidgetSize,
    bool? autoDownloadLiked,
    bool? songCacheEnabled,
    int? songCacheLimitMb,
    int? imageCacheLimitMb,
    bool? mergeYtmHistory,
    String? crashReportMode,
    bool? notifyUpdates,
    int? dismissedUpdateBuildCode,
    String? installClientId,
    String? customServerUrl,
  }) {
    return AppSettingsState(
      audioQuality: audioQuality ?? this.audioQuality,
      dynamicAlbumColors: dynamicAlbumColors ?? this.dynamicAlbumColors,
      autoRadio: autoRadio ?? this.autoRadio,
      appearanceStyle: appearanceStyle ?? this.appearanceStyle,
      liquidGlassOpacity: liquidGlassOpacity ?? this.liquidGlassOpacity,
      themePreference: themePreference ?? this.themePreference,
      playerBackgroundStyle: playerBackgroundStyle ?? this.playerBackgroundStyle,
      miniPlayerBackgroundStyle: miniPlayerBackgroundStyle ?? this.miniPlayerBackgroundStyle,
      miniPlayerDynamicBg: miniPlayerDynamicBg ?? this.miniPlayerDynamicBg,
      sliderStyle: sliderStyle ?? this.sliderStyle,
      autoSkipOnError: autoSkipOnError ?? this.autoSkipOnError,
      persistentQueue: persistentQueue ?? this.persistentQueue,
      appLanguage: appLanguage ?? this.appLanguage,
      lyricsOffsetMs: lyricsOffsetMs ?? this.lyricsOffsetMs,
      showIntervalIndicator: showIntervalIndicator ?? this.showIntervalIndicator,
      aiTranslateLyrics: aiTranslateLyrics ?? this.aiTranslateLyrics,
      agentPositionSync: agentPositionSync ?? this.agentPositionSync,
      romanizeLyrics: romanizeLyrics ?? this.romanizeLyrics,
      lyricsSourceName: lyricsSourceName ?? this.lyricsSourceName,
      defaultSleepMinutes: defaultSleepMinutes ?? this.defaultSleepMinutes,
      pauseWatchHistory: pauseWatchHistory ?? this.pauseWatchHistory,
      pauseSearchHistory: pauseSearchHistory ?? this.pauseSearchHistory,
      androidAutoEnabled: androidAutoEnabled ?? this.androidAutoEnabled,
      spotifyConnected: spotifyConnected ?? this.spotifyConnected,
      spotifyDisplayName: spotifyDisplayName ?? this.spotifyDisplayName,
      eqEnabled: eqEnabled ?? this.eqEnabled,
      eqPreset: eqPreset ?? this.eqPreset,
      eqBands: eqBands ?? this.eqBands,
      customEqPresets: customEqPresets ?? this.customEqPresets,
      eqHeadphoneProfile: eqHeadphoneProfile ?? this.eqHeadphoneProfile,
      showStreakOnHome: showStreakOnHome ?? this.showStreakOnHome,
      dynamicIslandEnabled: dynamicIslandEnabled ?? this.dynamicIslandEnabled,
      dynamicIslandAlwaysVisible: dynamicIslandAlwaysVisible ?? this.dynamicIslandAlwaysVisible,
      dynamicIslandSystemOverlay: dynamicIslandSystemOverlay ?? this.dynamicIslandSystemOverlay,
      dynamicIslandPosition: dynamicIslandPosition ?? this.dynamicIslandPosition,
      lockScreenLyricsEnabled: lockScreenLyricsEnabled ?? this.lockScreenLyricsEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      appIconKey: appIconKey ?? this.appIconKey,
      dynamicIslandPreset: dynamicIslandPreset ?? this.dynamicIslandPreset,
      dynamicIslandAccentValue: dynamicIslandAccentValue ?? this.dynamicIslandAccentValue,
      dynamicIslandScale: dynamicIslandScale ?? this.dynamicIslandScale,
      dynamicIslandYOffset: dynamicIslandYOffset ?? this.dynamicIslandYOffset,
      dynamicIslandShowLyrics: dynamicIslandShowLyrics ?? this.dynamicIslandShowLyrics,
      chordsEnabled: chordsEnabled ?? this.chordsEnabled,
      chordMode: chordMode ?? this.chordMode,
      chordTranspose: chordTranspose ?? this.chordTranspose,
      chordCapo: chordCapo ?? this.chordCapo,
      glassBlurEnabled: glassBlurEnabled ?? this.glassBlurEnabled,
      glassLensEnabled: glassLensEnabled ?? this.glassLensEnabled,
      collapseNavOnScroll: collapseNavOnScroll ?? this.collapseNavOnScroll,
      iosAnimationsEnabled: iosAnimationsEnabled ?? this.iosAnimationsEnabled,
      highRefreshRate: highRefreshRate ?? this.highRefreshRate,
      landscapeScale: landscapeScale ?? this.landscapeScale,
      skipSilence: skipSilence ?? this.skipSilence,
      autoResumeInterruption: autoResumeInterruption ?? this.autoResumeInterruption,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      gaplessPlayback: gaplessPlayback ?? this.gaplessPlayback,
      automixEnabled: automixEnabled ?? this.automixEnabled,
      bitPerfectUsbDac: bitPerfectUsbDac ?? this.bitPerfectUsbDac,
      eqPreampDb: eqPreampDb ?? this.eqPreampDb,
      bassBoostLevel: bassBoostLevel ?? this.bassBoostLevel,
      virtualizerLevel: virtualizerLevel ?? this.virtualizerLevel,
      syllableLyricsEnabled: syllableLyricsEnabled ?? this.syllableLyricsEnabled,
      lastFmEnabled: lastFmEnabled ?? this.lastFmEnabled,
      lastFmApiKey: lastFmApiKey ?? this.lastFmApiKey,
      lastFmApiSecret: lastFmApiSecret ?? this.lastFmApiSecret,
      lastFmUsername: lastFmUsername ?? this.lastFmUsername,
      lastFmSessionKey: lastFmSessionKey ?? this.lastFmSessionKey,
      listenBrainzEnabled: listenBrainzEnabled ?? this.listenBrainzEnabled,
      listenBrainzToken: listenBrainzToken ?? this.listenBrainzToken,
      discordRpcEnabled: discordRpcEnabled ?? this.discordRpcEnabled,
      discordUserToken: discordUserToken ?? this.discordUserToken,
      contentLanguage: contentLanguage ?? this.contentLanguage,
      contentRegion: contentRegion ?? this.contentRegion,
      hideExplicitContent: hideExplicitContent ?? this.hideExplicitContent,
      hideMusicVideos: hideMusicVideos ?? this.hideMusicVideos,
      hideVideosInSearch: hideVideosInSearch ?? this.hideVideosInSearch,
      preferAudioVersion: preferAudioVersion ?? this.preferAudioVersion,
      hideYouTubeShorts: hideYouTubeShorts ?? this.hideYouTubeShorts,
      startTab: startTab ?? this.startTab,
      libraryStartTab: libraryStartTab ?? this.libraryStartTab,
      playlistInsertPosition: playlistInsertPosition ?? this.playlistInsertPosition,
      topSongsCount: topSongsCount ?? this.topSongsCount,
      topSongsPlaylistEnabled: topSongsPlaylistEnabled ?? this.topSongsPlaylistEnabled,
      trackSwipeGesture: trackSwipeGesture ?? this.trackSwipeGesture,
      swipeToRemoveFromPlaylist: swipeToRemoveFromPlaylist ?? this.swipeToRemoveFromPlaylist,
      showArtistDescription: showArtistDescription ?? this.showArtistDescription,
      openYtLinksInApp: openYtLinksInApp ?? this.openYtLinksInApp,
      cellularAudioQuality: cellularAudioQuality ?? this.cellularAudioQuality,
      downloadAudioQuality: downloadAudioQuality ?? this.downloadAudioQuality,
      dataSaverMode: dataSaverMode ?? this.dataSaverMode,
      normalizeVolume: normalizeVolume ?? this.normalizeVolume,
      normalizeTargetLufs: normalizeTargetLufs ?? this.normalizeTargetLufs,
      disableEqOnPhoneSpeaker: disableEqOnPhoneSpeaker ?? this.disableEqOnPhoneSpeaker,
      audioOutputPrecision: audioOutputPrecision ?? this.audioOutputPrecision,
      autoAddQueueTracks: autoAddQueueTracks ?? this.autoAddQueueTracks,
      noRepeatsInAutoplay: noRepeatsInAutoplay ?? this.noRepeatsInAutoplay,
      noDuplicatesInQueue: noDuplicatesInQueue ?? this.noDuplicatesInQueue,
      doubleTapSeekSec: doubleTapSeekSec ?? this.doubleTapSeekSec,
      shufflePersists: shufflePersists ?? this.shufflePersists,
      autoSleepEnabled: autoSleepEnabled ?? this.autoSleepEnabled,
      autoSleepSchedule: autoSleepSchedule ?? this.autoSleepSchedule,
      sleepWaitTrackEnd: sleepWaitTrackEnd ?? this.sleepWaitTrackEnd,
      sleepFadeOut: sleepFadeOut ?? this.sleepFadeOut,
      scheduledAlarmsJson: scheduledAlarmsJson ?? this.scheduledAlarmsJson,
      resumeOnBluetooth: resumeOnBluetooth ?? this.resumeOnBluetooth,
      stopOnAppClose: stopOnAppClose ?? this.stopOnAppClose,
      pauseAtZeroVolume: pauseAtZeroVolume ?? this.pauseAtZeroVolume,
      keepPlayingWhileGaming: keepPlayingWhileGaming ?? this.keepPlayingWhileGaming,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      videoModeDefault: videoModeDefault ?? this.videoModeDefault,
      playVideoResultsAsVideo: playVideoResultsAsVideo ?? this.playVideoResultsAsVideo,
      performanceMode: performanceMode ?? this.performanceMode,
      perfSparklesEnabled: perfSparklesEnabled ?? this.perfSparklesEnabled,
      perfMeshPlayerEnabled: perfMeshPlayerEnabled ?? this.perfMeshPlayerEnabled,
      perfCoverPreloadEnabled: perfCoverPreloadEnabled ?? this.perfCoverPreloadEnabled,
      perfVinylSpinEnabled: perfVinylSpinEnabled ?? this.perfVinylSpinEnabled,
      perfLastBenchmarkFps: perfLastBenchmarkFps ?? this.perfLastBenchmarkFps,
      perfLastBenchmarkSummary: perfLastBenchmarkSummary ?? this.perfLastBenchmarkSummary,
      lyricsSourceOrder: lyricsSourceOrder ?? this.lyricsSourceOrder,
      lyricsFontSize: lyricsFontSize ?? this.lyricsFontSize,
      lyricsLineSpacing: lyricsLineSpacing ?? this.lyricsLineSpacing,
      lyricsAlignment: lyricsAlignment ?? this.lyricsAlignment,
      lyricsBlurOtherLines: lyricsBlurOtherLines ?? this.lyricsBlurOtherLines,
      lyricsSingerPositionSync: lyricsSingerPositionSync ?? this.lyricsSingerPositionSync,
      lyricsTapToSeek: lyricsTapToSeek ?? this.lyricsTapToSeek,
      lyricsAutoScroll: lyricsAutoScroll ?? this.lyricsAutoScroll,
      lyricsHideStatusBarFullscreen: lyricsHideStatusBarFullscreen ?? this.lyricsHideStatusBarFullscreen,
      lyricsMiniOnPlayer: lyricsMiniOnPlayer ?? this.lyricsMiniOnPlayer,
      diStyleMode: diStyleMode ?? this.diStyleMode,
      diCornerRadiusPct: diCornerRadiusPct ?? this.diCornerRadiusPct,
      diOpacityPct: diOpacityPct ?? this.diOpacityPct,
      diTextColorValue: diTextColorValue ?? this.diTextColorValue,
      diBorderWidth: diBorderWidth ?? this.diBorderWidth,
      diBorderColorValue: diBorderColorValue ?? this.diBorderColorValue,
      diGlowEnabled: diGlowEnabled ?? this.diGlowEnabled,
      diGlowIntensityPct: diGlowIntensityPct ?? this.diGlowIntensityPct,
      diGlowColorValue: diGlowColorValue ?? this.diGlowColorValue,
      diCoverShape: diCoverShape ?? this.diCoverShape,
      diCompactWidthDp: diCompactWidthDp ?? this.diCompactWidthDp,
      diCompactHeightDp: diCompactHeightDp ?? this.diCompactHeightDp,
      diCompactContent: diCompactContent ?? this.diCompactContent,
      diMatchLyricsWithCamera: diMatchLyricsWithCamera ?? this.diMatchLyricsWithCamera,
      diCameraGapDp: diCameraGapDp ?? this.diCameraGapDp,
      diEqStyle: diEqStyle ?? this.diEqStyle,
      diEqColorValue: diEqColorValue ?? this.diEqColorValue,
      diExpandedLayout: diExpandedLayout ?? this.diExpandedLayout,
      diExpandedWidthDp: diExpandedWidthDp ?? this.diExpandedWidthDp,
      diExpandedMatchCorner: diExpandedMatchCorner ?? this.diExpandedMatchCorner,
      diExpandedCoverPct: diExpandedCoverPct ?? this.diExpandedCoverPct,
      diExpandedTextPct: diExpandedTextPct ?? this.diExpandedTextPct,
      diAutoCollapseSec: diAutoCollapseSec ?? this.diAutoCollapseSec,
      diTapAction: diTapAction ?? this.diTapAction,
      diLongPressAction: diLongPressAction ?? this.diLongPressAction,
      diHorizontalAlign: diHorizontalAlign ?? this.diHorizontalAlign,
      diHorizontalShiftDp: diHorizontalShiftDp ?? this.diHorizontalShiftDp,
      diTopGapDp: diTopGapDp ?? this.diTopGapDp,
      diMatchFrontCamera: diMatchFrontCamera ?? this.diMatchFrontCamera,
      pinnedWidgetSize: pinnedWidgetSize ?? this.pinnedWidgetSize,
      autoDownloadLiked: autoDownloadLiked ?? this.autoDownloadLiked,
      songCacheEnabled: songCacheEnabled ?? this.songCacheEnabled,
      songCacheLimitMb: songCacheLimitMb ?? this.songCacheLimitMb,
      imageCacheLimitMb: imageCacheLimitMb ?? this.imageCacheLimitMb,
      mergeYtmHistory: mergeYtmHistory ?? this.mergeYtmHistory,
      crashReportMode: crashReportMode ?? this.crashReportMode,
      notifyUpdates: notifyUpdates ?? this.notifyUpdates,
      dismissedUpdateBuildCode: dismissedUpdateBuildCode ?? this.dismissedUpdateBuildCode,
      installClientId: installClientId ?? this.installClientId,
      customServerUrl: customServerUrl ?? this.customServerUrl,
    );
  }
}

class SettingsNotifier extends StateNotifier<AppSettingsState> {
  final SharedPreferences _prefs;

  static List<double> _loadEqBands(SharedPreferences prefs) {
    final raw = prefs.getStringList('eq_bands');
    if (raw == null || raw.length != 5) return const [0.0, 0.0, 0.0, 0.0, 0.0];
    return raw.map((e) => (double.tryParse(e) ?? 0.0).clamp(-12.5, 12.5)).toList();
  }

  static List<String> _loadLyricsOrder(SharedPreferences prefs) {
    final raw = prefs.getStringList('lyrics_source_order');
    if (raw == null || raw.isEmpty) {
      return const ['Auto Terbaik', 'Archys Sync', 'LRCLIB Sync', 'YouTube Music'];
    }
    return raw;
  }

  static Map<String, List<double>> _loadCustomEqPresets(SharedPreferences prefs) {
    try {
      final raw = prefs.getString('eq_custom_presets');
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final out = <String, List<double>>{};
      decoded.forEach((key, val) {
        if (val is List && val.length == 5) {
          out[key.toString()] = val
              .map((n) => ((n as num?)?.toDouble() ?? 0.0).clamp(-12.5, 12.5))
              .toList();
        }
      });
      return out;
    } catch (_) {
      return const {};
    }
  }

  static String _loadOrCreateInstallClientId(SharedPreferences prefs) {
    final existing = (prefs.getString('install_client_id') ?? '').trim();
    if (RegExp(r'^[A-Za-z0-9_-]{8,64}$').hasMatch(existing)) {
      return existing;
    }
    final rng = Random.secure();
    const chars = '0123456789abcdef';
    final buf = StringBuffer('arc_');
    for (var i = 0; i < 20; i++) {
      buf.write(chars[rng.nextInt(chars.length)]);
    }
    final id = buf.toString();
    prefs.setString('install_client_id', id);
    return id;
  }

  SettingsNotifier(this._prefs)
      : super(
          AppSettingsState(
            audioQuality: AudioQuality.fromString(_prefs.getString('audio_quality')),
            dynamicAlbumColors: _prefs.getBool('dynamic_colors') ?? true,
            autoRadio: _prefs.getBool('auto_radio') ?? true,
            appearanceStyle: AppAppearanceStyle.fromString(_prefs.getString('appearance_style')),
            liquidGlassOpacity: _loadCalibratedGlassOpacity(_prefs),
            themePreference: AppThemePreference.fromString(_prefs.getString('theme_preference')),
            playerBackgroundStyle: PlayerBackgroundStyle.fromString(
              _prefs.getString('player_bg_style'),
            ),
            miniPlayerBackgroundStyle: MiniPlayerBackgroundStyle.fromString(
              _prefs.getString('mini_player_bg_style'),
              fallbackDynamic: _prefs.getBool('mini_player_dynamic_bg') ?? false,
            ),
            miniPlayerDynamicBg: (_prefs.getString('mini_player_bg_style') ?? 'blur') != 'blur',
            sliderStyle: PlayerSliderStyle.fromString(_prefs.getString('slider_style')),
            autoSkipOnError: _prefs.getBool('auto_skip_error') ?? false,
            persistentQueue: _prefs.getBool('persistent_queue') ?? true,
            appLanguage: AppLanguageOption.fromString(_prefs.getString('app_language')),
            lyricsOffsetMs: (_prefs.getInt('lyrics_offset_ms') ?? 0).clamp(-3000, 3000),
            showIntervalIndicator: _prefs.getBool('lyrics_interval_indicator') ?? true,
            aiTranslateLyrics: _prefs.getBool('lyrics_ai_translate') ?? false,
            agentPositionSync: _prefs.getBool('lyrics_agent_sync') ?? false,
            romanizeLyrics: _prefs.getBool('lyrics_romanize') ?? true,
            lyricsSourceName: _prefs.getString('lyrics_source_name') ?? 'Auto Terbaik',
            defaultSleepMinutes: (_prefs.getInt('default_sleep_minutes') ?? 30).clamp(5, 120),
            pauseWatchHistory: _prefs.getBool('pause_watch_history') ?? false,
            pauseSearchHistory: _prefs.getBool('pause_search_history') ?? false,
            androidAutoEnabled: _prefs.getBool('android_auto_enabled') ?? true,
            spotifyConnected: _prefs.getBool('spotify_connected') ?? false,
            spotifyDisplayName: _prefs.getString('spotify_display_name') ?? '',
            eqEnabled: _prefs.getBool('eq_enabled') ?? false,
            eqPreset: _prefs.getString('eq_preset') ?? 'Datar',
            eqBands: _loadEqBands(_prefs),
            customEqPresets: _loadCustomEqPresets(_prefs),
            eqHeadphoneProfile: _prefs.getString('eq_headphone_profile') ?? 'Bawaan',
            showStreakOnHome: _prefs.getBool('show_streak_home') ?? true,
            dynamicIslandEnabled: _prefs.getBool('dynamic_island_enabled') ?? false,
            dynamicIslandAlwaysVisible:
                _prefs.getBool('dynamic_island_always_visible') ?? true,
            dynamicIslandSystemOverlay:
                _prefs.getBool('dynamic_island_system_overlay') ?? true,
            dynamicIslandPosition:
                _prefs.getString('dynamic_island_position') ?? 'below',
            lockScreenLyricsEnabled:
                _prefs.getBool('lock_screen_lyrics_enabled') ?? false,
            hapticsEnabled: _prefs.getBool('haptics_enabled') ?? true,
            appIconKey: _prefs.getString('app_icon_key') ?? 'malam',
            dynamicIslandPreset: DynamicIslandPreset.fromString(
              _prefs.getString('dynamic_island_preset'),
            ),
            dynamicIslandAccentValue:
                _prefs.getInt('dynamic_island_accent_value') ?? 0,
            dynamicIslandScale:
                (_prefs.getDouble('dynamic_island_scale') ?? 1.0).clamp(0.8, 1.25),
            dynamicIslandYOffset:
                (_prefs.getDouble('dynamic_island_y_offset') ?? 0.0).clamp(-12.0, 36.0),
            dynamicIslandShowLyrics:
                _prefs.getBool('dynamic_island_show_lyrics') ?? true,
            chordsEnabled: _prefs.getBool('chords_enabled') ?? false,
            chordMode: _prefs.getString('chord_mode') ?? 'easy',
            chordTranspose: (_prefs.getInt('chord_transpose') ?? 0).clamp(-6, 6),
            chordCapo: (_prefs.getInt('chord_capo') ?? 1).clamp(0, 7),
            glassBlurEnabled: _prefs.getBool('glass_blur_enabled') ?? true,
            glassLensEnabled: _prefs.getBool('glass_lens_enabled') ?? true,
            collapseNavOnScroll: _prefs.getBool('collapse_nav_on_scroll') ?? true,
            iosAnimationsEnabled: _prefs.getBool('ios_animations_enabled') ?? true,
            highRefreshRate: _prefs.getBool('high_refresh_rate') ?? true,
            landscapeScale: _prefs.getBool('landscape_scale') ?? false,
            skipSilence: _prefs.getBool('skip_silence') ?? false,
            autoResumeInterruption:
                _prefs.getBool('auto_resume_interruption') ?? true,
            crossfadeSeconds:
                (_prefs.getDouble('crossfade_seconds') ?? 0.0).clamp(0.0, 12.0),
            gaplessPlayback: _prefs.getBool('gapless_playback') ?? true,
            automixEnabled: _prefs.getBool('automix_enabled') ?? false,
            bitPerfectUsbDac: _prefs.getBool('bit_perfect_usb_dac') ?? false,
            eqPreampDb: (_prefs.getDouble('eq_preamp_db') ?? 0.0).clamp(0.0, 12.0),
            bassBoostLevel:
                (_prefs.getDouble('eq_bass_boost') ?? 0.0).clamp(0.0, 1.0),
            virtualizerLevel:
                (_prefs.getDouble('eq_virtualizer') ?? 0.0).clamp(0.0, 1.0),
            syllableLyricsEnabled:
                _prefs.getBool('lyrics_syllable_enabled') ?? true,
            lastFmEnabled: _prefs.getBool('lastfm_enabled') ?? false,
            lastFmApiKey: _prefs.getString('lastfm_api_key') ?? '',
            lastFmApiSecret: _prefs.getString('lastfm_api_secret') ?? '',
            lastFmUsername: _prefs.getString('lastfm_username') ?? '',
            lastFmSessionKey: _prefs.getString('lastfm_session_key') ?? '',
            listenBrainzEnabled:
                _prefs.getBool('listenbrainz_enabled') ?? false,
            listenBrainzToken: _prefs.getString('listenbrainz_token') ?? '',
            discordRpcEnabled: _prefs.getBool('discord_rpc_enabled') ?? false,
            discordUserToken: _prefs.getString('discord_user_token') ?? '',
            contentLanguage: _prefs.getString('content_language') ?? 'id',
            contentRegion: _prefs.getString('content_region') ?? 'ID',
            hideExplicitContent: _prefs.getBool('hide_explicit_content') ?? false,
            hideMusicVideos: _prefs.getBool('hide_music_videos') ?? false,
            hideVideosInSearch: _prefs.getBool('hide_videos_in_search') ?? false,
            preferAudioVersion: _prefs.getBool('prefer_audio_version') ?? true,
            hideYouTubeShorts: _prefs.getBool('hide_youtube_shorts') ?? true,
            startTab: _prefs.getString('start_tab') ?? 'home',
            libraryStartTab: _prefs.getString('library_start_tab') ?? 'all',
            playlistInsertPosition:
                _prefs.getString('playlist_insert_position') ?? 'top',
            topSongsCount: (_prefs.getInt('top_songs_count') ?? 50).clamp(10, 100),
            topSongsPlaylistEnabled:
                _prefs.getBool('top_songs_playlist_enabled') ?? true,
            trackSwipeGesture: _prefs.getBool('track_swipe_gesture') ?? true,
            swipeToRemoveFromPlaylist:
                _prefs.getBool('swipe_to_remove_from_playlist') ?? true,
            showArtistDescription:
                _prefs.getBool('show_artist_description') ?? true,
            openYtLinksInApp: _prefs.getBool('open_yt_links_in_app') ?? true,
            cellularAudioQuality: AudioQuality.fromString(
              _prefs.getString('cellular_audio_quality') ?? 'medium',
            ),
            downloadAudioQuality: AudioQuality.fromString(
              _prefs.getString('download_audio_quality') ?? 'hires',
            ),
            dataSaverMode: _prefs.getBool('data_saver_mode') ?? false,
            normalizeVolume: _prefs.getBool('normalize_volume') ?? true,
            normalizeTargetLufs: _prefs.getString('normalize_target_lufs') ?? 'normal',
            disableEqOnPhoneSpeaker:
                _prefs.getBool('disable_eq_phone_speaker') ?? false,
            audioOutputPrecision:
                _prefs.getString('audio_output_precision') ?? '24bit',
            autoAddQueueTracks: _prefs.getBool('auto_add_queue_tracks') ?? true,
            noRepeatsInAutoplay: _prefs.getBool('no_repeats_in_autoplay') ?? true,
            noDuplicatesInQueue: _prefs.getBool('no_duplicates_in_queue') ?? true,
            doubleTapSeekSec:
                (_prefs.getInt('double_tap_seek_sec') ?? 10).clamp(5, 30),
            shufflePersists: _prefs.getBool('shuffle_persists') ?? true,
            autoSleepEnabled: _prefs.getBool('auto_sleep_enabled') ?? false,
            autoSleepSchedule:
                _prefs.getString('auto_sleep_schedule') ?? '22:00 - 06:00',
            sleepWaitTrackEnd: _prefs.getBool('sleep_wait_track_end') ?? false,
            sleepFadeOut: _prefs.getBool('sleep_fade_out') ?? true,
            scheduledAlarmsJson:
                _prefs.getString('scheduled_alarms_json') ?? '[]',
            resumeOnBluetooth: _prefs.getBool('resume_on_bluetooth') ?? false,
            stopOnAppClose: _prefs.getBool('stop_on_app_close') ?? false,
            pauseAtZeroVolume: _prefs.getBool('pause_at_zero_volume') ?? false,
            keepPlayingWhileGaming:
                _prefs.getBool('keep_playing_while_gaming') ?? true,
            keepScreenOn: _prefs.getBool('keep_screen_on') ?? false,
            videoModeDefault: _prefs.getBool('video_mode_default') ?? false,
            playVideoResultsAsVideo:
                _prefs.getBool('play_video_results_as_video') ?? true,
            performanceMode: _prefs.getString('performance_mode') ?? 'auto',
            perfSparklesEnabled: _prefs.getBool('perf_sparkles_enabled') ?? true,
            perfMeshPlayerEnabled:
                _prefs.getBool('perf_mesh_player_enabled') ?? true,
            perfCoverPreloadEnabled:
                _prefs.getBool('perf_cover_preload_enabled') ?? true,
            perfVinylSpinEnabled: _prefs.getBool('perf_vinyl_spin_enabled') ?? true,
            perfLastBenchmarkFps:
                _prefs.getDouble('perf_last_benchmark_fps') ?? 0.0,
            perfLastBenchmarkSummary:
                _prefs.getString('perf_last_benchmark_summary') ?? '',
            lyricsSourceOrder: _loadLyricsOrder(_prefs),
            lyricsFontSize:
                (_prefs.getDouble('lyrics_font_size') ?? 24.0).clamp(16.0, 36.0),
            lyricsLineSpacing:
                (_prefs.getDouble('lyrics_line_spacing') ?? 1.2).clamp(1.0, 1.8),
            lyricsAlignment: _prefs.getString('lyrics_alignment') ?? 'left',
            lyricsBlurOtherLines:
                _prefs.getBool('lyrics_blur_other_lines') ?? true,
            lyricsSingerPositionSync:
                _prefs.getBool('lyrics_singer_position_sync') ?? true,
            lyricsTapToSeek: _prefs.getBool('lyrics_tap_to_seek') ?? true,
            lyricsAutoScroll: _prefs.getBool('lyrics_auto_scroll') ?? true,
            lyricsHideStatusBarFullscreen:
                _prefs.getBool('lyrics_hide_status_fullscreen') ?? true,
            lyricsMiniOnPlayer: _prefs.getBool('lyrics_mini_on_player') ?? true,
            diStyleMode: _prefs.getString('di_style_mode') ?? 'kapsul',
            diCornerRadiusPct:
                (_prefs.getInt('di_corner_radius_pct') ?? 100).clamp(0, 100),
            diOpacityPct: (_prefs.getInt('di_opacity_pct') ?? 100).clamp(20, 100),
            diTextColorValue: _prefs.getInt('di_text_color_value') ?? 0,
            diBorderWidth:
                (_prefs.getDouble('di_border_width') ?? 0.8).clamp(0.0, 3.0),
            diBorderColorValue: _prefs.getInt('di_border_color_value') ?? 0,
            diGlowEnabled: _prefs.getBool('di_glow_enabled') ?? true,
            diGlowIntensityPct:
                (_prefs.getInt('di_glow_intensity_pct') ?? 60).clamp(0, 100),
            diGlowColorValue: _prefs.getInt('di_glow_color_value') ?? 0,
            diCoverShape: _prefs.getString('di_cover_shape') ?? 'bulat',
            diCompactWidthDp:
                (_prefs.getInt('di_compact_width_dp') ?? 190).clamp(140, 280),
            diCompactHeightDp:
                (_prefs.getInt('di_compact_height_dp') ?? 38).clamp(28, 56),
            diCompactContent: _prefs.getString('di_compact_content') ?? 'lengkap',
            diMatchLyricsWithCamera:
                _prefs.getBool('di_match_lyrics_camera') ?? true,
            diCameraGapDp: (_prefs.getInt('di_camera_gap_dp') ?? 36).clamp(16, 72),
            diEqStyle: _prefs.getString('di_eq_style') ?? 'gelombang',
            diEqColorValue: _prefs.getInt('di_eq_color_value') ?? 0,
            diExpandedLayout:
                _prefs.getString('di_expanded_layout') ?? 'standar',
            diExpandedWidthDp:
                (_prefs.getInt('di_expanded_width_dp') ?? 360).clamp(280, 400),
            diExpandedMatchCorner:
                _prefs.getBool('di_expanded_match_corner') ?? true,
            diExpandedCoverPct:
                (_prefs.getInt('di_expanded_cover_pct') ?? 100).clamp(60, 130),
            diExpandedTextPct:
                (_prefs.getInt('di_expanded_text_pct') ?? 100).clamp(75, 125),
            diAutoCollapseSec:
                (_prefs.getInt('di_auto_collapse_sec') ?? 4).clamp(0, 15),
            diTapAction: _prefs.getString('di_tap_action') ?? 'perluas',
            diLongPressAction:
                _prefs.getString('di_long_press_action') ?? 'buka_pemutar',
            diHorizontalAlign:
                _prefs.getString('di_horizontal_align') ?? 'tengah',
            diHorizontalShiftDp:
                (_prefs.getDouble('di_horizontal_shift_dp') ?? 0.0)
                    .clamp(-60.0, 60.0),
            diTopGapDp: (_prefs.getDouble('di_top_gap_dp') ?? 6.0).clamp(0.0, 48.0),
            diMatchFrontCamera: _prefs.getBool('di_match_front_camera') ?? false,
            pinnedWidgetSize: _prefs.getString('pinned_widget_size') ?? '4x2',
            autoDownloadLiked: _prefs.getBool('auto_download_liked') ?? false,
            songCacheEnabled: _prefs.getBool('song_cache_enabled') ?? true,
            songCacheLimitMb:
                (_prefs.getInt('song_cache_limit_mb') ?? 1126).clamp(128, 8192),
            imageCacheLimitMb:
                (_prefs.getInt('image_cache_limit_mb') ?? 537).clamp(64, 2048),
            mergeYtmHistory: _prefs.getBool('merge_ytm_history') ?? true,
            crashReportMode: _prefs.getString('crash_report_mode') ?? 'ask',
            notifyUpdates: _prefs.getBool('notify_updates') ?? true,
            dismissedUpdateBuildCode: _prefs.getInt('dismissed_update_build_code') ?? 0,
            installClientId: _loadOrCreateInstallClientId(_prefs),
            customServerUrl: _loadSanitizedCustomServerUrl(_prefs),
          ),
        );

  static String _loadSanitizedCustomServerUrl(SharedPreferences prefs) {
    final raw = (prefs.getString('custom_server_url') ?? '').trim();
    if (raw.isEmpty || raw.contains('de1.bot-hosting.cloud')) {
      if (raw.isNotEmpty) prefs.remove('custom_server_url');
      return '';
    }
    return AppConfig.sanitizeCompiledUrl(raw);
  }

  static double _loadCalibratedGlassOpacity(SharedPreferences prefs) {
    final stored = prefs.getDouble('liquid_glass_opacity');
    final migratedV6 = prefs.getBool('glass_crystal_v6_migrated') ?? false;
    if (!migratedV6) {
      prefs.setBool('glass_crystal_v6_migrated', true);
      if (stored == null || (stored - 0.78).abs() < 0.02 || stored < 0.15) {
        prefs.setDouble('liquid_glass_opacity', 0.48);
        return 0.48;
      }
    }
    return (stored ?? 0.48).clamp(0.0, 1.0);
  }

  Future<void> setNotifyUpdates(bool enabled) async {
    await _prefs.setBool('notify_updates', enabled);
    state = state.copyWith(notifyUpdates: enabled);
  }

  Future<void> setDismissedUpdateBuildCode(int buildCode) async {
    await _prefs.setInt('dismissed_update_build_code', buildCode);
    state = state.copyWith(dismissedUpdateBuildCode: buildCode);
  }

  Future<void> setAppearanceStyle(AppAppearanceStyle style) async {
    await _prefs.setString('appearance_style', style.key);
    state = state.copyWith(appearanceStyle: style);
  }

  Future<void> setLiquidGlassOpacity(double opacity) async {
    final clamped = opacity.clamp(0.0, 1.0);
    await _prefs.setDouble('liquid_glass_opacity', clamped);
    state = state.copyWith(liquidGlassOpacity: clamped);
  }

  Future<void> setThemePreference(AppThemePreference pref) async {
    await _prefs.setString('theme_preference', pref.key);
    state = state.copyWith(themePreference: pref);
  }

  Future<void> setAudioQuality(AudioQuality quality) async {
    await _prefs.setString('audio_quality', quality.apiValue);
    state = state.copyWith(audioQuality: quality);
  }

  Future<void> setDynamicColors(bool enabled) async {
    await _prefs.setBool('dynamic_colors', enabled);
    state = state.copyWith(dynamicAlbumColors: enabled);
  }

  Future<void> setAutoRadio(bool enabled) async {
    await _prefs.setBool('auto_radio', enabled);
    state = state.copyWith(autoRadio: enabled);
  }

  Future<void> setPlayerBackgroundStyle(PlayerBackgroundStyle style) async {
    await _prefs.setString('player_bg_style', style.key);
    state = state.copyWith(playerBackgroundStyle: style);
  }

  Future<void> setMiniPlayerBackgroundStyle(MiniPlayerBackgroundStyle style) async {
    await _prefs.setString('mini_player_bg_style', style.key);
    await _prefs.setBool('mini_player_dynamic_bg', style != MiniPlayerBackgroundStyle.blur);
    state = state.copyWith(
      miniPlayerBackgroundStyle: style,
      miniPlayerDynamicBg: style != MiniPlayerBackgroundStyle.blur,
    );
  }

  Future<void> setMiniPlayerDynamicBg(bool enabled) async {
    final style = enabled ? MiniPlayerBackgroundStyle.dynamic : MiniPlayerBackgroundStyle.blur;
    await setMiniPlayerBackgroundStyle(style);
  }

  Future<void> setSliderStyle(PlayerSliderStyle style) async {
    await _prefs.setString('slider_style', style.key);
    state = state.copyWith(sliderStyle: style);
  }

  Future<void> setAutoSkipOnError(bool enabled) async {
    await _prefs.setBool('auto_skip_error', enabled);
    state = state.copyWith(autoSkipOnError: enabled);
  }

  Future<void> setPersistentQueue(bool enabled) async {
    await _prefs.setBool('persistent_queue', enabled);
    if (!enabled) {
      await _prefs.remove('persisted_queue_v1');
    }
    state = state.copyWith(persistentQueue: enabled);
  }

  Future<void> setAppLanguage(AppLanguageOption lang) async {
    await _prefs.setString('app_language', lang.code);
    state = state.copyWith(appLanguage: lang);
  }

  Future<void> setLyricsOffsetMs(int offsetMs) async {
    final clamped = offsetMs.clamp(-3000, 3000);
    await _prefs.setInt('lyrics_offset_ms', clamped);
    state = state.copyWith(lyricsOffsetMs: clamped);
  }

  Future<void> setShowIntervalIndicator(bool enabled) async {
    await _prefs.setBool('lyrics_interval_indicator', enabled);
    state = state.copyWith(showIntervalIndicator: enabled);
  }

  Future<void> setAiTranslateLyrics(bool enabled) async {
    await _prefs.setBool('lyrics_ai_translate', enabled);
    state = state.copyWith(aiTranslateLyrics: enabled);
  }

  Future<void> setAgentPositionSync(bool enabled) async {
    await _prefs.setBool('lyrics_agent_sync', enabled);
    state = state.copyWith(agentPositionSync: enabled);
  }

  Future<void> setRomanizeLyrics(bool enabled) async {
    await _prefs.setBool('lyrics_romanize', enabled);
    state = state.copyWith(romanizeLyrics: enabled);
  }

  Future<void> setLyricsSourceName(String name) async {
    await _prefs.setString('lyrics_source_name', name);
    state = state.copyWith(lyricsSourceName: name);
  }

  Future<void> setDefaultSleepMinutes(int minutes) async {
    final clamped = minutes.clamp(5, 120);
    await _prefs.setInt('default_sleep_minutes', clamped);
    state = state.copyWith(defaultSleepMinutes: clamped);
  }

  Future<void> setPauseWatchHistory(bool enabled) async {
    await _prefs.setBool('pause_watch_history', enabled);
    state = state.copyWith(pauseWatchHistory: enabled);
  }

  Future<void> setPauseSearchHistory(bool enabled) async {
    await _prefs.setBool('pause_search_history', enabled);
    state = state.copyWith(pauseSearchHistory: enabled);
  }

  Future<void> setAndroidAutoEnabled(bool enabled) async {
    await _prefs.setBool('android_auto_enabled', enabled);
    state = state.copyWith(androidAutoEnabled: enabled);
  }

  Future<void> setSpotifyConnection({required bool connected, String displayName = ''}) async {
    await _prefs.setBool('spotify_connected', connected);
    await _prefs.setString('spotify_display_name', displayName);
    state = state.copyWith(spotifyConnected: connected, spotifyDisplayName: displayName);
  }

  Future<void> setEqEnabled(bool enabled) async {
    await _prefs.setBool('eq_enabled', enabled);
    state = state.copyWith(eqEnabled: enabled);
  }

  Future<void> setEqPreset(String preset, List<double> bands) async {
    final clamped = bands.map((b) => b.clamp(-12.5, 12.5)).toList();
    final shouldEnable = preset == 'Datar' ? state.eqEnabled : true;
    await _prefs.setString('eq_preset', preset);
    await _prefs.setStringList('eq_bands', clamped.map((b) => b.toStringAsFixed(1)).toList());
    if (shouldEnable != state.eqEnabled) {
      await _prefs.setBool('eq_enabled', shouldEnable);
    }
    state = state.copyWith(eqEnabled: shouldEnable, eqPreset: preset, eqBands: clamped);
  }

  Future<void> setEqBand(int index, double value) async {
    if (index < 0 || index >= 5) return;
    final next = List<double>.from(state.eqBands);
    next[index] = value.clamp(-12.5, 12.5);
    await _prefs.setString('eq_preset', 'Kustom');
    await _prefs.setStringList('eq_bands', next.map((b) => b.toStringAsFixed(1)).toList());
    if (!state.eqEnabled) {
      await _prefs.setBool('eq_enabled', true);
    }
    state = state.copyWith(eqEnabled: true, eqPreset: 'Kustom', eqBands: next);
  }

  Future<void> saveCustomEqPreset(String name, List<double> bands) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || bands.length != 5) return;
    final clamped = bands.map((b) => b.clamp(-12.5, 12.5)).toList();
    final updated = Map<String, List<double>>.from(state.customEqPresets)
      ..[cleanName] = clamped;
    await _prefs.setString('eq_custom_presets', jsonEncode(updated));
    await _prefs.setString('eq_preset', cleanName);
    await _prefs.setStringList('eq_bands', clamped.map((b) => b.toStringAsFixed(1)).toList());
    await _prefs.setBool('eq_enabled', true);
    state = state.copyWith(
      eqEnabled: true,
      customEqPresets: updated,
      eqPreset: cleanName,
      eqBands: clamped,
    );
  }

  Future<void> deleteCustomEqPreset(String name) async {
    if (!state.customEqPresets.containsKey(name)) return;
    final updated = Map<String, List<double>>.from(state.customEqPresets)..remove(name);
    await _prefs.setString('eq_custom_presets', jsonEncode(updated));
    state = state.copyWith(
      customEqPresets: updated,
      eqPreset: state.eqPreset == name ? 'Kustom' : state.eqPreset,
    );
  }

  Future<void> setEqHeadphoneProfile(String profile) async {
    await _prefs.setString('eq_headphone_profile', profile);
    state = state.copyWith(eqHeadphoneProfile: profile);
  }

  Future<void> setShowStreakOnHome(bool enabled) async {
    await _prefs.setBool('show_streak_home', enabled);
    state = state.copyWith(showStreakOnHome: enabled);
  }

  Future<void> setDynamicIslandEnabled(bool enabled) async {
    await _prefs.setBool('dynamic_island_enabled', enabled);
    state = state.copyWith(dynamicIslandEnabled: enabled);
  }

  Future<void> setDynamicIslandAlwaysVisible(bool enabled) async {
    await _prefs.setBool('dynamic_island_always_visible', enabled);
    state = state.copyWith(dynamicIslandAlwaysVisible: enabled);
  }

  Future<void> setDynamicIslandSystemOverlay(bool enabled) async {
    await _prefs.setBool('dynamic_island_system_overlay', enabled);
    state = state.copyWith(dynamicIslandSystemOverlay: enabled);
  }

  Future<void> setDynamicIslandPosition(String position) async {
    final normalized = position == 'notch' ? 'notch' : 'below';
    await _prefs.setString('dynamic_island_position', normalized);
    state = state.copyWith(dynamicIslandPosition: normalized);
  }

  Future<void> setLockScreenLyricsEnabled(bool enabled) async {
    await _prefs.setBool('lock_screen_lyrics_enabled', enabled);
    state = state.copyWith(lockScreenLyricsEnabled: enabled);
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    await _prefs.setBool('haptics_enabled', enabled);
    state = state.copyWith(hapticsEnabled: enabled);
  }

  Future<void> setAppIconKey(String key) async {
    await _prefs.setString('app_icon_key', key);
    state = state.copyWith(appIconKey: key);
  }

  Future<void> setDynamicIslandPreset(DynamicIslandPreset preset) async {
    await _prefs.setString('dynamic_island_preset', preset.key);
    state = state.copyWith(dynamicIslandPreset: preset);
  }

  Future<void> setDynamicIslandAccentValue(int colorValue) async {
    await _prefs.setInt('dynamic_island_accent_value', colorValue);
    state = state.copyWith(dynamicIslandAccentValue: colorValue);
  }

  Future<void> setDynamicIslandScale(double scale) async {
    final clamped = scale.clamp(0.8, 1.25);
    await _prefs.setDouble('dynamic_island_scale', clamped);
    state = state.copyWith(dynamicIslandScale: clamped);
  }

  Future<void> setDynamicIslandYOffset(double offset) async {
    final clamped = offset.clamp(-12.0, 36.0);
    await _prefs.setDouble('dynamic_island_y_offset', clamped);
    state = state.copyWith(dynamicIslandYOffset: clamped);
  }

  Future<void> setDynamicIslandShowLyrics(bool enabled) async {
    await _prefs.setBool('dynamic_island_show_lyrics', enabled);
    state = state.copyWith(dynamicIslandShowLyrics: enabled);
  }

  Future<void> setChordsEnabled(bool enabled) async {
    await _prefs.setBool('chords_enabled', enabled);
    state = state.copyWith(chordsEnabled: enabled);
  }

  Future<void> setChordMode(String mode) async {
    await _prefs.setString('chord_mode', mode);
    state = state.copyWith(chordMode: mode);
  }

  Future<void> setChordTranspose(int transpose) async {
    final clamped = transpose.clamp(-6, 6);
    await _prefs.setInt('chord_transpose', clamped);
    state = state.copyWith(chordTranspose: clamped);
  }

  Future<void> setChordCapo(int capo) async {
    final clamped = capo.clamp(0, 7);
    await _prefs.setInt('chord_capo', clamped);
    state = state.copyWith(chordCapo: clamped);
  }

  Future<void> setGlassBlurEnabled(bool enabled) async {
    await _prefs.setBool('glass_blur_enabled', enabled);
    state = state.copyWith(glassBlurEnabled: enabled);
  }

  Future<void> setGlassLensEnabled(bool enabled) async {
    await _prefs.setBool('glass_lens_enabled', enabled);
    state = state.copyWith(glassLensEnabled: enabled);
  }

  Future<void> setCollapseNavOnScroll(bool enabled) async {
    await _prefs.setBool('collapse_nav_on_scroll', enabled);
    state = state.copyWith(collapseNavOnScroll: enabled);
  }

  Future<void> setIosAnimationsEnabled(bool enabled) async {
    await _prefs.setBool('ios_animations_enabled', enabled);
    state = state.copyWith(iosAnimationsEnabled: enabled);
  }

  Future<void> setHighRefreshRate(bool enabled) async {
    await _prefs.setBool('high_refresh_rate', enabled);
    state = state.copyWith(highRefreshRate: enabled);
  }

  Future<void> setLandscapeScale(bool enabled) async {
    await _prefs.setBool('landscape_scale', enabled);
    state = state.copyWith(landscapeScale: enabled);
  }

  Future<void> setSkipSilence(bool enabled) async {
    await _prefs.setBool('skip_silence', enabled);
    state = state.copyWith(skipSilence: enabled);
  }

  Future<void> setAutoResumeInterruption(bool enabled) async {
    await _prefs.setBool('auto_resume_interruption', enabled);
    state = state.copyWith(autoResumeInterruption: enabled);
  }

  Future<void> setCrossfadeSeconds(double seconds) async {
    final clamped = seconds.clamp(0.0, 12.0);
    await _prefs.setDouble('crossfade_seconds', clamped);
    state = state.copyWith(crossfadeSeconds: clamped);
  }

  Future<void> setGaplessPlayback(bool enabled) async {
    await _prefs.setBool('gapless_playback', enabled);
    state = state.copyWith(gaplessPlayback: enabled);
  }

  Future<void> setAutomixEnabled(bool enabled) async {
    await _prefs.setBool('automix_enabled', enabled);
    state = state.copyWith(automixEnabled: enabled);
  }

  Future<void> setBitPerfectUsbDac(bool enabled) async {
    await _prefs.setBool('bit_perfect_usb_dac', enabled);
    state = state.copyWith(bitPerfectUsbDac: enabled);
  }

  Future<void> setEqPreampDb(double db) async {
    final clamped = db.clamp(0.0, 12.0);
    await _prefs.setDouble('eq_preamp_db', clamped);
    state = state.copyWith(eqPreampDb: clamped);
  }

  Future<void> setBassBoostLevel(double level) async {
    final clamped = level.clamp(0.0, 1.0);
    await _prefs.setDouble('eq_bass_boost', clamped);
    state = state.copyWith(bassBoostLevel: clamped);
  }

  Future<void> setVirtualizerLevel(double level) async {
    final clamped = level.clamp(0.0, 1.0);
    await _prefs.setDouble('eq_virtualizer', clamped);
    state = state.copyWith(virtualizerLevel: clamped);
  }

  Future<void> setSyllableLyricsEnabled(bool enabled) async {
    await _prefs.setBool('lyrics_syllable_enabled', enabled);
    state = state.copyWith(syllableLyricsEnabled: enabled);
  }

  Future<void> setLastFmCredentials({
    required bool enabled,
    required String apiKey,
    required String apiSecret,
    required String username,
    required String sessionKey,
  }) async {
    await _prefs.setBool('lastfm_enabled', enabled);
    await _prefs.setString('lastfm_api_key', apiKey);
    await _prefs.setString('lastfm_api_secret', apiSecret);
    await _prefs.setString('lastfm_username', username);
    await _prefs.setString('lastfm_session_key', sessionKey);
    state = state.copyWith(
      lastFmEnabled: enabled,
      lastFmApiKey: apiKey,
      lastFmApiSecret: apiSecret,
      lastFmUsername: username,
      lastFmSessionKey: sessionKey,
    );
  }

  Future<void> setListenBrainzConfig({
    required bool enabled,
    required String token,
  }) async {
    await _prefs.setBool('listenbrainz_enabled', enabled);
    await _prefs.setString('listenbrainz_token', token);
    state = state.copyWith(
      listenBrainzEnabled: enabled,
      listenBrainzToken: token,
    );
  }

  Future<void> setDiscordRpcConfig({
    required bool enabled,
    required String token,
  }) async {
    await _prefs.setBool('discord_rpc_enabled', enabled);
    await _prefs.setString('discord_user_token', token);
    state = state.copyWith(
      discordRpcEnabled: enabled,
      discordUserToken: token,
    );
  }

  // ── Umum Setters ──
  Future<void> setContentLanguage(String lang) async {
    await _prefs.setString('content_language', lang);
    state = state.copyWith(contentLanguage: lang);
  }

  Future<void> setContentRegion(String region) async {
    await _prefs.setString('content_region', region);
    state = state.copyWith(contentRegion: region);
  }

  Future<void> setHideExplicitContent(bool v) async {
    await _prefs.setBool('hide_explicit_content', v);
    state = state.copyWith(hideExplicitContent: v);
  }

  Future<void> setHideMusicVideos(bool v) async {
    await _prefs.setBool('hide_music_videos', v);
    state = state.copyWith(hideMusicVideos: v);
  }

  Future<void> setHideVideosInSearch(bool v) async {
    await _prefs.setBool('hide_videos_in_search', v);
    state = state.copyWith(hideVideosInSearch: v);
  }

  Future<void> setPreferAudioVersion(bool v) async {
    await _prefs.setBool('prefer_audio_version', v);
    state = state.copyWith(preferAudioVersion: v);
  }

  Future<void> setHideYouTubeShorts(bool v) async {
    await _prefs.setBool('hide_youtube_shorts', v);
    state = state.copyWith(hideYouTubeShorts: v);
  }

  Future<void> setStartTab(String tab) async {
    await _prefs.setString('start_tab', tab);
    state = state.copyWith(startTab: tab);
  }

  Future<void> setLibraryStartTab(String tab) async {
    await _prefs.setString('library_start_tab', tab);
    state = state.copyWith(libraryStartTab: tab);
  }

  Future<void> setPlaylistInsertPosition(String pos) async {
    await _prefs.setString('playlist_insert_position', pos);
    state = state.copyWith(playlistInsertPosition: pos);
  }

  Future<void> setTopSongsCount(int count) async {
    final c = count.clamp(10, 100);
    await _prefs.setInt('top_songs_count', c);
    state = state.copyWith(topSongsCount: c);
  }

  Future<void> setTopSongsPlaylistEnabled(bool v) async {
    await _prefs.setBool('top_songs_playlist_enabled', v);
    state = state.copyWith(topSongsPlaylistEnabled: v);
  }

  Future<void> setTrackSwipeGesture(bool v) async {
    await _prefs.setBool('track_swipe_gesture', v);
    state = state.copyWith(trackSwipeGesture: v);
  }

  Future<void> setSwipeToRemoveFromPlaylist(bool v) async {
    await _prefs.setBool('swipe_to_remove_from_playlist', v);
    state = state.copyWith(swipeToRemoveFromPlaylist: v);
  }

  Future<void> setShowArtistDescription(bool v) async {
    await _prefs.setBool('show_artist_description', v);
    state = state.copyWith(showArtistDescription: v);
  }

  Future<void> setOpenYtLinksInApp(bool v) async {
    await _prefs.setBool('open_yt_links_in_app', v);
    state = state.copyWith(openYtLinksInApp: v);
  }

  // ── Pemutaran Setters ──
  Future<void> setCellularAudioQuality(AudioQuality q) async {
    await _prefs.setString('cellular_audio_quality', q.apiValue);
    state = state.copyWith(cellularAudioQuality: q);
  }

  Future<void> setDownloadAudioQuality(AudioQuality q) async {
    await _prefs.setString('download_audio_quality', q.apiValue);
    state = state.copyWith(downloadAudioQuality: q);
  }

  Future<void> setDataSaverMode(bool v) async {
    await _prefs.setBool('data_saver_mode', v);
    state = state.copyWith(dataSaverMode: v);
  }

  Future<void> setNormalizeVolume(bool v) async {
    await _prefs.setBool('normalize_volume', v);
    state = state.copyWith(normalizeVolume: v);
  }

  Future<void> setNormalizeTargetLufs(String mode) async {
    await _prefs.setString('normalize_target_lufs', mode);
    state = state.copyWith(normalizeTargetLufs: mode);
  }

  Future<void> setDisableEqOnPhoneSpeaker(bool v) async {
    await _prefs.setBool('disable_eq_phone_speaker', v);
    state = state.copyWith(disableEqOnPhoneSpeaker: v);
  }

  Future<void> setAudioOutputPrecision(String p) async {
    await _prefs.setString('audio_output_precision', p);
    state = state.copyWith(audioOutputPrecision: p);
  }

  Future<void> setAutoAddQueueTracks(bool v) async {
    await _prefs.setBool('auto_add_queue_tracks', v);
    state = state.copyWith(autoAddQueueTracks: v);
  }

  Future<void> setNoRepeatsInAutoplay(bool v) async {
    await _prefs.setBool('no_repeats_in_autoplay', v);
    state = state.copyWith(noRepeatsInAutoplay: v);
  }

  Future<void> setNoDuplicatesInQueue(bool v) async {
    await _prefs.setBool('no_duplicates_in_queue', v);
    state = state.copyWith(noDuplicatesInQueue: v);
  }

  Future<void> setDoubleTapSeekSec(int sec) async {
    final c = sec.clamp(5, 30);
    await _prefs.setInt('double_tap_seek_sec', c);
    state = state.copyWith(doubleTapSeekSec: c);
  }

  Future<void> setShufflePersists(bool v) async {
    await _prefs.setBool('shuffle_persists', v);
    state = state.copyWith(shufflePersists: v);
  }

  Future<void> setAutoSleepEnabled(bool v) async {
    await _prefs.setBool('auto_sleep_enabled', v);
    state = state.copyWith(autoSleepEnabled: v);
  }

  Future<void> setAutoSleepSchedule(String schedule) async {
    await _prefs.setString('auto_sleep_schedule', schedule);
    state = state.copyWith(autoSleepSchedule: schedule);
  }

  Future<void> setSleepWaitTrackEnd(bool v) async {
    await _prefs.setBool('sleep_wait_track_end', v);
    state = state.copyWith(sleepWaitTrackEnd: v);
  }

  Future<void> setSleepFadeOut(bool v) async {
    await _prefs.setBool('sleep_fade_out', v);
    state = state.copyWith(sleepFadeOut: v);
  }

  Future<void> setScheduledAlarmsJson(String rawJson) async {
    await _prefs.setString('scheduled_alarms_json', rawJson);
    state = state.copyWith(scheduledAlarmsJson: rawJson);
  }

  Future<void> setResumeOnBluetooth(bool v) async {
    await _prefs.setBool('resume_on_bluetooth', v);
    state = state.copyWith(resumeOnBluetooth: v);
  }

  Future<void> setStopOnAppClose(bool v) async {
    await _prefs.setBool('stop_on_app_close', v);
    state = state.copyWith(stopOnAppClose: v);
  }

  Future<void> setPauseAtZeroVolume(bool v) async {
    await _prefs.setBool('pause_at_zero_volume', v);
    state = state.copyWith(pauseAtZeroVolume: v);
  }

  Future<void> setKeepPlayingWhileGaming(bool v) async {
    await _prefs.setBool('keep_playing_while_gaming', v);
    state = state.copyWith(keepPlayingWhileGaming: v);
  }

  Future<void> setKeepScreenOn(bool v) async {
    await _prefs.setBool('keep_screen_on', v);
    state = state.copyWith(keepScreenOn: v);
  }

  Future<void> setVideoModeDefault(bool v) async {
    await _prefs.setBool('video_mode_default', v);
    state = state.copyWith(videoModeDefault: v);
  }

  Future<void> setPlayVideoResultsAsVideo(bool v) async {
    await _prefs.setBool('play_video_results_as_video', v);
    state = state.copyWith(playVideoResultsAsVideo: v);
  }

  // ── Performa Setters ──
  Future<void> applyPerformancePreset(String mode) async {
    await _prefs.setString('performance_mode', mode);
    if (mode == 'economy' || mode == 'save') {
      await _prefs.setBool('glass_blur_enabled', false);
      await _prefs.setBool('glass_lens_enabled', false);
      await _prefs.setBool('perf_mesh_player_enabled', false);
      await _prefs.setBool('lyrics_syllable_enabled', false);
      await _prefs.setBool('perf_sparkles_enabled', false);
      await _prefs.setBool('haptics_enabled', false);
      await _prefs.setBool('perf_cover_preload_enabled', true);
      await _prefs.setBool('perf_vinyl_spin_enabled', false);
      await _prefs.setBool('high_refresh_rate', false);
      state = state.copyWith(
        performanceMode: mode,
        glassBlurEnabled: false,
        glassLensEnabled: false,
        perfMeshPlayerEnabled: false,
        syllableLyricsEnabled: false,
        perfSparklesEnabled: false,
        hapticsEnabled: false,
        perfCoverPreloadEnabled: true,
        perfVinylSpinEnabled: false,
        highRefreshRate: false,
      );
      return;
    }
    if (mode == 'balanced') {
      await _prefs.setBool('glass_blur_enabled', true);
      await _prefs.setBool('glass_lens_enabled', false);
      await _prefs.setBool('perf_mesh_player_enabled', true);
      await _prefs.setBool('lyrics_syllable_enabled', true);
      await _prefs.setBool('perf_sparkles_enabled', false);
      await _prefs.setBool('haptics_enabled', true);
      await _prefs.setBool('perf_cover_preload_enabled', true);
      await _prefs.setBool('perf_vinyl_spin_enabled', true);
      await _prefs.setBool('high_refresh_rate', true);
      state = state.copyWith(
        performanceMode: mode,
        glassBlurEnabled: true,
        glassLensEnabled: false,
        perfMeshPlayerEnabled: true,
        syllableLyricsEnabled: true,
        perfSparklesEnabled: false,
        hapticsEnabled: true,
        perfCoverPreloadEnabled: true,
        perfVinylSpinEnabled: true,
        highRefreshRate: true,
      );
      return;
    }
    if (mode == 'max' || mode == 'auto') {
      await _prefs.setBool('glass_blur_enabled', true);
      await _prefs.setBool('glass_lens_enabled', true);
      await _prefs.setBool('perf_mesh_player_enabled', true);
      await _prefs.setBool('lyrics_syllable_enabled', true);
      await _prefs.setBool('perf_sparkles_enabled', true);
      await _prefs.setBool('haptics_enabled', true);
      await _prefs.setBool('perf_cover_preload_enabled', true);
      await _prefs.setBool('perf_vinyl_spin_enabled', true);
      await _prefs.setBool('high_refresh_rate', true);
      state = state.copyWith(
        performanceMode: mode,
        glassBlurEnabled: true,
        glassLensEnabled: true,
        perfMeshPlayerEnabled: true,
        syllableLyricsEnabled: true,
        perfSparklesEnabled: true,
        hapticsEnabled: true,
        perfCoverPreloadEnabled: true,
        perfVinylSpinEnabled: true,
        highRefreshRate: true,
      );
      return;
    }
    state = state.copyWith(performanceMode: mode);
  }

  Future<void> setPerfSparklesEnabled(bool v) async {
    await _prefs.setBool('perf_sparkles_enabled', v);
    state = state.copyWith(perfSparklesEnabled: v, performanceMode: 'custom');
  }

  Future<void> setPerfMeshPlayerEnabled(bool v) async {
    await _prefs.setBool('perf_mesh_player_enabled', v);
    state = state.copyWith(perfMeshPlayerEnabled: v, performanceMode: 'custom');
  }

  Future<void> setPerfCoverPreloadEnabled(bool v) async {
    await _prefs.setBool('perf_cover_preload_enabled', v);
    state = state.copyWith(perfCoverPreloadEnabled: v, performanceMode: 'custom');
  }

  Future<void> setPerfVinylSpinEnabled(bool v) async {
    await _prefs.setBool('perf_vinyl_spin_enabled', v);
    state = state.copyWith(perfVinylSpinEnabled: v, performanceMode: 'custom');
  }

  Future<void> saveBenchmarkResult(double fps, String summary) async {
    await _prefs.setDouble('perf_last_benchmark_fps', fps);
    await _prefs.setString('perf_last_benchmark_summary', summary);
    state = state.copyWith(
      perfLastBenchmarkFps: fps,
      perfLastBenchmarkSummary: summary,
    );
  }

  // ── Lirik Setters ──
  Future<void> setLyricsSourceOrder(List<String> order) async {
    await _prefs.setStringList('lyrics_source_order', order);
    state = state.copyWith(lyricsSourceOrder: order);
  }

  Future<void> setLyricsFontSize(double sz) async {
    final c = sz.clamp(16.0, 36.0);
    await _prefs.setDouble('lyrics_font_size', c);
    state = state.copyWith(lyricsFontSize: c);
  }

  Future<void> setLyricsLineSpacing(double sp) async {
    final c = sp.clamp(1.0, 1.8);
    await _prefs.setDouble('lyrics_line_spacing', c);
    state = state.copyWith(lyricsLineSpacing: c);
  }

  Future<void> setLyricsAlignment(String align) async {
    await _prefs.setString('lyrics_alignment', align);
    state = state.copyWith(lyricsAlignment: align);
  }

  Future<void> setLyricsBlurOtherLines(bool v) async {
    await _prefs.setBool('lyrics_blur_other_lines', v);
    state = state.copyWith(lyricsBlurOtherLines: v);
  }

  Future<void> setLyricsSingerPositionSync(bool v) async {
    await _prefs.setBool('lyrics_singer_position_sync', v);
    state = state.copyWith(lyricsSingerPositionSync: v);
  }

  Future<void> setLyricsTapToSeek(bool v) async {
    await _prefs.setBool('lyrics_tap_to_seek', v);
    state = state.copyWith(lyricsTapToSeek: v);
  }

  Future<void> setLyricsAutoScroll(bool v) async {
    await _prefs.setBool('lyrics_auto_scroll', v);
    state = state.copyWith(lyricsAutoScroll: v);
  }

  Future<void> setLyricsHideStatusBarFullscreen(bool v) async {
    await _prefs.setBool('lyrics_hide_status_fullscreen', v);
    state = state.copyWith(lyricsHideStatusBarFullscreen: v);
  }

  Future<void> setLyricsMiniOnPlayer(bool v) async {
    await _prefs.setBool('lyrics_mini_on_player', v);
    state = state.copyWith(lyricsMiniOnPlayer: v);
  }

  // ── Dynamic Island & Widget Setters ──
  Future<void> setDiStyleMode(String mode) async {
    await _prefs.setString('di_style_mode', mode);
    state = state.copyWith(diStyleMode: mode);
  }

  Future<void> setDiCornerRadiusPct(int pct) async {
    final c = pct.clamp(0, 100);
    await _prefs.setInt('di_corner_radius_pct', c);
    state = state.copyWith(diCornerRadiusPct: c);
  }

  Future<void> setDiOpacityPct(int pct) async {
    final c = pct.clamp(20, 100);
    await _prefs.setInt('di_opacity_pct', c);
    state = state.copyWith(diOpacityPct: c);
  }

  Future<void> setDiTextColorValue(int v) async {
    await _prefs.setInt('di_text_color_value', v);
    state = state.copyWith(diTextColorValue: v);
  }

  Future<void> setDiBorderWidth(double w) async {
    final c = w.clamp(0.0, 3.0);
    await _prefs.setDouble('di_border_width', c);
    state = state.copyWith(diBorderWidth: c);
  }

  Future<void> setDiBorderColorValue(int v) async {
    await _prefs.setInt('di_border_color_value', v);
    state = state.copyWith(diBorderColorValue: v);
  }

  Future<void> setDiGlowEnabled(bool v) async {
    await _prefs.setBool('di_glow_enabled', v);
    state = state.copyWith(diGlowEnabled: v);
  }

  Future<void> setDiGlowIntensityPct(int pct) async {
    final c = pct.clamp(0, 100);
    await _prefs.setInt('di_glow_intensity_pct', c);
    state = state.copyWith(diGlowIntensityPct: c);
  }

  Future<void> setDiGlowColorValue(int v) async {
    await _prefs.setInt('di_glow_color_value', v);
    state = state.copyWith(diGlowColorValue: v);
  }

  Future<void> setDiCoverShape(String shape) async {
    await _prefs.setString('di_cover_shape', shape);
    state = state.copyWith(diCoverShape: shape);
  }

  Future<void> setDiCompactWidthDp(int dp) async {
    final c = dp.clamp(140, 280);
    await _prefs.setInt('di_compact_width_dp', c);
    state = state.copyWith(diCompactWidthDp: c);
  }

  Future<void> setDiCompactHeightDp(int dp) async {
    final c = dp.clamp(28, 56);
    await _prefs.setInt('di_compact_height_dp', c);
    state = state.copyWith(diCompactHeightDp: c);
  }

  Future<void> setDiCompactContent(String content) async {
    await _prefs.setString('di_compact_content', content);
    state = state.copyWith(diCompactContent: content);
  }

  Future<void> setDiMatchLyricsWithCamera(bool v) async {
    await _prefs.setBool('di_match_lyrics_camera', v);
    state = state.copyWith(diMatchLyricsWithCamera: v);
  }

  Future<void> setDiCameraGapDp(int dp) async {
    final c = dp.clamp(16, 72);
    await _prefs.setInt('di_camera_gap_dp', c);
    state = state.copyWith(diCameraGapDp: c);
  }

  Future<void> setDiEqStyle(String s) async {
    await _prefs.setString('di_eq_style', s);
    state = state.copyWith(diEqStyle: s);
  }

  Future<void> setDiEqColorValue(int v) async {
    await _prefs.setInt('di_eq_color_value', v);
    state = state.copyWith(diEqColorValue: v);
  }

  Future<void> setDiExpandedLayout(String l) async {
    await _prefs.setString('di_expanded_layout', l);
    state = state.copyWith(diExpandedLayout: l);
  }

  Future<void> setDiExpandedWidthDp(int dp) async {
    final c = dp.clamp(280, 400);
    await _prefs.setInt('di_expanded_width_dp', c);
    state = state.copyWith(diExpandedWidthDp: c);
  }

  Future<void> setDiExpandedMatchCorner(bool v) async {
    await _prefs.setBool('di_expanded_match_corner', v);
    state = state.copyWith(diExpandedMatchCorner: v);
  }

  Future<void> setDiExpandedCoverPct(int pct) async {
    final c = pct.clamp(60, 130);
    await _prefs.setInt('di_expanded_cover_pct', c);
    state = state.copyWith(diExpandedCoverPct: c);
  }

  Future<void> setDiExpandedTextPct(int pct) async {
    final c = pct.clamp(75, 125);
    await _prefs.setInt('di_expanded_text_pct', c);
    state = state.copyWith(diExpandedTextPct: c);
  }

  Future<void> setDiAutoCollapseSec(int sec) async {
    final c = sec.clamp(0, 15);
    await _prefs.setInt('di_auto_collapse_sec', c);
    state = state.copyWith(diAutoCollapseSec: c);
  }

  Future<void> setDiTapAction(String action) async {
    await _prefs.setString('di_tap_action', action);
    state = state.copyWith(diTapAction: action);
  }

  Future<void> setDiLongPressAction(String action) async {
    await _prefs.setString('di_long_press_action', action);
    state = state.copyWith(diLongPressAction: action);
  }

  Future<void> setDiHorizontalAlign(String align) async {
    await _prefs.setString('di_horizontal_align', align);
    state = state.copyWith(diHorizontalAlign: align);
  }

  Future<void> setDiHorizontalShiftDp(double shift) async {
    final c = shift.clamp(-60.0, 60.0);
    await _prefs.setDouble('di_horizontal_shift_dp', c);
    state = state.copyWith(diHorizontalShiftDp: c);
  }

  Future<void> setDiTopGapDp(double gap) async {
    final c = gap.clamp(0.0, 48.0);
    await _prefs.setDouble('di_top_gap_dp', c);
    state = state.copyWith(diTopGapDp: c);
  }

  Future<void> setDiMatchFrontCamera(bool v) async {
    await _prefs.setBool('di_match_front_camera', v);
    state = state.copyWith(diMatchFrontCamera: v);
  }

  Future<void> resetDynamicIslandLayout() async {
    await setDiHorizontalAlign('tengah');
    await setDiHorizontalShiftDp(0.0);
    await setDiTopGapDp(6.0);
    await setDynamicIslandScale(1.0);
    await setDynamicIslandYOffset(0.0);
    await setDiMatchFrontCamera(false);
    await setDiCompactWidthDp(190);
    await setDiCompactHeightDp(38);
  }

  Future<void> resetAllDynamicIslandGesturesAndDefaults() async {
    await resetDynamicIslandLayout();
    await setDiTapAction('perluas');
    await setDiLongPressAction('buka_pemutar');
    await setDiAutoCollapseSec(4);
    await setHapticsEnabled(true);
  }

  Future<void> setPinnedWidgetSize(String sizeKey) async {
    await _prefs.setString('pinned_widget_size', sizeKey);
    state = state.copyWith(pinnedWidgetSize: sizeKey);
  }

  // ── Data Setters ──
  Future<void> setAutoDownloadLiked(bool v) async {
    await _prefs.setBool('auto_download_liked', v);
    state = state.copyWith(autoDownloadLiked: v);
  }

  Timer? _cachePruneTimer;

  void _scheduleCachePrune() {
    _cachePruneTimer?.cancel();
    _cachePruneTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(
        MusicApiClient.pruneTempCaches(
          songCacheEnabled: state.songCacheEnabled,
          songCacheLimitMb: state.songCacheLimitMb,
          imageCacheLimitMb: state.imageCacheLimitMb,
        ),
      );
    });
  }

  Future<void> setSongCacheEnabled(bool v) async {
    await _prefs.setBool('song_cache_enabled', v);
    state = state.copyWith(songCacheEnabled: v);
    unawaited(
      MusicApiClient.pruneTempCaches(
        songCacheEnabled: v,
        songCacheLimitMb: state.songCacheLimitMb,
        imageCacheLimitMb: state.imageCacheLimitMb,
      ),
    );
  }

  Future<void> setSongCacheLimitMb(int mb) async {
    final c = mb.clamp(128, 8192);
    await _prefs.setInt('song_cache_limit_mb', c);
    state = state.copyWith(songCacheLimitMb: c);
    _scheduleCachePrune();
  }

  Future<void> setImageCacheLimitMb(int mb) async {
    final c = mb.clamp(64, 2048);
    await _prefs.setInt('image_cache_limit_mb', c);
    state = state.copyWith(imageCacheLimitMb: c);
    _scheduleCachePrune();
  }

  Future<void> setMergeYtmHistory(bool v) async {
    await _prefs.setBool('merge_ytm_history', v);
    state = state.copyWith(mergeYtmHistory: v);
  }

  Future<void> setCrashReportMode(String mode) async {
    await _prefs.setString('crash_report_mode', mode);
    state = state.copyWith(crashReportMode: mode);
  }

  Future<void> setCustomServerUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      await _prefs.remove('custom_server_url');
      state = state.copyWith(customServerUrl: '');
      return;
    }
    final sanitized = AppConfig.sanitizeCompiledUrl(trimmed);
    await _prefs.setString('custom_server_url', sanitized);
    state = state.copyWith(customServerUrl: sanitized);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettingsState>((ref) {
  return SettingsNotifier(ref.watch(sharedPreferencesProvider));
});

final apiClientProvider = Provider<MusicApiClient>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final cfg = ref.watch(
    settingsProvider.select(
      (s) => (
        s.lyricsSourceName,
        s.appLanguage,
        s.contentLanguage,
        s.contentRegion,
        s.effectiveBaseUrl,
      ),
    ),
  );
  return MusicApiClient(
    baseUrl: cfg.$5,
    apiKey: AppConfig.defaultApiKey,
    prefs: prefs,
    hl: cfg.$3 == 'auto' ? (cfg.$2.isIndonesian ? 'id' : 'en') : cfg.$3,
    gl: cfg.$4,
    lyricsSourceName: cfg.$1,
  );
});
