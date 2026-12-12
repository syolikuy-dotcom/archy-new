import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:palette_generator/palette_generator.dart';
import '../core/config/app_config.dart';
import '../core/theme/app_theme.dart';
import '../models/music_models.dart';
import '../services/api_client.dart';
import '../services/device_permissions_service.dart';
import '../services/innertube_service.dart';
import '../services/integrations_service.dart';
import 'library_provider.dart';
import 'settings_provider.dart';

enum RepeatSetting { off, all, one }

class PlayerState {
  final MusicItem? currentTrack;
  final List<MusicItem> queue;
  final int currentIndex;
  final String playingContext;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration bufferedPosition;
  final Duration duration;
  final bool shuffle;
  final RepeatSetting repeat;
  final Color? dynamicColor;
  final LyricsResult? lyrics;
  final bool loadingLyrics;
  final MusicSongDetail? songDetail;
  final String? errorMessage;
  final Duration? sleepTimerRemaining;
  final double playbackSpeed;
  final double pitch;
  final double volume;
  final SoundStylePreset soundStyle;
  final bool queueLocked;
  final bool isLoadingRadio;
  final bool stopAfterCurrentTrack;
  final Duration? loopStart;
  final Duration? loopEnd;
  final String audioCodecLabel;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? bitrateKbps;
  final bool isLossless;
  final bool isHiRes;
  final String outputDeviceName;
  final bool usbDacConnected;
  final bool bitPerfectActive;
  final bool automixTransitionActive;
  final int estimatedBpm;

  const PlayerState({
    this.currentTrack,
    this.queue = const [],
    this.currentIndex = -1,
    this.playingContext = 'Antrean',
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.bufferedPosition = Duration.zero,
    this.duration = Duration.zero,
    this.shuffle = false,
    this.repeat = RepeatSetting.off,
    this.dynamicColor,
    this.lyrics,
    this.loadingLyrics = false,
    this.songDetail,
    this.errorMessage,
    this.sleepTimerRemaining,
    this.playbackSpeed = 1.0,
    this.pitch = 1.0,
    this.volume = 0.85,
    this.soundStyle = SoundStylePreset.normal,
    this.queueLocked = false,
    this.isLoadingRadio = false,
    this.stopAfterCurrentTrack = false,
    this.loopStart,
    this.loopEnd,
    this.audioCodecLabel = 'AAC',
    this.sampleRateHz,
    this.bitDepth,
    this.bitrateKbps,
    this.isLossless = false,
    this.isHiRes = false,
    this.outputDeviceName = 'Speaker Perangkat',
    this.usbDacConnected = false,
    this.bitPerfectActive = false,
    this.automixTransitionActive = false,
    this.estimatedBpm = 112,
  });

  bool get hasNext =>
      queue.isNotEmpty &&
      (repeat == RepeatSetting.all || currentIndex + 1 < queue.length || shuffle);

  bool get hasPrevious => queue.isNotEmpty;

  PlayerState copyWith({
    MusicItem? currentTrack,
    List<MusicItem>? queue,
    int? currentIndex,
    String? playingContext,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? bufferedPosition,
    Duration? duration,
    bool? shuffle,
    RepeatSetting? repeat,
    Color? dynamicColor,
    bool clearDynamicColor = false,
    LyricsResult? lyrics,
    bool clearLyrics = false,
    bool? loadingLyrics,
    MusicSongDetail? songDetail,
    bool clearSongDetail = false,
    String? errorMessage,
    bool clearError = false,
    Duration? sleepTimerRemaining,
    bool clearSleepTimer = false,
    double? playbackSpeed,
    double? pitch,
    double? volume,
    SoundStylePreset? soundStyle,
    bool? queueLocked,
    bool? isLoadingRadio,
    bool? stopAfterCurrentTrack,
    Duration? loopStart,
    bool clearLoopStart = false,
    Duration? loopEnd,
    bool clearLoopEnd = false,
    String? audioCodecLabel,
    int? sampleRateHz,
    bool clearSampleRate = false,
    int? bitDepth,
    bool clearBitDepth = false,
    int? bitrateKbps,
    bool clearBitrate = false,
    bool? isLossless,
    bool? isHiRes,
    String? outputDeviceName,
    bool? usbDacConnected,
    bool? bitPerfectActive,
    bool? automixTransitionActive,
    int? estimatedBpm,
  }) {
    return PlayerState(
      currentTrack: currentTrack ?? this.currentTrack,
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      playingContext: playingContext ?? this.playingContext,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      bufferedPosition: bufferedPosition ?? this.bufferedPosition,
      duration: duration ?? this.duration,
      shuffle: shuffle ?? this.shuffle,
      repeat: repeat ?? this.repeat,
      dynamicColor: clearDynamicColor ? null : (dynamicColor ?? this.dynamicColor),
      lyrics: clearLyrics ? null : (lyrics ?? this.lyrics),
      loadingLyrics: loadingLyrics ?? this.loadingLyrics,
      songDetail: clearSongDetail ? null : (songDetail ?? this.songDetail),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      sleepTimerRemaining:
          clearSleepTimer ? null : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      playbackSpeed: playbackSpeed ?? this.playbackSpeed,
      pitch: pitch ?? this.pitch,
      volume: volume ?? this.volume,
      soundStyle: soundStyle ?? this.soundStyle,
      queueLocked: queueLocked ?? this.queueLocked,
      isLoadingRadio: isLoadingRadio ?? this.isLoadingRadio,
      stopAfterCurrentTrack: stopAfterCurrentTrack ?? this.stopAfterCurrentTrack,
      loopStart: clearLoopStart ? null : (loopStart ?? this.loopStart),
      loopEnd: clearLoopEnd ? null : (loopEnd ?? this.loopEnd),
      audioCodecLabel: audioCodecLabel ?? this.audioCodecLabel,
      sampleRateHz: clearSampleRate ? null : (sampleRateHz ?? this.sampleRateHz),
      bitDepth: clearBitDepth ? null : (bitDepth ?? this.bitDepth),
      bitrateKbps: clearBitrate ? null : (bitrateKbps ?? this.bitrateKbps),
      isLossless: isLossless ?? this.isLossless,
      isHiRes: isHiRes ?? this.isHiRes,
      outputDeviceName: outputDeviceName ?? this.outputDeviceName,
      usbDacConnected: usbDacConnected ?? this.usbDacConnected,
      bitPerfectActive: bitPerfectActive ?? this.bitPerfectActive,
      automixTransitionActive:
          automixTransitionActive ?? this.automixTransitionActive,
      estimatedBpm: estimatedBpm ?? this.estimatedBpm,
    );
  }
}

