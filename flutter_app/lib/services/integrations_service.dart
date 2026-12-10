import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/music_models.dart';
import '../state/settings_provider.dart';

class IntegrationsStatus {
  final bool lastFmConnected;
  final bool listenBrainzActive;
  final bool discordConnected;
  final String lastScrobbledTitle;
  final String? lastError;

  const IntegrationsStatus({
    this.lastFmConnected = false,
    this.listenBrainzActive = false,
    this.discordConnected = false,
    this.lastScrobbledTitle = '',
    this.lastError,
  });

  IntegrationsStatus copyWith({
    bool? lastFmConnected,
    bool? listenBrainzActive,
    bool? discordConnected,
    String? lastScrobbledTitle,
    String? lastError,
    bool clearError = false,
  }) {
    return IntegrationsStatus(
      lastFmConnected: lastFmConnected ?? this.lastFmConnected,
      listenBrainzActive: listenBrainzActive ?? this.listenBrainzActive,
      discordConnected: discordConnected ?? this.discordConnected,
      lastScrobbledTitle: lastScrobbledTitle ?? this.lastScrobbledTitle,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class IntegrationsService extends StateNotifier<IntegrationsStatus> {
  final Ref _ref;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );

  WebSocket? _discordWs;
  Timer? _discordHeartbeat;
  int? _discordSeq;
  bool _discordConnecting = false;
  String _lastPresenceTrackId = '';
  bool _lastPresencePlaying = false;

  IntegrationsService(this._ref) : super(const IntegrationsStatus()) {
    final s = _ref.read(settingsProvider);
    state = IntegrationsStatus(
      lastFmConnected: s.lastFmEnabled && s.lastFmSessionKey.isNotEmpty,
      listenBrainzActive: s.listenBrainzEnabled && s.listenBrainzToken.trim().isNotEmpty,
      discordConnected: false,
    );
  }

  void refreshConnectionBadges() {
    final s = _ref.read(settingsProvider);
    state = state.copyWith(
      lastFmConnected: s.lastFmEnabled && s.lastFmSessionKey.isNotEmpty,
      listenBrainzActive: s.listenBrainzEnabled && s.listenBrainzToken.trim().isNotEmpty,
      discordConnected: s.discordRpcEnabled && _discordWs != null,
    );
  }

  /// Authenticates with Last.fm using user-supplied API key, shared secret,
  /// username, and password (`auth.getMobileSession`). Returns session key + error.
  Future<({String? sessionKey, String? error})> connectLastFm({
    required String apiKey,
    required String apiSecret,
    required String username,
    required String password,
  }) async {
    final key = apiKey.trim();
    final secret = apiSecret.trim();
    final user = username.trim();
    if (key.isEmpty || secret.isEmpty || user.isEmpty || password.isEmpty) {
      return (sessionKey: null, error: 'Lengkapi API key, secret, username & password Last.fm');
    }

    final params = <String, String>{
      'method': 'auth.getMobileSession',
      'username': user,
      'password': password,
      'api_key': key,
    };
    final sig = _signLastFm(params, secret);
    try {
      final res = await _dio.post<dynamic>(
        'https://ws.audioscrobbler.com/2.0/',
        data: {
          ...params,
          'api_sig': sig,
          'format': 'json',
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      final map = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
      final session = map['session'] is Map
          ? Map<String, dynamic>.from(map['session'] as Map)
          : <String, dynamic>{};
      final sk = (session['key'] ?? '').toString().trim();
      if (sk.isEmpty) {
        final msg = (map['message'] ?? 'Login Last.fm gagal').toString();
        return (sessionKey: null, error: msg);
      }
      final settings = _ref.read(settingsProvider.notifier);
      await settings.setLastFmCredentials(
        enabled: true,
        apiKey: key,
        apiSecret: secret,
        username: (session['name'] ?? user).toString(),
        sessionKey: sk,
      );
      state = state.copyWith(lastFmConnected: true, clearError: true);
      return (sessionKey: sk, error: null);
    } on DioException catch (e) {
      final body = e.response?.data;
      final msg = body is Map && body['message'] != null
          ? body['message'].toString()
          : (e.message ?? 'Gagal terhubung ke Last.fm');
      return (sessionKey: null, error: msg);
    } catch (e) {
      return (sessionKey: null, error: e.toString());
    }
  }

  Future<void> disconnectLastFm() async {
    await _ref.read(settingsProvider.notifier).setLastFmCredentials(
          enabled: false,
          apiKey: '',
          apiSecret: '',
          username: '',
          sessionKey: '',
        );
    state = state.copyWith(lastFmConnected: false);
  }

  Future<void> onTrackStarted(MusicItem track) async {
    final s = _ref.read(settingsProvider);
    final artist = track.artistDisplay;
    final title = track.title;
    final album = track.album?.name ?? '';

    if (s.lastFmEnabled &&
        s.lastFmSessionKey.isNotEmpty &&
        s.lastFmApiKey.isNotEmpty &&
        s.lastFmApiSecret.isNotEmpty) {
      _sendLastFmCall(
        method: 'track.updateNowPlaying',
        apiKey: s.lastFmApiKey,
        apiSecret: s.lastFmApiSecret,
        sessionKey: s.lastFmSessionKey,
        track: title,
        artist: artist,
        album: album,
        durationSec: track.durationSeconds,
      );
    }

    if (s.listenBrainzEnabled && s.listenBrainzToken.trim().isNotEmpty) {
      _sendListenBrainz(
        token: s.listenBrainzToken.trim(),
        listenType: 'playing_now',
        track: title,
        artist: artist,
        album: album,
        durationSec: track.durationSeconds,
      );
    }

    if (s.discordRpcEnabled && s.discordUserToken.trim().isNotEmpty) {
      updateDiscordPresence(track: track, isPlaying: true, positionSec: 0);
    }
  }

  Future<void> scrobbleTrack(MusicItem track) async {
    final s = _ref.read(settingsProvider);
    final artist = track.artistDisplay;
    final title = track.title;
    final album = track.album?.name ?? '';
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    var scrobbled = false;

    if (s.lastFmEnabled &&
        s.lastFmSessionKey.isNotEmpty &&
        s.lastFmApiKey.isNotEmpty &&
        s.lastFmApiSecret.isNotEmpty) {
      final ok = await _sendLastFmCall(
        method: 'track.scrobble',
        apiKey: s.lastFmApiKey,
        apiSecret: s.lastFmApiSecret,
        sessionKey: s.lastFmSessionKey,
        track: title,
        artist: artist,
        album: album,
        durationSec: track.durationSeconds,
        timestampSec: ts,
      );
      if (ok) scrobbled = true;
    }

    if (s.listenBrainzEnabled && s.listenBrainzToken.trim().isNotEmpty) {
      final ok = await _sendListenBrainz(
        token: s.listenBrainzToken.trim(),
        listenType: 'single',
        track: title,
        artist: artist,
        album: album,
        durationSec: track.durationSeconds,
        listenedAt: ts,
      );
      if (ok) scrobbled = true;
    }

    if (scrobbled) {
      state = state.copyWith(lastScrobbledTitle: title, clearError: true);
    }
  }

  Future<bool> _sendLastFmCall({
    required String method,
    required String apiKey,
    required String apiSecret,
    required String sessionKey,
    required String track,
    required String artist,
    required String album,
    int? durationSec,
    int? timestampSec,
  }) async {
    try {
      final params = <String, String>{
        'method': method,
        'artist': artist,
        'track': track,
        if (album.isNotEmpty) 'album': album,
        if (durationSec != null && durationSec > 0) 'duration': '$durationSec',
        if (timestampSec != null) 'timestamp': '$timestampSec',
        'api_key': apiKey,
        'sk': sessionKey,
      };
      final sig = _signLastFm(params, apiSecret);
      final res = await _dio.post<dynamic>(
        'https://ws.audioscrobbler.com/2.0/',
        data: {
          ...params,
          'api_sig': sig,
          'format': 'json',
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      return (res.statusCode ?? 500) < 400;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _sendListenBrainz({
    required String token,
    required String listenType,
    required String track,
    required String artist,
    required String album,
    int? durationSec,
    int? listenedAt,
  }) async {
    try {
      final payload = <String, dynamic>{
        'listen_type': listenType,
        'payload': [
          {
            if (listenedAt != null) 'listened_at': listenedAt,
            'track_metadata': {
              'artist_name': artist,
              'track_name': track,
              if (album.isNotEmpty) 'release_name': album,
              'additional_info': {
                'media_player': 'Archys Music',
                'submission_client': 'Archys Music',
                if (durationSec != null && durationSec > 0) 'duration': durationSec,
              },
            },
          }
        ],
      };
      final res = await _dio.post<dynamic>(
        'https://api.listenbrainz.org/1/submit-listens',
        data: jsonEncode(payload),
        options: Options(
          headers: {
            'Authorization': 'Token $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      return (res.statusCode ?? 500) < 400;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateDiscordPresence({
    required MusicItem? track,
    required bool isPlaying,
    required int positionSec,
  }) async {
    final s = _ref.read(settingsProvider);
    if (!s.discordRpcEnabled || s.discordUserToken.trim().isEmpty) {
      disconnectDiscord();
      return;
    }
    if (track == null) return;
    if (_lastPresenceTrackId == track.id &&
        _lastPresencePlaying == isPlaying &&
        _discordWs != null) {
      return;
    }
    _lastPresenceTrackId = track.id;
    _lastPresencePlaying = isPlaying;

    await _ensureDiscordGateway(s.discordUserToken.trim());
    final ws = _discordWs;
    if (ws == null) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final startMs = nowMs - (positionSec * 1000);
    final endMs = (track.durationSeconds ?? 0) > 0
        ? startMs + (track.durationSeconds! * 1000)
        : null;

    final activity = <String, dynamic>{
      'name': 'Archys Music',
      'type': 2, // Listening
      'details': track.title,
      'state': 'oleh ${track.artistDisplay}',
      if (isPlaying)
        'timestamps': {
          'start': startMs,
          if (endMs != null) 'end': endMs,
        },
      'assets': {
        if (track.album?.name.isNotEmpty ?? false) 'large_text': track.album!.name,
      },
    };

    try {
      ws.add(jsonEncode({
        'op': 3,
        'd': {
          'since': nowMs,
          'activities': isPlaying ? [activity] : <dynamic>[],
          'status': 'online',
          'afk': false,
        },
      }));
      state = state.copyWith(discordConnected: true, clearError: true);
    } catch (_) {
      disconnectDiscord();
    }
  }

  Future<void> _ensureDiscordGateway(String token) async {
    if (_discordWs != null || _discordConnecting) return;
    _discordConnecting = true;
    try {
      final ws = await WebSocket.connect('wss://gateway.discord.gg/?v=10&encoding=json')
          .timeout(const Duration(seconds: 8));
      _discordWs = ws;
      ws.listen(
        (raw) {
          try {
            final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
            final seq = msg['s'];
            if (seq is int) _discordSeq = seq;
            final op = msg['op'];
            if (op == 10) {
              final intervalMs = ((msg['d'] as Map?)?['heartbeat_interval'] as num?)
                      ?.toInt() ??
                  41250;
              _discordHeartbeat?.cancel();
              _discordHeartbeat = Timer.periodic(
                Duration(milliseconds: intervalMs),
                (_) {
                  try {
                    _discordWs?.add(jsonEncode({'op': 1, 'd': _discordSeq}));
                  } catch (_) {}
                },
              );
              ws.add(jsonEncode({
                'op': 2,
                'd': {
                  'token': token,
                  'capabilities': 0,
                  'properties': {
                    'os': 'Android',
                    'browser': 'Archys Music',
                    'device': 'Archys Music',
                  },
                },
              }));
              state = state.copyWith(discordConnected: true);
            }
          } catch (_) {}
        },
        onDone: () => disconnectDiscord(),
        onError: (_) => disconnectDiscord(),
        cancelOnError: true,
      );
    } catch (_) {
      state = state.copyWith(
        discordConnected: false,
        lastError: 'Gagal menghubungkan Discord Rich Presence',
      );
    } finally {
      _discordConnecting = false;
    }
  }

  void disconnectDiscord() {
    _discordHeartbeat?.cancel();
    _discordHeartbeat = null;
    try {
      _discordWs?.close();
    } catch (_) {}
    _discordWs = null;
    if (mounted) {
      state = state.copyWith(discordConnected: false);
    }
  }

  @override
  void dispose() {
    disconnectDiscord();
    super.dispose();
  }

  static String _signLastFm(Map<String, String> params, String secret) {
    final keys = params.keys.toList()..sort();
    final buf = StringBuffer();
    for (final k in keys) {
      buf
        ..write(k)
        ..write(params[k]);
    }
    buf.write(secret);
    return _md5Hex(utf8.encode(buf.toString()));
  }

  /// Pure-Dart RFC 1321 MD5 digest for Last.fm `api_sig`.
  static String _md5Hex(List<int> input) {
    const s = <int>[
      7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
      5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
      4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
      6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
    ];
    const k = <int>[
      0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee,
      0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
      0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be,
      0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
      0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa,
      0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
      0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed,
      0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
      0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c,
      0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
      0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05,
      0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
      0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039,
      0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
      0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1,
      0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391,
    ];

    final bitLen = input.length * 8;
    final paddedLen = ((input.length + 8) ~/ 64 + 1) * 64;
    final padded = Uint8List(paddedLen);
    padded.setRange(0, input.length, input);
    padded[input.length] = 0x80;
    final bd = ByteData.sublistView(padded);
    bd.setUint64(paddedLen - 8, bitLen, Endian.little);

    var a0 = 0x67452301;
    var b0 = 0xefcdab89;
    var c0 = 0x98badcfe;
    var d0 = 0x10325476;

    int rotl(int x, int c) => ((x << c) | ((x & 0xffffffff) >>> (32 - c))) & 0xffffffff;

    for (var offset = 0; offset < paddedLen; offset += 64) {
      final m = List<int>.generate(
        16,
        (i) => bd.getUint32(offset + i * 4, Endian.little),
        growable: false,
      );
      var a = a0;
      var b = b0;
      var c = c0;
      var d = d0;
      for (var i = 0; i < 64; i++) {
        late int f;
        late int g;
        if (i < 16) {
          f = (b & c) | ((~b) & d);
          g = i;
        } else if (i < 32) {
          f = (d & b) | ((~d) & c);
          g = (5 * i + 1) % 16;
        } else if (i < 48) {
          f = b ^ c ^ d;
          g = (3 * i + 5) % 16;
        } else {
          f = c ^ (b | (~d));
          g = (7 * i) % 16;
        }
        f = (f + a + k[i] + m[g]) & 0xffffffff;
        a = d;
        d = c;
        c = b;
        b = (b + rotl(f, s[i])) & 0xffffffff;
      }
      a0 = (a0 + a) & 0xffffffff;
      b0 = (b0 + b) & 0xffffffff;
      c0 = (c0 + c) & 0xffffffff;
      d0 = (d0 + d) & 0xffffffff;
    }

    final out = ByteData(16);
    out.setUint32(0, a0, Endian.little);
    out.setUint32(4, b0, Endian.little);
    out.setUint32(8, c0, Endian.little);
    out.setUint32(12, d0, Endian.little);
    return out.buffer
        .asUint8List()
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}

final integrationsServiceProvider =
    StateNotifierProvider<IntegrationsService, IntegrationsStatus>((ref) {
  return IntegrationsService(ref);
});
