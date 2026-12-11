import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AudioOutputDevice {
  final int id;
  final String name;
  final String kind;
  final bool isUsbDac;
  final int maxSampleRateHz;
  final int maxBitDepth;

  const AudioOutputDevice({
    required this.id,
    required this.name,
    required this.kind,
    this.isUsbDac = false,
    this.maxSampleRateHz = 48000,
    this.maxBitDepth = 16,
  });

  factory AudioOutputDevice.fromMap(Map<String, dynamic> map) {
    return AudioOutputDevice(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: (map['name'] ?? 'Perangkat Audio').toString(),
      kind: (map['kind'] ?? 'Audio').toString(),
      isUsbDac: map['isUsbDac'] == true,
      maxSampleRateHz: (map['maxSampleRateHz'] as num?)?.toInt() ?? 48000,
      maxBitDepth: (map['maxBitDepth'] as num?)?.toInt() ?? 16,
    );
  }
}

class AudioOutputSnapshot {
  final String activeDeviceName;
  final String activeDeviceType;
  final bool usbDacConnected;
  final bool bitPerfectSupported;
  final bool bitPerfectActive;
  final int maxSampleRateHz;
  final int maxBitDepth;
  final List<AudioOutputDevice> devices;

  const AudioOutputSnapshot({
    this.activeDeviceName = 'Speaker Perangkat',
    this.activeDeviceType = 'Speaker Perangkat',
    this.usbDacConnected = false,
    this.bitPerfectSupported = false,
    this.bitPerfectActive = false,
    this.maxSampleRateHz = 48000,
    this.maxBitDepth = 16,
    this.devices = const [],
  });

  factory AudioOutputSnapshot.fromMap(Map<String, dynamic> map) {
    final rawDevs = map['devices'];
    final devs = <AudioOutputDevice>[];
    if (rawDevs is List) {
      for (final d in rawDevs) {
        if (d is Map) {
          devs.add(AudioOutputDevice.fromMap(Map<String, dynamic>.from(d)));
        }
      }
    }
    return AudioOutputSnapshot(
      activeDeviceName: (map['activeDeviceName'] ?? 'Speaker Perangkat').toString(),
      activeDeviceType: (map['activeDeviceType'] ?? 'Speaker Perangkat').toString(),
      usbDacConnected: map['usbDacConnected'] == true,
      bitPerfectSupported: map['bitPerfectSupported'] == true,
      bitPerfectActive: map['bitPerfectActive'] == true,
      maxSampleRateHz: (map['maxSampleRateHz'] as num?)?.toInt() ?? 48000,
      maxBitDepth: (map['maxBitDepth'] as num?)?.toInt() ?? 16,
      devices: devs,
    );
  }
}

class DevicePermissionSnapshot {
  final bool notificationsGranted;
  final bool batteryOptimizationIgnored;
  final bool bluetoothGranted;
  final bool microphoneGranted;
  final bool overlayGranted;
  final bool mediaAudioGranted;
  final int sdkInt;
  final bool loaded;

  const DevicePermissionSnapshot({
    this.notificationsGranted = true,
    this.batteryOptimizationIgnored = true,
    this.bluetoothGranted = true,
    this.microphoneGranted = false,
    this.overlayGranted = true,
    this.mediaAudioGranted = true,
    this.sdkInt = 34,
    this.loaded = false,
  });

  bool get backgroundReady => notificationsGranted && batteryOptimizationIgnored;

  bool get dynamicIslandOutsideAppReady =>
      notificationsGranted && overlayGranted;

  int get missingCount {
    var count = 0;
    if (!notificationsGranted) count += 1;
    if (!batteryOptimizationIgnored) count += 1;
    if (!bluetoothGranted) count += 1;
    if (!overlayGranted) count += 1;
    return count;
  }