class PlayerNotifier extends StateNotifier<PlayerState> {
  final Ref _ref;
  final AudioPlayer _player = AudioPlayer(
    androidApplyAudioAttributes: true,
    handleInterruptions: true,
    androidOffloadSchedulingEnabled: false,
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 20),
        maxBufferDuration: Duration(seconds: 90),
        bufferForPlaybackDuration: Duration(milliseconds: 1500),
        bufferForPlaybackAfterRebufferDuration: Duration(milliseconds: 3000),
        prioritizeTimeOverSizeThresholds: true,
      ),
    ),
  );
  final AudioPlayer _mixPlayer = AudioPlayer(
    androidApplyAudioAttributes: false,
    handleInterruptions: false,
    androidOffloadSchedulingEnabled: false,
  );
  AudioSession? _audioSession;
  final List<StreamSubscription<dynamic>> _subs = [];
  ProviderSubscription<AppSettingsState>? _settingsSub;
  Timer? _sleepTimer;
  Timer? _crossfadeTimer;
  Timer? _scheduleClockTimer;
  String _lastAlarmMinuteKey = '';
  final Random _rng = Random();
  int _consecutiveErrors = 0;
  int _playSeq = 0;
  int _androidAudioSessionId = 0;
  int _scrobbledSeq = -1;
  bool _preloadedNextForSeq = false;
  bool _crossfadingNow = false;
  bool _isStartingTrack = false;
  bool _handlingCompletion = false;
  bool _userPaused = false;
  bool _pausedByInterruption = false;
  bool _recoveringPlaybackError = false;
  bool _wantsToPlay = false;
  bool _wakeLockHeld = false;
  String _activeTrackId = '';
  Duration _activeTrackPosition = Duration.zero;
  DateTime _lastPosEmit = DateTime.fromMillisecondsSinceEpoch(0);
  double? _preSleepVolume;
  final Set<String> _recentAutoplayIds = <String>{};
  bool _lastIsCellular = false;

  Future<void> _setWakeLock(bool enabled, {bool forceRenew = false}) async {
    if (!forceRenew && _wakeLockHeld == enabled) return;
    _wakeLockHeld = enabled;
    await _ref.read(devicePermissionsProvider.notifier).setPlaybackWakeLock(enabled);
  }

  Future<AudioQuality> _resolveEffectiveAudioQuality() async {
    final s = _ref.read(settingsProvider);
    if (s.dataSaverMode) return AudioQuality.medium;
    try {
      final netType = await _ref
          .read(devicePermissionsProvider.notifier)
          .getNetworkType()
          .timeout(const Duration(milliseconds: 220), onTimeout: () => _lastIsCellular ? 'cellular' : 'wifi');
      _lastIsCellular = netType == 'cellular';
      return _lastIsCellular ? s.cellularAudioQuality : s.audioQuality;
    } catch (_) {
      return _lastIsCellular ? s.cellularAudioQuality : s.audioQuality;
    }
  }

  PlayerNotifier(this._ref) : super(const PlayerState()) {
    _restorePersistedQueue();
    _initAudio();
    _startScheduleClock();
  }

  void _startScheduleClock() {
    _scheduleClockTimer?.cancel();
    _scheduleClockTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      _checkScheduledAlarmsAndAutoSleep();
    });
  }

  void _checkScheduledAlarmsAndAutoSleep() {
    if (!mounted) return;
    final s = _ref.read(settingsProvider);
    final now = DateTime.now();
    final minuteKey =
        '${now.year}-${now.month}-${now.day}-${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    // Check scheduled alarms
    if (_lastAlarmMinuteKey != minuteKey && s.scheduledAlarmsJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(s.scheduledAlarmsJson);
        if (decoded is List) {
          for (final raw in decoded) {
            if (raw is! Map) continue;
            if (raw['enabled'] != true) continue;
            final h = (raw['hour'] as num?)?.toInt() ?? -1;
            final m = (raw['minute'] as num?)?.toInt() ?? -1;
            if (h == now.hour && m == now.minute) {
              _lastAlarmMinuteKey = minuteKey;
              final trackJson = raw['track'];
              MusicItem? target;
              if (trackJson is Map) {
                target = MusicItem.fromJson(Map<String, dynamic>.from(trackJson));
              }
              final lib = _ref.read(libraryProvider);
              target ??= state.currentTrack ??
                  (lib.likedSongs.isNotEmpty
                      ? lib.likedSongs.first
                      : (lib.recentlyPlayed.isNotEmpty ? lib.recentlyPlayed.first : null));
              if (target != null && target.id.isNotEmpty) {
                unawaited(playTrack(target, contextName: 'Alarm Musik'));
              }
              break;
            }
          }
        }
      } catch (_) {}
    }

    // Check auto-sleep schedule (e.g. "22:00 - 06:00")
    if (s.autoSleepEnabled && _player.playing && state.sleepTimerRemaining == null && !state.stopAfterCurrentTrack) {
      final parts = s.autoSleepSchedule.split('-');
      if (parts.length == 2) {
        final startParts = parts[0].trim().split(':');
        if (startParts.length == 2) {
          final sh = int.tryParse(startParts[0]) ?? -1;
          final sm = int.tryParse(startParts[1]) ?? -1;
          if (sh == now.hour && sm == now.minute && _lastAlarmMinuteKey != 'sleep-$minuteKey') {
            _lastAlarmMinuteKey = 'sleep-$minuteKey';
            setSleepTimer(Duration(minutes: s.defaultSleepMinutes));
          }
        }
      }
    }
  }

  static int estimateTrackBpm(MusicItem track) {
    final seed = '${track.id}:${track.title}'.codeUnits.fold<int>(
      0,
      (acc, c) => (acc * 31 + c) & 0x7fffffff,
    );
    return 82 + (seed % 64); // 82..145 BPM deterministic per track
  }

  void _restorePersistedQueue() {
    try {
      final settings = _ref.read(settingsProvider);
      if (!settings.persistentQueue) return;
      final prefs = _ref.read(sharedPreferencesProvider);
      final raw = prefs.getString('persisted_queue_v1');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      final rawQueue = decoded['queue'];
      if (rawQueue is! List) return;
      final queue = rawQueue
          .whereType<Map<String, dynamic>>()
          .map(MusicItem.fromJson)
          .where((t) => t.id.isNotEmpty)
          .toList();
      if (queue.isEmpty) return;
      final idx = ((decoded['currentIndex'] as num?)?.toInt() ?? 0).clamp(0, queue.length - 1);
      final track = queue[idx];
      final fallbackDur = track.durationSeconds != null
          ? Duration(seconds: track.durationSeconds!)
          : Duration.zero;
      final ctx = (decoded['playingContext'] ?? 'Antrean').toString();
      final speed = ((decoded['playbackSpeed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0);
      final pitch = ((decoded['pitch'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 1.5);
      final vol = ((decoded['volume'] as num?)?.toDouble() ?? 0.85).clamp(0.0, 1.0);
      final style = SoundStylePreset.fromString(decoded['soundStyle']?.toString());
      final locked = decoded['queueLocked'] == true;
      final restoredShuffle = settings.shufflePersists && decoded['shuffle'] == true;
      final savedPosMs = (decoded['positionMs'] as num?)?.toInt() ?? 0;
      final restoredPos = savedPosMs > 1000 &&
              (fallbackDur == Duration.zero ||
                  savedPosMs < fallbackDur.inMilliseconds - 2000)
          ? Duration(milliseconds: savedPosMs)
          : Duration.zero;
      _activeTrackId = track.id;
      _activeTrackPosition = restoredPos;
      state = state.copyWith(
        currentTrack: track,
        queue: queue,
        currentIndex: idx,
        playingContext: ctx,
        position: restoredPos,
        duration: fallbackDur,
        playbackSpeed: speed,
        pitch: pitch,
        volume: vol,
        soundStyle: style,
        queueLocked: locked,
        shuffle: restoredShuffle,
      );
      unawaited(_player.setVolume(vol).catchError((_) {}));
      unawaited(_extractDynamicColor(track));
    } catch (_) {}
  }

  void _persistQueueState() {
    try {
      if (!_ref.read(settingsProvider).persistentQueue) return;
      final prefs = _ref.read(sharedPreferencesProvider);
      if (state.queue.isEmpty) {
        prefs.remove('persisted_queue_v1');
        return;
      }
      final payload = jsonEncode({
        'queue': state.queue.take(60).map((e) => e.toJson()).toList(),
        'currentIndex': state.currentIndex.clamp(0, min(59, state.queue.length - 1)),
        'playingContext': state.playingContext,
        'positionMs': state.position.inMilliseconds,
        'playbackSpeed': state.playbackSpeed,
        'pitch': state.pitch,
        'volume': state.volume,
        'soundStyle': state.soundStyle.key,
        'queueLocked': state.queueLocked,
        'shuffle': state.shuffle,
      });
      prefs.setString('persisted_queue_v1', payload);
    } catch (_) {}
  }

  Future<void> _activateSession() async {
    try {
      final session = _audioSession ?? await AudioSession.instance;
      _audioSession = session;
      await session.setActive(true);
    } catch (_) {}
  }

  Future<void> _initAudio() async {
    try {
      final session = await AudioSession.instance;
      _audioSession = session;
      await session.configure(const AudioSessionConfiguration.music());
      _subs.add(session.becomingNoisyEventStream.listen((_) {
        _wantsToPlay = false;
        _userPaused = true;
        _pausedByInterruption = false;
        unawaited(_setWakeLock(false));
        _player.pause();
      }));
      _subs.add(session.interruptionEventStream.listen((event) {
        final keepWhileGaming = _ref.read(settingsProvider).keepPlayingWhileGaming;
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (_player.playing && !keepWhileGaming) {
                unawaited(
                  _player
                      .setVolume((_effectiveNormalizedVolume(state.volume) * 0.35).clamp(0.05, 1.0))
                      .catchError((_) {}),
                );
              }
              break;
            case AudioInterruptionType.unknown:
              if (keepWhileGaming) {
                // Keep music playing continuously alongside game SFX or transient focus requests.
                break;
              }
              if (_player.playing) {
                _pausedByInterruption = true;
                unawaited(_player.pause().catchError((_) {}));
              }
              break;
            case AudioInterruptionType.pause:
              if (_player.playing) {
                _pausedByInterruption = true;
                unawaited(_player.pause().catchError((_) {}));
              }
              break;
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              unawaited(_player.setVolume(_effectiveNormalizedVolume(state.volume)).catchError((_) {}));
              break;
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              final shouldResume = _pausedByInterruption &&
                  !_userPaused &&
                  _ref.read(settingsProvider).autoResumeInterruption;
              _pausedByInterruption = false;
              if (shouldResume) {
                _wantsToPlay = true;
                unawaited(_setWakeLock(true));
                unawaited(() async {
                  await _activateSession();
                  await _player.play();
                }());
              }
              break;
          }
        }
      }));
    } catch (_) {}

    final initialSettings = _ref.read(settingsProvider);
    if (initialSettings.skipSilence) {
      unawaited(_player.setSkipSilenceEnabled(true).catchError((_) {}));
    }
    if (initialSettings.keepScreenOn) {
      unawaited(_ref.read(devicePermissionsProvider.notifier).setKeepScreenOn(true));
    }
    if (initialSettings.stopOnAppClose) {
      unawaited(_ref.read(devicePermissionsProvider.notifier).setStopOnAppClose(true));
    }

    _subs.add(_player.androidAudioSessionIdStream.listen((sessionId) {
      if (sessionId != null && sessionId > 0) {
        _androidAudioSessionId = sessionId;
        unawaited(syncAudioFx());
      }
    }));

    _settingsSub = _ref.listen<AppSettingsState>(settingsProvider, (prev, next) {
      if (prev == null) return;
      if (prev.eqEnabled != next.eqEnabled ||
          prev.eqBands != next.eqBands ||
          prev.eqPreampDb != next.eqPreampDb ||
          prev.eqHeadphoneProfile != next.eqHeadphoneProfile ||
          prev.bassBoostLevel != next.bassBoostLevel ||
          prev.virtualizerLevel != next.virtualizerLevel ||
          prev.bitPerfectUsbDac != next.bitPerfectUsbDac ||
          prev.disableEqOnPhoneSpeaker != next.disableEqOnPhoneSpeaker) {
        unawaited(syncAudioFx());
      }
      if (prev.audioOutputPrecision != next.audioOutputPrecision) {
        unawaited(refreshAudioOutputInfo().then((_) => syncAudioFx()));
      }
      if (prev.skipSilence != next.skipSilence) {
        unawaited(_player.setSkipSilenceEnabled(next.skipSilence).catchError((_) {}));
      }
      if (prev.keepScreenOn != next.keepScreenOn) {
        unawaited(_ref.read(devicePermissionsProvider.notifier).setKeepScreenOn(next.keepScreenOn));
      }
      if (prev.stopOnAppClose != next.stopOnAppClose) {
        unawaited(_ref.read(devicePermissionsProvider.notifier).setStopOnAppClose(next.stopOnAppClose));
      }
      if (prev.pauseAtZeroVolume != next.pauseAtZeroVolume &&
          next.pauseAtZeroVolume &&
          state.volume <= 0.005 &&
          _player.playing) {
        _wantsToPlay = false;
        _userPaused = true;
        unawaited(_setWakeLock(false));
        unawaited(_player.pause().catchError((_) {}));
      }
      if (prev.normalizeVolume != next.normalizeVolume ||
          prev.normalizeTargetLufs != next.normalizeTargetLufs) {
        unawaited(_player.setVolume(_effectiveNormalizedVolume(state.volume)).catchError((_) {}));
        unawaited(syncAudioFx());
      }
      if ((prev.autoAddQueueTracks != next.autoAddQueueTracks ||
              prev.autoRadio != next.autoRadio) &&
          (next.autoAddQueueTracks || next.autoRadio) &&
          state.currentTrack != null &&
          !state.currentTrack!.isLocalFile &&
          state.queue.length <= state.currentIndex + 2) {
        unawaited(_appendRadioTracks(state.currentTrack!.id));
      }
    });
    _ref.read(devicePermissionsProvider.notifier).setHardwareEventHandlers(
      onBluetoothConnected: () {
        unawaited(refreshAudioOutputInfo().then((_) => syncAudioFx()));
        if (_ref.read(settingsProvider).resumeOnBluetooth &&
            !_player.playing &&
            state.currentTrack != null &&
            !_userPaused) {
          unawaited(togglePlayPause());
        }
      },
      onAudioDevicesChanged: () {
        unawaited(refreshAudioOutputInfo().then((_) => syncAudioFx()));
      },
      onAppTaskRemoved: () {
        if (_ref.read(settingsProvider).stopOnAppClose) {
          _wantsToPlay = false;
          _userPaused = true;
          unawaited(_setWakeLock(false));
          _cancelCrossfade();
          unawaited(_player.pause().catchError((_) {}));
          unawaited(_mixPlayer.pause().catchError((_) {}));
        }
      },
    );
    unawaited(refreshAudioOutputInfo());

    _subs.add(_player.playingStream.listen((playing) {
      final track = state.currentTrack;
      if (track != null) {
        unawaited(
          _ref.read(integrationsServiceProvider.notifier).updateDiscordPresence(
                track: track,
                isPlaying: playing,
                positionSec: state.position.inSeconds,
              ),
        );
      }
      if (playing) {
        _pausedByInterruption = false;
        if (_wantsToPlay) {
          unawaited(_setWakeLock(true));
        }
        state = state.copyWith(
          isPlaying: true,
          isBuffering: false,
          clearError: state.errorMessage != null,
        );
      } else {
        final proc = _player.processingState;
        final transitioning = _isStartingTrack || _handlingCompletion || _crossfadingNow;
        final buffering = transitioning ||
            proc == ProcessingState.loading ||
            proc == ProcessingState.buffering;
        state = state.copyWith(
          isPlaying: false,
          isBuffering: buffering,
        );
      }
    }));

    _subs.add(_player.processingStateStream.listen((proc) {
      if (_isStartingTrack) return;
      final isActuallyPlaying = _player.playing;
      final buffering = !isActuallyPlaying &&
          (proc == ProcessingState.loading || proc == ProcessingState.buffering);
      if (proc == ProcessingState.idle && state.errorMessage != null) {
        if (state.isBuffering) state = state.copyWith(isBuffering: false);
        return;
      }
      if (state.isBuffering != buffering) {
        state = state.copyWith(isBuffering: buffering);
      }
      if (proc == ProcessingState.completed && !_handlingCompletion && !_crossfadingNow) {
        unawaited(_handleTrackCompleted());
      }
    }));

    _subs.add(_player.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        if (_isStartingTrack || _recoveringPlaybackError) return;
        final track = state.currentTrack;
        if (track == null || _userPaused || !_wantsToPlay) return;
        unawaited(_recoverFromMidStreamError(track));
      },
    ));

    _subs.add(_player.positionStream.listen((pos) {
      if (_isStartingTrack || _handlingCompletion) return;
      if (pos == Duration.zero &&
          !_player.playing &&
          _player.processingState == ProcessingState.idle &&
          state.position > const Duration(seconds: 1)) {
        return;
      }
      final activeId = state.currentTrack?.id ?? '';
      if (pos > const Duration(milliseconds: 500) &&
          activeId.isNotEmpty &&
          activeId == _activeTrackId) {
        _activeTrackPosition = pos;
      }
      final a = state.loopStart;
      final b = state.loopEnd;
      if (a != null && b != null && b > a && pos >= b && _player.playing) {
        unawaited(_player.seek(a).catchError((_) {}));
        _lastPosEmit = DateTime.now();
        state = state.copyWith(position: a);
        return;
      }
      final now = DateTime.now();
      final bigDelta = (pos - state.position).abs() >= const Duration(milliseconds: 900);
      if (pos == Duration.zero ||
          bigDelta ||
          now.difference(_lastPosEmit).inMilliseconds >= 180) {
        _lastPosEmit = now;
        state = state.copyWith(position: pos);
        _onPlaybackProgressTick(pos);
      }
    }));

    _subs.add(_player.bufferedPositionStream.listen((buf) {
      if ((buf - state.bufferedPosition).abs() >= const Duration(seconds: 1) ||
          buf == Duration.zero) {
        state = state.copyWith(bufferedPosition: buf);
      }
    }));

    _subs.add(_player.durationStream.listen((dur) {
      if (dur != null && dur != state.duration) {
        state = state.copyWith(duration: dur);
      }
    }));
  }

  Future<AudioOutputSnapshot> refreshAudioOutputInfo() async {
    final perm = _ref.read(devicePermissionsProvider.notifier);
    final info = await perm.getAudioOutputInfo();
    final s = _ref.read(settingsProvider);
    final wantBitPerfect = s.bitPerfectUsbDac;
    if (info.usbDacConnected && wantBitPerfect) {
      final updated = await perm.setBitPerfectUsbDac(
        true,
        precision: s.audioOutputPrecision,
      );
      if (mounted) {
        state = state.copyWith(
          outputDeviceName: updated.activeDeviceName,
          usbDacConnected: updated.usbDacConnected,
          bitPerfectActive: updated.bitPerfectActive,
        );
      }
      return updated;
    }
    if (mounted) {
      state = state.copyWith(
        outputDeviceName: info.activeDeviceName,
        usbDacConnected: info.usbDacConnected,
        bitPerfectActive: info.bitPerfectActive,
      );
    }
    return info;
  }

  Future<void> setBitPerfectUsbDac(bool enabled) async {
    await _ref.read(settingsProvider.notifier).setBitPerfectUsbDac(enabled);
    final precision = _ref.read(settingsProvider).audioOutputPrecision;
    final perm = _ref.read(devicePermissionsProvider.notifier);
    final info = await perm.setBitPerfectUsbDac(enabled, precision: precision);
    if (mounted) {
      state = state.copyWith(
        outputDeviceName: info.activeDeviceName,
        usbDacConnected: info.usbDacConnected,
        bitPerfectActive: info.bitPerfectActive,
      );
    }
    await syncAudioFx();
  }

  double _effectiveNormalizedVolume(double userVolume) {
    final s = _ref.read(settingsProvider);
    final base = userVolume.clamp(0.0, 1.0);
    if (!s.normalizeVolume) return base;
    switch (s.normalizeTargetLufs) {
      case 'agresif':
      case 'aggressive':
        return (base * 1.0).clamp(0.0, 1.0);
      case 'tenang':
      case 'soft':
        return (base * 0.78).clamp(0.0, 1.0);
      case 'normal':
      default:
        return (base * 0.90).clamp(0.0, 1.0);
    }
  }

  List<double> _headphoneCompensation(String profile) {
    final lower = profile.toLowerCase();
    if (lower.contains('sony') || lower.contains('xm5')) {
      return const [-1.5, -1.0, 1.0, 2.0, 1.5];
    }
    if (lower.contains('airpods')) {
      return const [1.5, 0.5, 1.5, 0.5, -0.5];
    }
    if (lower.contains('sennheiser') || lower.contains('hd 600')) {
      return const [2.5, 0.5, 0.0, 0.5, 1.5];
    }
    if (lower.contains('iem') || lower.contains('in-ear')) {
      return const [3.0, 1.5, -0.5, 1.0, 2.0];
    }
    return const [0.0, 0.0, 0.0, 0.0, 0.0];
  }

  ({List<double> bands, int reverbPreset, double minVirtualizer}) _soundStyleFx(
    SoundStylePreset style,
  ) {
    switch (style) {
      case SoundStylePreset.slowedReverb:
        return (bands: const [2.0, 1.0, 0.0, -1.5, -2.5], reverbPreset: 4, minVirtualizer: 0.45);
      case SoundStylePreset.concert:
        return (bands: const [1.5, 0.0, 2.0, 1.5, 2.0], reverbPreset: 5, minVirtualizer: 0.65);
      case SoundStylePreset.eightD:
        return (bands: const [1.0, 0.5, 0.0, 1.0, 1.5], reverbPreset: 6, minVirtualizer: 0.88);
      case SoundStylePreset.lofi:
        return (bands: const [2.5, 1.5, -1.0, -3.0, -4.5], reverbPreset: 1, minVirtualizer: 0.25);
      case SoundStylePreset.spedUp:
      case SoundStylePreset.nightcore:
        return (bands: const [0.0, 0.0, 0.5, 1.5, 2.0], reverbPreset: 0, minVirtualizer: 0.0);
      case SoundStylePreset.normal:
        return (bands: const [0.0, 0.0, 0.0, 0.0, 0.0], reverbPreset: 0, minVirtualizer: 0.0);
    }
  }

  Future<void> syncAudioFx() async {
    final s = _ref.read(settingsProvider);
    final isPhoneSpeaker = state.outputDeviceName.toLowerCase().contains('speaker');
    final bypassForSpeaker = s.disableEqOnPhoneSpeaker && isPhoneSpeaker;
    final bypassForBitPerfect = state.bitPerfectActive && s.bitPerfectUsbDac;
    if (_androidAudioSessionId <= 0) return;

    final styleFx = _soundStyleFx(state.soundStyle);
    final hpComp = _headphoneCompensation(s.eqHeadphoneProfile);
    final hpActive = hpComp.any((v) => v.abs() > 0.01);
    final styleActive = state.soundStyle != SoundStylePreset.normal;
    final normMakeupDb = !s.normalizeVolume
        ? 0.0
        : switch (s.normalizeTargetLufs) {
            'agresif' || 'aggressive' => 2.8,
            'normal' => 0.8,
            _ => 0.0,
          };

    final combinedBands = List<double>.generate(5, (i) {
      final base = s.eqEnabled && i < s.eqBands.length ? s.eqBands[i] : 0.0;
      return (base + hpComp[i] + styleFx.bands[i]).clamp(-12.5, 12.5);
    });
    final effectiveEnabled = (s.eqEnabled ||
            hpActive ||
            styleActive ||
            normMakeupDb > 0.05 ||
            s.bassBoostLevel > 0.01 ||
            s.virtualizerLevel > 0.01 ||
            s.eqPreampDb > 0.05) &&
        !bypassForSpeaker;
    final effectiveVirt = max(s.virtualizerLevel, styleFx.minVirtualizer).clamp(0.0, 1.0);
    final effectivePreamp = (s.eqPreampDb + normMakeupDb).clamp(0.0, 12.0);

    await _ref.read(devicePermissionsProvider.notifier).applyAudioFx(
          sessionId: _androidAudioSessionId,
          enabled: effectiveEnabled,
          bandsDb: combinedBands,
          bassBoost: s.bassBoostLevel,
          virtualizer: effectiveVirt,
          preampDb: effectivePreamp,
          reverbPreset: styleFx.reverbPreset,
          bypassForBitPerfect: bypassForBitPerfect || bypassForSpeaker,
        );
  }

  void _onPlaybackProgressTick(Duration pos) {
    final track = state.currentTrack;
    final dur = state.duration;
    if (track == null || !_player.playing || dur.inSeconds < 6) return;

    // Scrobble once after 50% or 45s playback
    if (_scrobbledSeq != _playSeq &&
        dur.inSeconds >= 15 &&
        (pos.inMilliseconds >= dur.inMilliseconds * 0.5 || pos.inSeconds >= 45)) {
      _scrobbledSeq = _playSeq;
      unawaited(_ref.read(integrationsServiceProvider.notifier).scrobbleTrack(track));
    }

    // Always pre-resolve the next track before the current one ends so background
    // transitions start immediately without stalling on network resolution.
    final s = _ref.read(settingsProvider);
    final remainingMs = dur.inMilliseconds - pos.inMilliseconds;
    final reachedPreloadWindow =
        pos.inMilliseconds >= dur.inMilliseconds * 0.55 ||
            (dur.inSeconds >= 20 && remainingMs <= 25000);
    if (!_preloadedNextForSeq &&
        state.repeat != RepeatSetting.one &&
        !state.stopAfterCurrentTrack &&
        reachedPreloadWindow) {
      _preloadedNextForSeq = true;
      unawaited(_preloadNextTrackStream());
    }

    // Trigger Crossfade / Automix near track end
    final effectiveFadeSec = s.crossfadeSeconds > 0.4
        ? s.crossfadeSeconds
        : (s.automixEnabled ? 4.5 : 0.0);
    if (effectiveFadeSec > 0.4 &&
        !_crossfadingNow &&
        !_isStartingTrack &&
        state.repeat != RepeatSetting.one &&
        !state.stopAfterCurrentTrack &&
        state.hasNext &&
        state.queue.length > 1) {
      final fadeMs = (effectiveFadeSec * 1000).round();
      if (remainingMs > 650 && remainingMs <= fadeMs) {
        unawaited(_triggerCrossfadeNext(Duration(milliseconds: remainingMs)));
      }
    }
  }

  int? _peekNextIndex() {
    if (state.queue.isEmpty) return null;
    if (state.shuffle && state.queue.length > 1) {
      return (state.currentIndex + 1) % state.queue.length;
    }
    final idx = state.currentIndex + 1;
    if (idx < state.queue.length) return idx;
    if (state.repeat == RepeatSetting.all) return 0;
    return null;
  }

  Future<void> _preloadNextTrackStream() async {
    final nextIdx = _peekNextIndex();
    if (nextIdx == null || nextIdx < 0 || nextIdx >= state.queue.length) return;
    final nextTrack = state.queue[nextIdx];
    if (nextTrack.isLocalFile) return;
    final offline = _ref.read(libraryProvider).getDownloadedTrack(nextTrack.id);
    if (offline?.localAudioPath != null &&
        await File(offline!.localAudioPath!).exists()) {
      return;
    }
    try {
      final quality = await _resolveEffectiveAudioQuality();
      await _ref.read(apiClientProvider).resolveAudioStream(
            nextTrack.id,
            quality: quality,
          );
    } catch (_) {}
  }

  Future<void> _triggerCrossfadeNext(Duration fadeDuration) async {
    if (_crossfadingNow || _isStartingTrack) return;
    final nextIdx = _peekNextIndex();
    if (nextIdx == null || nextIdx < 0 || nextIdx >= state.queue.length) return;

    final nextTrack = state.queue[nextIdx];
    final currentTrack = state.currentTrack;
    final seq = _playSeq;
    final s = _ref.read(settingsProvider);
    final automix = s.automixEnabled;
    _crossfadingNow = true;
    _crossfadeTimer?.cancel();

    final curBpm = currentTrack != null ? estimateTrackBpm(currentTrack) : 112;
    final nxtBpm = estimateTrackBpm(nextTrack);
    final matchRatio = automix
        ? (curBpm / nxtBpm).clamp(0.93, 1.07)
        : 1.0;

    if (mounted) {
      state = state.copyWith(automixTransitionActive: automix);
    }

    bool mixStarted = false;
    try {
      final offline = _ref.read(libraryProvider).getDownloadedTrack(nextTrack.id);
      if (nextTrack.isLocalFile &&
          await File(nextTrack.localAudioPath!).exists()) {
        await _mixPlayer.setAudioSource(AudioSource.file(nextTrack.localAudioPath!));
      } else if (offline?.localAudioPath != null &&
          await File(offline!.localAudioPath!).exists()) {
        await _mixPlayer.setAudioSource(AudioSource.file(offline.localAudioPath!));
      } else {
        final effectiveQuality = await _resolveEffectiveAudioQuality();
        final resolved = await _ref.read(apiClientProvider).resolveAudioStream(
              nextTrack.id,
              quality: effectiveQuality,
            );
        await _mixPlayer.setAudioSource(
          AudioSource.uri(
            Uri.parse(resolved.url),
            headers: resolved.headers,
          ),
        );
      }
      if (!mounted || seq != _playSeq) {
        _crossfadingNow = false;
        await _mixPlayer.stop().catchError((_) {});
        return;
      }
      await _mixPlayer.setVolume(0.02).catchError((_) {});
      if (automix) {
        await _mixPlayer.setSpeed(state.playbackSpeed * matchRatio).catchError((_) {});
      }
      await _mixPlayer.play();
      mixStarted = true;
    } catch (_) {
      mixStarted = false;
    }

    if (!mixStarted || !mounted || seq != _playSeq || _userPaused || !_wantsToPlay) {
      _crossfadingNow = false;
      unawaited(_mixPlayer.stop().catchError((_) {}));
      unawaited(_player.setVolume(_effectiveNormalizedVolume(state.volume)).catchError((_) {}));
      if (mounted && state.automixTransitionActive) {
        state = state.copyWith(automixTransitionActive: false);
      }
      if (mounted &&
          seq == _playSeq &&
          _wantsToPlay &&
          !_userPaused &&
          _player.processingState == ProcessingState.completed &&
          !_handlingCompletion) {
        unawaited(_handleTrackCompleted());
      }
      return;
    }

    const totalSteps = 16;
    final stepMs = (fadeDuration.inMilliseconds ~/ totalSteps).clamp(70, 750);
    var step = 0;

    _crossfadeTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) async {
      if (!mounted || seq != _playSeq) {
        timer.cancel();
        _crossfadingNow = false;
        unawaited(_mixPlayer.stop().catchError((_) {}));
        return;
      }
      step += 1;
      final t = (step / totalSteps).clamp(0.0, 1.0);
      final targetVol = _effectiveNormalizedVolume(state.volume);
      final outVol = (targetVol * cos(t * pi * 0.5)).clamp(0.0, 1.0);
      final inVol = (targetVol * sin(t * pi * 0.5)).clamp(0.0, 1.0);

      unawaited(_player.setVolume(outVol).catchError((_) {}));
      unawaited(_mixPlayer.setVolume(inVol).catchError((_) {}));
      if (automix) {
        final glideSpeed = state.playbackSpeed * (matchRatio + (1.0 - matchRatio) * t);
        unawaited(_mixPlayer.setSpeed(glideSpeed).catchError((_) {}));
      }

      final curCompleted = _player.processingState == ProcessingState.completed;
      if (step >= totalSteps || curCompleted) {
        timer.cancel();
        final handoffPos = _mixPlayer.position;
        unawaited(_mixPlayer.stop().catchError((_) {}));
        _crossfadingNow = false;
        await _startTrackAt(
          nextTrack,
          state.queue,
          nextIdx,
          contextName: state.playingContext,
          autoAdvance: true,
          initialPosition: handoffPos > const Duration(milliseconds: 250)
              ? handoffPos
              : null,
          automixFromRatio: automix ? matchRatio : null,
        );
      }
    });
  }

  void _cancelCrossfade() {
    _crossfadeTimer?.cancel();
    _crossfadeTimer = null;
    if (_crossfadingNow) {
      _crossfadingNow = false;
      unawaited(_mixPlayer.stop().catchError((_) {}));
      unawaited(_player.setVolume(_effectiveNormalizedVolume(state.volume)).catchError((_) {}));
      if (state.automixTransitionActive && mounted) {
        state = state.copyWith(automixTransitionActive: false);
      }
    }
  }

  Future<void> setSkipSilence(bool enabled) async {
    await _player.setSkipSilenceEnabled(enabled).catchError((_) {});
  }

  Future<void> _recoverFromMidStreamError(MusicItem track) async {
    if (_recoveringPlaybackError) return;
    _recoveringPlaybackError = true;
    final resumePos = state.position > const Duration(seconds: 1)
        ? state.position
        : (_activeTrackId == track.id ? _activeTrackPosition : Duration.zero);
    final seq = _playSeq;
    try {
      if (track.isLocalFile && await File(track.localAudioPath!).exists()) {
        return;
      }
      final offline = _ref.read(libraryProvider).getDownloadedTrack(track.id);
      if (offline?.localAudioPath != null &&
          await File(offline!.localAudioPath!).exists()) {
        return;
      }
      await _setWakeLock(true, forceRenew: true);
      final thumbUrl = track.bestThumbUrl(size: 500);
      final mediaItem = MediaItem(
        id: track.id,
        album: track.album?.name ?? 'Archys',
        title: track.title,
        artist: track.artistDisplay,
        duration: state.duration > Duration.zero ? state.duration : null,
        artUri: thumbUrl != null ? Uri.tryParse(thumbUrl) : null,
      );
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          if (attempt > 0) {
            await Future<void>.delayed(const Duration(milliseconds: 600));
            if (!mounted || seq != _playSeq || _userPaused || !_wantsToPlay) return;
          }
          final effectiveQuality = await _resolveEffectiveAudioQuality();
          final api = _ref.read(apiClientProvider);
          final refreshed = await api.resolveAudioStream(
            track.id,
            quality: effectiveQuality,
            forceRefresh: true,
          );
          if (!mounted || seq != _playSeq || _userPaused || !_wantsToPlay) return;
          await _player.setAudioSource(
            AudioSource.uri(
              Uri.parse(refreshed.url),
              headers: refreshed.headers,
              tag: mediaItem,
            ),
            initialPosition: resumePos > Duration.zero ? resumePos : null,
          );
          if (!mounted || seq != _playSeq || _userPaused || !_wantsToPlay) return;
          await _activateSession();
          await _player.play();
          state = state.copyWith(isBuffering: false, clearError: true);
          return;
        } catch (_) {}
      }
    } finally {
      _recoveringPlaybackError = false;
    }
  }

  Future<void> playTrack(
    MusicItem track, {
    List<MusicItem>? queue,
    String? contextName,
    bool? preserveShuffle,
  }) async {
    if (track.id.isEmpty) return;

    final s = _ref.read(settingsProvider);
    List<MusicItem> nextQueue = List<MusicItem>.from(state.queue);
    int nextIndex = state.currentIndex;
    bool nextShuffle = state.shuffle;

    if (queue != null && queue.isNotEmpty) {
      nextQueue = queue.where((t) => t.id.isNotEmpty).toList();
      nextIndex = nextQueue.indexWhere((t) => t.id == track.id);
      if (nextIndex == -1) {
        nextQueue.insert(0, track);
        nextIndex = 0;
      }
      if (preserveShuffle == true) {
        nextShuffle = true;
      } else if (!s.shufflePersists) {
        nextShuffle = false;
      }
    } else {
      final existingIdx = nextQueue.indexWhere((t) => t.id == track.id);
      if (existingIdx != -1) {
        nextIndex = existingIdx;
      } else {
        nextQueue.insert(0, track);
        nextIndex = 0;
      }
      if (preserveShuffle != true && !s.shufflePersists && queue != null) {
        nextShuffle = false;
      }
    }

    await _startTrackAt(
      track,
      nextQueue,
      nextIndex,
      contextName: contextName ?? track.album?.name ?? state.playingContext,
      shuffleOverride: nextShuffle,
    );
  }

  Future<void> _startTrackAt(
    MusicItem track,
    List<MusicItem> queue,
    int index, {
    String? contextName,
    bool autoAdvance = false,
    Duration? initialPosition,
    double? automixFromRatio,
    bool? shuffleOverride,
  }) async {
    _cancelCrossfade();
    final seq = ++_playSeq;
    _isStartingTrack = true;
    _handlingCompletion = false;
    _preloadedNextForSeq = false;
    _userPaused = false;
    _pausedByInterruption = false;
    _wantsToPlay = true;
    _activeTrackId = track.id;
    _activeTrackPosition = initialPosition ?? Duration.zero;
    unawaited(_setWakeLock(true, forceRenew: true));
    if (!autoAdvance) {
      _consecutiveErrors = 0;
    }

    if (_recentAutoplayIds.length >= 150) {
      _recentAutoplayIds.remove(_recentAutoplayIds.first);
    }
    _recentAutoplayIds.add(track.id);

    final fallbackDuration = track.durationSeconds != null
        ? Duration(seconds: track.durationSeconds!)
        : Duration.zero;
    final bpm = estimateTrackBpm(track);

    state = state.copyWith(
      currentTrack: track,
      queue: queue,
      currentIndex: index,
      playingContext: contextName ?? track.album?.name ?? 'Mix ${track.title}',
      shuffle: shuffleOverride ?? state.shuffle,
      position: initialPosition ?? Duration.zero,
      duration: fallbackDuration,
      isPlaying: false,
      isBuffering: true,
      clearLyrics: true,
      loadingLyrics: true,
      clearSongDetail: true,
      clearError: true,
      clearLoopStart: true,
      clearLoopEnd: true,
      audioCodecLabel: track.audioCodec ?? (track.isLocalFile ? 'Lokal' : 'AAC'),
      sampleRateHz: track.sampleRateHz,
      bitDepth: track.bitDepth,
      bitrateKbps: track.bitrateKbps,
      isLossless: track.isLossless,
      isHiRes: track.isHiRes,
      estimatedBpm: bpm,
      automixTransitionActive: automixFromRatio != null,
    );
    _persistQueueState();

    // Silence the previous track on manual switches without stopping AudioService,
    // so Android keeps the media foreground service alive across track transitions.
    if (!autoAdvance && _player.playing) {
      await _player.pause().catchError((_) {});
      if (!mounted || seq != _playSeq) return;
    }

    unawaited(_ref.read(libraryProvider.notifier).recordPlay(track));
    unawaited(_ref.read(integrationsServiceProvider.notifier).onTrackStarted(track));
    unawaited(_extractDynamicColor(track));
    unawaited(_fetchLyrics(track));
    unawaited(_fetchSongDetail(track));
    unawaited(refreshAudioOutputInfo());

    final settings = _ref.read(settingsProvider);
    final api = _ref.read(apiClientProvider);
    unawaited(
      MusicApiClient.pruneTempCaches(
        songCacheEnabled: settings.songCacheEnabled,
        songCacheLimitMb: settings.songCacheLimitMb,
        imageCacheLimitMb: settings.imageCacheLimitMb,
      ),
    );

    try {
      final offline = _ref.read(libraryProvider).getDownloadedTrack(track.id);
      final thumbUrl = track.bestThumbUrl(size: 500);
      final mediaItem = MediaItem(
        id: track.id,
        album: track.album?.name ?? 'Archys',
        title: track.title,
        artist: track.artistDisplay,
        duration: fallbackDuration > Duration.zero ? fallbackDuration : null,
        artUri: thumbUrl != null ? Uri.tryParse(thumbUrl) : null,
      );

      final isDirectLocal =
          track.isLocalFile && await File(track.localAudioPath!).exists();
      final offlinePath = offline?.localAudioPath;
      final isOfflineFile = !isDirectLocal &&
          offlinePath != null &&
          await File(offlinePath).exists();
      if (!mounted || seq != _playSeq) return;

      final effectiveQuality = await _resolveEffectiveAudioQuality();

      if (isDirectLocal) {
        await _player.setAudioSource(
          AudioSource.file(track.localAudioPath!, tag: mediaItem),
          initialPosition: initialPosition,
        );
      } else if (isOfflineFile) {
        await _player.setAudioSource(
          AudioSource.file(offlinePath, tag: mediaItem),
          initialPosition: initialPosition,
        );
        state = state.copyWith(
          audioCodecLabel: offline?.audioCodec ?? 'Offline',
          sampleRateHz: offline?.sampleRateHz,
          bitDepth: offline?.bitDepth,
          bitrateKbps: offline?.bitrateKbps,
          isLossless: offline?.isLossless ?? false,
          isHiRes: offline?.isHiRes ?? false,
        );
      } else {
        ResolvedMediaStream resolved;
        try {
          resolved = await api.resolveAudioStream(
            track.id,
            quality: effectiveQuality,
          );
        } catch (_) {
          if (!mounted || seq != _playSeq) return;
          await Future<void>.delayed(const Duration(milliseconds: 450));
          if (!mounted || seq != _playSeq) return;
          resolved = await api.resolveAudioStream(
            track.id,
            quality: effectiveQuality,
            forceRefresh: true,
          );
        }
        if (!mounted || seq != _playSeq) return;
        state = state.copyWith(
          audioCodecLabel: resolved.displayCodec,
          sampleRateHz: resolved.sampleRateHz,
          bitrateKbps: resolved.bitrateKbps > 0 ? resolved.bitrateKbps : null,
          isLossless: resolved.displayCodec == 'FLAC' || resolved.displayCodec == 'ALAC',
          isHiRes: (resolved.sampleRateHz ?? 0) > 48000,
        );
        try {
          await _player.setAudioSource(
            AudioSource.uri(
              Uri.parse(resolved.url),
              headers: resolved.headers,
              tag: mediaItem,
            ),
            initialPosition: initialPosition,
          );
        } catch (_) {
          if (!mounted || seq != _playSeq) return;
          final refreshed = await api.resolveAudioStream(
            track.id,
            quality: effectiveQuality,
            forceRefresh: true,
          );
          if (!mounted || seq != _playSeq) return;
          await _player.setAudioSource(
            AudioSource.uri(
              Uri.parse(refreshed.url),
              headers: refreshed.headers,
              tag: mediaItem,
            ),
            initialPosition: initialPosition,
          );
        }
      }

      if (!mounted || seq != _playSeq) return;
      await _player.setVolume(_effectiveNormalizedVolume(state.volume)).catchError((_) {});
      await _player.setSkipSilenceEnabled(settings.skipSilence).catchError((_) {});
      if (state.playbackSpeed != 1.0) {
        await _player.setSpeed(state.playbackSpeed).catchError((_) {});
      }
      if (state.pitch != 1.0) {
        await _player.setPitch(state.pitch).catchError((_) {});
      }
      await _activateSession();
      _isStartingTrack = false;
      await _player.play();
      if (!mounted || seq != _playSeq) return;
      _consecutiveErrors = 0;
      unawaited(syncAudioFx());
      state = state.copyWith(
        isPlaying: _player.playing,
        isBuffering: false,
        automixTransitionActive: false,
        clearError: true,
      );
      unawaited(_preloadNextTrackStream());
    } catch (err) {
      if (!mounted || seq != _playSeq) return;
      _isStartingTrack = false;
      _consecutiveErrors += 1;

      final friendlyMsg = err is MusicApiException && err.message.trim().isNotEmpty
          ? err.message.trim()
          : 'Tidak dapat memutar lagu ini sekarang. Ketuk putar untuk coba lagi.';

      // Auto-advance gracefully when advancing through queue tracks or when autoSkipOnError is enabled.
      if ((autoAdvance || settings.autoSkipOnError) &&
          queue.length > 1 &&
          _consecutiveErrors < 3) {
        state = state.copyWith(
          isBuffering: false,
          isPlaying: false,
          automixTransitionActive: false,
          errorMessage: 'Lagu tidak tersedia — melompat ke berikutnya...',
        );
        await Future<void>.delayed(const Duration(milliseconds: 550));
        if (!mounted || seq != _playSeq || _userPaused || !_wantsToPlay) return;
        await skipNext(autoAdvance: true);
        return;
      }

      _wantsToPlay = false;
      unawaited(_setWakeLock(false));
      state = state.copyWith(
        isBuffering: false,
        isPlaying: false,
        automixTransitionActive: false,
        errorMessage: friendlyMsg,
      );
    }

    if (mounted &&
        seq == _playSeq &&
        (settings.autoRadio || settings.autoAddQueueTracks) &&
        !track.isLocalFile &&
        queue.length <= index + 2) {
      unawaited(_appendRadioTracks(track.id));
    }
  }

  Future<void> _extractDynamicColor(MusicItem track) async {
    if (!_ref.read(settingsProvider).dynamicAlbumColors) {
      state = state.copyWith(clearDynamicColor: true);
      return;
    }
    final url = track.bestThumbUrl(size: 300);
    if (url == null) {
      state = state.copyWith(clearDynamicColor: true);
      return;
    }
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        CachedNetworkImageProvider(url),
        maximumColorCount: 8,
      );
      if (state.currentTrack?.id != track.id) return;
      final picked = palette.vibrantColor?.color ??
          palette.darkVibrantColor?.color ??
          palette.mutedColor?.color ??
          palette.dominantColor?.color;
      if (picked != null) {
        final hsl = HSLColor.fromColor(picked);
        final isYellowGreen = hsl.hue >= 45 && hsl.hue <= 88;
        final balanced = hsl
            .withSaturation(hsl.saturation.clamp(0.36, 0.76))
            .withLightness(
              hsl.lightness.clamp(0.30, isYellowGreen ? 0.42 : 0.52),
            )
            .toColor();
        state = state.copyWith(dynamicColor: balanced);
      } else {
        state = state.copyWith(clearDynamicColor: true);
      }
    } catch (_) {
      if (state.currentTrack?.id == track.id) {
        state = state.copyWith(dynamicColor: AppColors.horizonBlue);
      }
    }
  }

  Future<void> _fetchLyrics(MusicItem track) async {
    try {
      final res = await _ref.read(apiClientProvider).getLyrics(
            track.id,
            title: track.title,
            artist: track.artistDisplay,
            durationSeconds: track.durationSeconds,
          );
      if (state.currentTrack?.id != track.id) return;
      state = state.copyWith(lyrics: res, loadingLyrics: false);
      await enrichLyrics();
    } catch (_) {
      if (state.currentTrack?.id == track.id) {
        state = state.copyWith(loadingLyrics: false);
      }
    }
  }

  Future<void> enrichLyrics() async {
    final track = state.currentTrack;
    final currentLyrics = state.lyrics;
    if (track == null || currentLyrics == null || currentLyrics.lines.isEmpty) return;
    final settings = _ref.read(settingsProvider);
    final wantRomanize = settings.romanizeLyrics;
    final wantTranslate = settings.aiTranslateLyrics;
    if (!wantRomanize && !wantTranslate) return;

    final alreadyHasRoman = !wantRomanize ||
        currentLyrics.lines.any((l) => l.romanized != null && l.romanized!.isNotEmpty);
    final alreadyHasTrans = !wantTranslate ||
        currentLyrics.lines.any((l) => l.translated != null && l.translated!.isNotEmpty);
    if (alreadyHasRoman && alreadyHasTrans) return;

    try {
      final targetLang = settings.appLanguage.code == 'en' ? 'en' : 'id';
      final assisted = await _ref.read(apiClientProvider).getLyricsAssist(
            lines: currentLyrics.lines.map((l) => l.text).toList(),
            targetLang: targetLang,
            romanize: wantRomanize,
            translate: wantTranslate,
          );
      if (state.currentTrack?.id != track.id || assisted.isEmpty) return;
      final updatedLines = <LyricLine>[];
      for (var i = 0; i < currentLyrics.lines.length; i++) {
        final orig = currentLyrics.lines[i];
        final extra = i < assisted.length ? assisted[i] : null;
        updatedLines.add(
          orig.copyWith(
            romanized: extra?.romanized ?? orig.romanized,
            translated: extra?.translated ?? orig.translated,
          ),
        );
      }
      state = state.copyWith(lyrics: currentLyrics.copyWith(lines: updatedLines));
    } catch (_) {}
  }

  Future<void> refreshLyrics() async {
    final track = state.currentTrack;
    if (track == null) return;
    state = state.copyWith(loadingLyrics: true, clearLyrics: true);
    await _fetchLyrics(track);
  }

  Future<void> _fetchSongDetail(MusicItem track) async {
    try {
      final detail = await _ref.read(apiClientProvider).getSongDetail(track.id);
      if (state.currentTrack?.id != track.id) return;
      state = state.copyWith(songDetail: detail);
    } catch (_) {}
  }

  Future<void> _appendRadioTracks(String seedId) async {
    try {
      final s = _ref.read(settingsProvider);
      final radio = await _ref.read(apiClientProvider).getRadioQueue(seedId);
      if (state.currentTrack?.id != seedId || radio.isEmpty) return;
      final existing = state.queue.map((e) => e.id).toSet();
      final additions = radio.where((t) {
        if (s.hideExplicitContent && t.isExplicitContent) return false;
        if ((s.noDuplicatesInQueue || s.noRepeatsInAutoplay) && existing.contains(t.id)) {
          return false;
        }
        if (s.noRepeatsInAutoplay && _recentAutoplayIds.contains(t.id)) {
          return false;
        }
        return true;
      }).toList();
      if (additions.isNotEmpty) {
        state = state.copyWith(queue: [...state.queue, ...additions]);
        _preloadedNextForSeq = false;
        _persistQueueState();
      }
    } catch (_) {}
  }

  Future<void> _handleTrackCompleted() async {
    if (_handlingCompletion || _isStartingTrack) return;
    _handlingCompletion = true;
    try {
      if (state.stopAfterCurrentTrack) {
        _wantsToPlay = false;
        _userPaused = true;
        unawaited(_setWakeLock(false));
        await _player.pause();
        await _player.seek(Duration.zero);
        state = state.copyWith(stopAfterCurrentTrack: false, clearSleepTimer: true);
        return;
      }
      if (state.repeat == RepeatSetting.one) {
        _wantsToPlay = true;
        unawaited(_setWakeLock(true, forceRenew: true));
        await _activateSession();
        await _player.seek(Duration.zero);
        await _player.play();
        return;
      }
      await skipNext(autoAdvance: true);
    } finally {
      _handlingCompletion = false;
    }
  }

  Future<void> onAppResumed() async {
    if (!mounted) return;
    if (_wantsToPlay && !_userPaused) {
      unawaited(_setWakeLock(true, forceRenew: true));
    }
    if (_isStartingTrack ||
        _handlingCompletion ||
        _crossfadingNow ||
        _recoveringPlaybackError) {
      return;
    }
    if (!_wantsToPlay || _userPaused || _pausedByInterruption) return;
    final track = state.currentTrack;
    if (track == null || track.id.isEmpty) return;

    final proc = _player.processingState;
    if (proc == ProcessingState.completed) {
      await _handleTrackCompleted();
      return;
    }
    if (!_player.playing && proc == ProcessingState.ready) {
      await _activateSession();
      await _player.play().catchError((_) {});
      return;
    }
    if (!_player.playing && proc == ProcessingState.idle) {
      final dur = state.duration;
      final resumePos = state.position > const Duration(seconds: 1)
          ? state.position
          : (_activeTrackId == track.id ? _activeTrackPosition : Duration.zero);
      if (dur > const Duration(seconds: 4) &&
          resumePos >= dur - const Duration(seconds: 2)) {
        await _handleTrackCompleted();
        return;
      }
      await _startTrackAt(
        track,
        state.queue,
        state.currentIndex.clamp(0, max(0, state.queue.length - 1)),
        contextName: state.playingContext,
        autoAdvance: true,
        initialPosition: resumePos > const Duration(seconds: 1) ? resumePos : null,
      );
    }
  }

  Future<void> togglePlayPause() async {
    final track = state.currentTrack;
    if (track == null) return;
    if (state.errorMessage != null ||
        (_player.processingState == ProcessingState.idle && !_player.playing) ||
        _player.processingState == ProcessingState.completed) {
      final completed = _player.processingState == ProcessingState.completed &&
          state.errorMessage == null;
      final resumePos = completed
          ? null
          : (state.position > const Duration(seconds: 1)
              ? state.position
              : (_activeTrackId == track.id &&
                      _activeTrackPosition > const Duration(seconds: 1)
                  ? _activeTrackPosition
                  : null));
      await _startTrackAt(
        track,
        state.queue,
        state.currentIndex.clamp(0, max(0, state.queue.length - 1)),
        contextName: state.playingContext,
        initialPosition: resumePos,
      );
      return;
    }
    if (_player.playing) {
      _cancelCrossfade();
      _wantsToPlay = false;
      _userPaused = true;
      _pausedByInterruption = false;
      unawaited(_setWakeLock(false));
      await _player.pause();
    } else {
      _wantsToPlay = true;
      _userPaused = false;
      _pausedByInterruption = false;
      unawaited(_setWakeLock(true, forceRenew: true));
      await _activateSession();
      await _player.play();
    }
  }

  Future<void> seek(Duration position) async {
    if (state.currentTrack?.id == _activeTrackId) {
      _activeTrackPosition = position;
    }
    await _player.seek(position);
  }

  Future<void> seekRelative(Duration delta) async {
    final total = state.duration;
    final targetMs = (state.position + delta).inMilliseconds;
    final maxMs = total.inMilliseconds > 0 ? total.inMilliseconds : 1 << 30;
    final clamped = Duration(milliseconds: targetMs.clamp(0, maxMs));
    if (state.currentTrack?.id == _activeTrackId) {
      _activeTrackPosition = clamped;
    }
    await _player.seek(clamped);
  }

  void setLoopA() {
    final pos = state.position;
    final existingB = state.loopEnd;
    if (existingB != null && pos >= existingB) {
      state = state.copyWith(loopStart: pos, clearLoopEnd: true);
    } else {
      state = state.copyWith(loopStart: pos);
    }
  }

  void setLoopB() {
    final pos = state.position;
    final existingA = state.loopStart;
    if (existingA == null) {
      final fallbackA = Duration(
        milliseconds: (pos.inMilliseconds - 8000).clamp(0, pos.inMilliseconds),
      );
      state = state.copyWith(loopStart: fallbackA, loopEnd: pos);
      return;
    }
    if (pos <= existingA + const Duration(milliseconds: 500)) {
      return;
    }
    state = state.copyWith(loopEnd: pos);
  }

  void clearABLoop() {
    state = state.copyWith(clearLoopStart: true, clearLoopEnd: true);
  }

  Future<void> skipNext({bool autoAdvance = false}) async {
    if (state.queue.isEmpty) return;
    int nextIdx;
    if (state.shuffle && state.queue.length > 1) {
      do {
        nextIdx = _rng.nextInt(state.queue.length);
      } while (nextIdx == state.currentIndex);
    } else {
      nextIdx = state.currentIndex + 1;
      if (nextIdx >= state.queue.length) {
        if (state.repeat == RepeatSetting.all) {
          nextIdx = 0;
        } else {
          final cur = state.currentTrack;
          final s = _ref.read(settingsProvider);
          if (cur != null &&
              !cur.isLocalFile &&
              (s.autoRadio || s.autoAddQueueTracks)) {
            await _appendRadioTracks(cur.id);
          }
          if (state.currentIndex + 1 < state.queue.length) {
            nextIdx = state.currentIndex + 1;
          } else {
            _wantsToPlay = false;
            _userPaused = true;
            unawaited(_setWakeLock(false));
            await _player.pause();
            return;
          }
        }
      }
    }
    await _startTrackAt(
      state.queue[nextIdx],
      state.queue,
      nextIdx,
      contextName: state.playingContext,
      autoAdvance: autoAdvance,
    );
  }

  Future<void> skipPrevious() async {
    if (state.queue.isEmpty) return;
    if (state.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }
    final prevIdx = state.currentIndex > 0 ? state.currentIndex - 1 : state.queue.length - 1;
    await _startTrackAt(state.queue[prevIdx], state.queue, prevIdx, contextName: state.playingContext);
  }

  void toggleShuffle() {
    state = state.copyWith(shuffle: !state.shuffle);
    _preloadedNextForSeq = false;
    _persistQueueState();
  }

  void cycleRepeat() {
    final next = RepeatSetting.values[(state.repeat.index + 1) % RepeatSetting.values.length];
    state = state.copyWith(repeat: next);
  }

  void toggleQueueLock() {
    state = state.copyWith(queueLocked: !state.queueLocked);
    _persistQueueState();
  }

  void playNextInQueue(MusicItem track) {
    final s = _ref.read(settingsProvider);
    final list = List<MusicItem>.from(state.queue);
    if (list.isEmpty) {
      playTrack(track);
      return;
    }
    if (s.noDuplicatesInQueue && list.any((t) => t.id == track.id)) {
      return;
    }
    final insertAt = (state.currentIndex + 1).clamp(0, list.length);
    list.insert(insertAt, track);
    _preloadedNextForSeq = false;
    state = state.copyWith(queue: list);
    _persistQueueState();
  }

  void addToQueue(MusicItem track) {
    if (state.currentTrack == null) {
      playTrack(track);
      return;
    }
    final s = _ref.read(settingsProvider);
    if (s.noDuplicatesInQueue && state.queue.any((t) => t.id == track.id)) {
      return;
    }
    _preloadedNextForSeq = false;
    state = state.copyWith(queue: [...state.queue, track]);
    _persistQueueState();
  }

  void removeFromQueue(int index) {
    if (state.queueLocked) return;
    if (index < 0 || index >= state.queue.length || index == state.currentIndex) return;
    final list = List<MusicItem>.from(state.queue)..removeAt(index);
    final newIdx = index < state.currentIndex ? state.currentIndex - 1 : state.currentIndex;
    _preloadedNextForSeq = false;
    state = state.copyWith(queue: list, currentIndex: newIdx);
    _persistQueueState();
  }

  Future<void> playShuffled(List<MusicItem> tracks, {String? contextName}) async {
    final hideExplicit = _ref.read(settingsProvider).hideExplicitContent;
    final playable = tracks
        .where((t) => t.id.isNotEmpty && t.isPlayable && (!hideExplicit || !t.isExplicitContent))
        .toList();
    if (playable.isEmpty) return;
    playable.shuffle(_rng);
    await playTrack(
      playable.first,
      queue: playable,
      contextName: contextName,
      preserveShuffle: true,
    );
  }

  Future<void> setVolume(double vol) async {
    final clamped = vol.clamp(0.0, 1.0);
    await _player.setVolume(_effectiveNormalizedVolume(clamped)).catchError((_) {});
    if (clamped <= 0.005 && _ref.read(settingsProvider).pauseAtZeroVolume && _player.playing) {
      _userPaused = true;
      await _player.pause().catchError((_) {});
    }
    state = state.copyWith(volume: clamped);
    _persistQueueState();
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.0);
    await _player.setSpeed(clamped).catchError((_) {});
    state = state.copyWith(playbackSpeed: clamped);
    _persistQueueState();
  }

  Future<void> setPitch(double pitch) async {
    final clamped = pitch.clamp(0.5, 1.5);
    await _player.setPitch(clamped).catchError((_) {});
    state = state.copyWith(pitch: clamped);
    _persistQueueState();
  }

  Future<void> setSoundStyle(SoundStylePreset style) async {
    await _player.setSpeed(style.speed).catchError((_) {});
    await _player.setPitch(style.pitch).catchError((_) {});
    state = state.copyWith(
      soundStyle: style,
      playbackSpeed: style.speed,
      pitch: style.pitch,
    );
    unawaited(syncAudioFx());
    _persistQueueState();
  }

  Future<void> resetTempoPitch() async {
    await setSoundStyle(SoundStylePreset.normal);
  }

  Future<void> startRadio(MusicItem seed) async {
    state = state.copyWith(isLoadingRadio: true);
    try {
      final s = _ref.read(settingsProvider);
      final radio = await _ref.read(apiClientProvider).getRadioQueue(seed.id);
      final combined = [
        seed,
        ...radio.where((t) {
          if (t.id == seed.id) return false;
          if (s.hideExplicitContent && t.isExplicitContent) return false;
          if (s.noRepeatsInAutoplay && _recentAutoplayIds.contains(t.id)) return false;
          return true;
        }),
      ];
      state = state.copyWith(isLoadingRadio: false);
      await playTrack(seed, queue: combined, contextName: 'Radio ${seed.title}');
    } catch (_) {
      state = state.copyWith(isLoadingRadio: false);
      await playTrack(seed, contextName: 'Radio ${seed.title}');
    }
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (state.queueLocked) return;
    if (oldIndex < 0 || oldIndex >= state.queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= state.queue.length) return;
    final list = List<MusicItem>.from(state.queue);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);

    var curIdx = state.currentIndex;
    if (oldIndex == curIdx) {
      curIdx = newIndex;
    } else if (oldIndex < curIdx && newIndex >= curIdx) {
      curIdx -= 1;
    } else if (oldIndex > curIdx && newIndex <= curIdx) {
      curIdx += 1;
    }
    state = state.copyWith(queue: list, currentIndex: curIdx);
    _persistQueueState();
  }

  void clearUpcomingQueue() {
    if (state.queueLocked) return;
    final cur = state.currentTrack;
    if (cur == null) {
      state = state.copyWith(queue: const [], currentIndex: -1);
      _persistQueueState();
      return;
    }
    state = state.copyWith(queue: [cur], currentIndex: 0);
    _persistQueueState();
  }

  void setSleepAfterTrack(bool enabled) {
    _sleepTimer?.cancel();
    state = state.copyWith(
      stopAfterCurrentTrack: enabled,
      clearSleepTimer: true,
    );
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (_preSleepVolume != null) {
      unawaited(_player.setVolume(_effectiveNormalizedVolume(state.volume)).catchError((_) {}));
      _preSleepVolume = null;
    }
    if (duration == null) {
      state = state.copyWith(clearSleepTimer: true, stopAfterCurrentTrack: false);
      return;
    }
    _preSleepVolume = state.volume;
    state = state.copyWith(sleepTimerRemaining: duration, stopAfterCurrentTrack: false);
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final rem = state.sleepTimerRemaining;
      final s = _ref.read(settingsProvider);
      if (rem == null || rem.inSeconds <= 1) {
        timer.cancel();
        if (s.sleepWaitTrackEnd && _player.playing) {
          final restoreVol = _preSleepVolume ?? state.volume;
          _preSleepVolume = null;
          unawaited(_player.setVolume(_effectiveNormalizedVolume(restoreVol)).catchError((_) {}));
          state = state.copyWith(clearSleepTimer: true, stopAfterCurrentTrack: true);
        } else {
          _wantsToPlay = false;
          _userPaused = true;
          _pausedByInterruption = false;
          unawaited(_setWakeLock(false));
          _player.pause();
          final restoreVol = _preSleepVolume ?? state.volume;
          _preSleepVolume = null;
          unawaited(_player.setVolume(_effectiveNormalizedVolume(restoreVol)).catchError((_) {}));
          state = state.copyWith(clearSleepTimer: true, stopAfterCurrentTrack: false);
        }
      } else {
        final nextSec = rem.inSeconds - 1;
        if (s.sleepFadeOut && !s.sleepWaitTrackEnd && nextSec <= 6) {
          final targetVol = (_preSleepVolume ?? state.volume) * (nextSec / 6.0);
          unawaited(_player.setVolume(targetVol.clamp(0.02, 1.0)).catchError((_) {}));
        }
        state = state.copyWith(sleepTimerRemaining: Duration(seconds: nextSec));
      }
    });
  }

  @override
  void dispose() {
    _wantsToPlay = false;
    unawaited(_setWakeLock(false));
    _sleepTimer?.cancel();
    _crossfadeTimer?.cancel();
    _scheduleClockTimer?.cancel();
    _settingsSub?.close();
    for (final s in _subs) {
      s.cancel();
    }
    _mixPlayer.dispose();
    _player.dispose();
    super.dispose();
  }
}

final playerProvider = StateNotifierProvider<PlayerNotifier, PlayerState>((ref) {
  return PlayerNotifier(ref);
});