  DevicePermissionSnapshot copyWith({
    bool? notificationsGranted,
    bool? batteryOptimizationIgnored,
    bool? bluetoothGranted,
    bool? microphoneGranted,
    bool? overlayGranted,
    bool? mediaAudioGranted,
    int? sdkInt,
    bool? loaded,
  }) {
    return DevicePermissionSnapshot(
      notificationsGranted: notificationsGranted ?? this.notificationsGranted,
      batteryOptimizationIgnored:
          batteryOptimizationIgnored ?? this.batteryOptimizationIgnored,
      bluetoothGranted: bluetoothGranted ?? this.bluetoothGranted,
      microphoneGranted: microphoneGranted ?? this.microphoneGranted,
      overlayGranted: overlayGranted ?? this.overlayGranted,
      mediaAudioGranted: mediaAudioGranted ?? this.mediaAudioGranted,
      sdkInt: sdkInt ?? this.sdkInt,
      loaded: loaded ?? this.loaded,
    );
  }
}

class DevicePermissionsNotifier extends StateNotifier<DevicePermissionSnapshot> {
  static const MethodChannel _channel =
      MethodChannel('com.lunarellys.music/permissions');

  void Function(String action)? _islandActionHandler;
  void Function(Map<String, dynamic> payload)? _notificationActionHandler;
  void Function()? _bluetoothConnectedHandler;
  void Function()? _audioDevicesChangedHandler;
  void Function()? _appTaskRemovedHandler;

  DevicePermissionsNotifier() : super(const DevicePermissionSnapshot()) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onDynamicIslandAction':
          final action = call.arguments?.toString() ?? '';
          if (action.isNotEmpty) {
            _islandActionHandler?.call(action);
          }
          break;
        case 'onNotificationAction':
          final raw = call.arguments;
          if (raw is Map) {
            _notificationActionHandler?.call(Map<String, dynamic>.from(raw));
          }
          break;
        case 'onBluetoothConnected':
          _bluetoothConnectedHandler?.call();
          break;
        case 'onAudioDevicesChanged':
          _audioDevicesChangedHandler?.call();
          break;
        case 'onAppTaskRemoved':
          _appTaskRemovedHandler?.call();
          break;
      }
    });
    refresh();
  }

  void setDynamicIslandActionHandler(void Function(String action)? handler) {
    _islandActionHandler = handler;
  }

  void setNotificationActionHandler(
    void Function(Map<String, dynamic> payload)? handler,
  ) {
    _notificationActionHandler = handler;
  }

  void setHardwareEventHandlers({
    void Function()? onBluetoothConnected,
    void Function()? onAudioDevicesChanged,
    void Function()? onAppTaskRemoved,
  }) {
    _bluetoothConnectedHandler = onBluetoothConnected;
    _audioDevicesChangedHandler = onAudioDevicesChanged;
    _appTaskRemovedHandler = onAppTaskRemoved;
  }

  Future<void> refresh() async {
    if (!Platform.isAndroid) {
      state = state.copyWith(loaded: true);
      return;
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('checkStatuses');
      if (raw == null) return;
      state = DevicePermissionSnapshot(
        notificationsGranted: raw['notificationsGranted'] == true,
        batteryOptimizationIgnored: raw['batteryOptimizationIgnored'] == true,
        bluetoothGranted: raw['bluetoothGranted'] == true,
        microphoneGranted: raw['microphoneGranted'] == true,
        overlayGranted: raw['overlayGranted'] == true,
        mediaAudioGranted: raw['mediaAudioGranted'] == true,
        sdkInt: (raw['sdkInt'] as num?)?.toInt() ?? 34,
        loaded: true,
      );
    } catch (_) {
      state = state.copyWith(loaded: true);
    }
  }

  Future<bool> requestNotifications() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestNotificationPermission') ??
              false;
      await refresh();
      return granted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestOverlayPermission() async {
    if (!Platform.isAndroid) return true;
    try {
      final opened =
          await _channel.invokeMethod<bool>('requestOverlayPermission') ?? false;
      Future<void>.delayed(const Duration(milliseconds: 900), refresh);
      return opened;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestBluetooth() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestBluetoothPermission') ??
              false;
      await refresh();
      return granted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestMicrophone() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestMicrophonePermission') ??
              false;
      await refresh();
      return granted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestMediaAudio() async {
    if (!Platform.isAndroid) return true;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestMediaAudioPermission') ??
              false;
      await refresh();
      return granted;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestBatteryOptimizationExemption() async {
    if (!Platform.isAndroid) return true;
    try {
      final opened = await _channel
              .invokeMethod<bool>('requestBatteryOptimizationExemption') ??
          false;
      Future<void>.delayed(const Duration(milliseconds: 900), refresh);
      return opened;
    } catch (_) {
      return false;
    }
  }

  Future<void> updatePlaybackAndLyrics({
    required bool enabled,
    required bool alwaysVisible,
    required bool systemOverlayEnabled,
    required String positionMode,
    required bool lockScreenLyricsEnabled,
    String presetKey = 'classic',
    double islandScale = 1.0,
    double islandYOffset = 0.0,
    bool showLyrics = true,
    required bool hasTrack,
    required String trackId,
    required String title,
    required String artist,
    required String artUrl,
    required bool isPlaying,
    required int positionMs,
    required int durationMs,
    required int lyricsOffsetMs,
    required int accentColor,
    List<Map<String, dynamic>>? lyrics,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('updatePlaybackAndLyrics', {
        'enabled': enabled,
        'alwaysVisible': alwaysVisible,
        'systemOverlayEnabled': systemOverlayEnabled,
        'positionMode': positionMode,
        'lockScreenLyricsEnabled': lockScreenLyricsEnabled,
        'presetKey': presetKey,
        'islandScale': islandScale,
        'islandYOffset': islandYOffset,
        'showLyrics': showLyrics,
        'hasTrack': hasTrack,
        'trackId': trackId,
        'title': title,
        'artist': artist,
        'artUrl': artUrl,
        'isPlaying': isPlaying,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'lyricsOffsetMs': lyricsOffsetMs,
        'accentColor': accentColor,
        if (lyrics != null) 'lyrics': lyrics,
      });
    } catch (_) {}
  }

  Future<void> updateSystemDynamicIsland({
    required bool enabled,
    required bool alwaysVisible,
    required bool systemOverlayEnabled,
    required bool hasTrack,
    required String title,
    required String artist,
    required bool isPlaying,
    required int accentColor,
  }) async {
    await updatePlaybackAndLyrics(
      enabled: enabled,
      alwaysVisible: alwaysVisible,
      systemOverlayEnabled: systemOverlayEnabled,
      positionMode: 'below',
      lockScreenLyricsEnabled: true,
      hasTrack: hasTrack,
      trackId: '',
      title: title,
      artist: artist,
      artUrl: '',
      isPlaying: isPlaying,
      positionMs: 0,
      durationMs: 0,
      lyricsOffsetMs: 0,
      accentColor: accentColor,
    );
  }

  Future<bool> setAppIcon(String iconKey) async {
    if (!Platform.isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('setAppIcon', {'key': iconKey}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, bool>> requestPinHomeWidget(String sizeKey) async {
    if (!Platform.isAndroid) {
      return const {'supported': false, 'requested': false};
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'requestPinHomeWidget',
        {'size': sizeKey},
      );
      return {
        'supported': raw?['supported'] == true,
        'requested': raw?['requested'] == true,
      };
    } catch (_) {
      return const {'supported': false, 'requested': false};
    }
  }

  Future<bool> openLockScreenPreview() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openLockScreenPreview') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> hideSystemDynamicIsland() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('hideSystemDynamicIsland');
    } catch (_) {}
  }

  Future<void> setHighRefreshRate(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setHighRefreshRate', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  Future<void> openNotificationSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openNotificationSettings');
    } catch (_) {}
  }

  Future<void> openAppSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openAppSettings');
    } catch (_) {}
  }

  Future<AudioOutputSnapshot> getAudioOutputInfo() async {
    if (!Platform.isAndroid) return const AudioOutputSnapshot();
    try {
      final raw =
          await _channel.invokeMapMethod<String, dynamic>('getAudioOutputInfo');
      if (raw == null) return const AudioOutputSnapshot();
      return AudioOutputSnapshot.fromMap(raw);
    } catch (_) {
      return const AudioOutputSnapshot();
    }
  }

  Future<String> getNetworkType() async {
    if (!Platform.isAndroid) return 'wifi';
    try {
      return await _channel.invokeMethod<String>('getNetworkType') ?? 'wifi';
    } catch (_) {
      return 'wifi';
    }
  }

  Future<AudioOutputSnapshot> setBitPerfectUsbDac(
    bool enabled, {
    String precision = '16bit',
  }) async {
    if (!Platform.isAndroid) return const AudioOutputSnapshot();
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'setBitPerfectUsbDac',
        {'enabled': enabled, 'precision': precision},
      );
      if (raw == null) return const AudioOutputSnapshot();
      return AudioOutputSnapshot.fromMap(raw);
    } catch (_) {
      return const AudioOutputSnapshot();
    }
  }

  Future<bool> applyAudioFx({
    required int sessionId,
    required bool enabled,
    required List<double> bandsDb,
    required double bassBoost,
    required double virtualizer,
    required double preampDb,
    int reverbPreset = 0,
    bool bypassForBitPerfect = false,
  }) async {
    if (!Platform.isAndroid || sessionId <= 0) return false;
    try {
      return await _channel.invokeMethod<bool>('applyAudioFx', {
            'sessionId': sessionId,
            'enabled': enabled,
            'bandsDb': bandsDb,
            'bassBoost': bassBoost,
            'virtualizer': virtualizer,
            'preampDb': preampDb,
            'reverbPreset': reverbPreset,
            'bypassForBitPerfect': bypassForBitPerfect,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> getAudioFxInfo() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMapMethod<String, dynamic>('getAudioFxInfo');
    } catch (_) {
      return null;
    }
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> setStopOnAppClose(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('setStopOnAppClose', {'enabled': enabled});
    } catch (_) {}
  }

  Future<void> setPlaybackWakeLock(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'setPlaybackWakeLock',
        {'enabled': enabled},
      );
    } catch (_) {}
  }

  Future<bool> startMicMonitor() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('startMicMonitor') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> sampleMicAnalysis() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMapMethod<String, dynamic>('sampleMicAnalysis');
    } catch (_) {
      return null;
    }
  }

  Future<void> stopMicMonitor() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stopMicMonitor');
    } catch (_) {}
  }

  Future<bool> moveToBackground() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('moveToBackground') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> scanLocalAudio() async {
    if (!Platform.isAndroid) return const [];
    try {
      final raw = await _channel.invokeListMethod<dynamic>('scanLocalAudio');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> showSystemNotification({
    int? id,
    required String notificationId,
    required String title,
    required String body,
    String type = 'announcement',
    String apkUrl = '',
    String roomCode = '',
    String channelKey = 'updates',
  }) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('showSystemNotification', {
            if (id != null) 'id': id,
            'notificationId': notificationId,
            'title': title,
            'body': body,
            'type': type,
            'apkUrl': apkUrl,
            'roomCode': roomCode,
            'channelKey': channelKey,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelSystemNotification(int id) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('cancelSystemNotification', {'id': id});
    } catch (_) {}
  }

  Future<String?> pickProfilePhoto() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('pickProfilePhoto');
    } catch (_) {
      return null;
    }
  }
}

final devicePermissionsProvider = StateNotifierProvider<
    DevicePermissionsNotifier, DevicePermissionSnapshot>((ref) {
  return DevicePermissionsNotifier();
});
