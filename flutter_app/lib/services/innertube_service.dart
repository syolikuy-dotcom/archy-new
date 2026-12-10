import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_config.dart';
import '../models/music_models.dart';

class ResolvedMediaStream {
  final String url;
  final Map<String, String> headers;
  final String mimeType;
  final String extension;
  final DateTime expiresAt;
  final String clientName;
  final int bitrate;
  final String codecs;
  final int? sampleRateHz;

  const ResolvedMediaStream({
    required this.url,
    required this.headers,
    required this.mimeType,
    required this.extension,
    required this.expiresAt,
    required this.clientName,
    this.bitrate = 0,
    this.codecs = '',
    this.sampleRateHz,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  int get bitrateKbps => bitrate > 0 ? (bitrate / 1000).round() : 0;

  String get displayCodec {
    final c = codecs.toLowerCase();
    final m = mimeType.toLowerCase();
    if (c.contains('opus') || m.contains('webm')) return 'Opus Hi-Res';
    if (c.contains('flac') || m.contains('flac')) return 'FLAC';
    if (c.contains('alac') || m.contains('alac')) return 'ALAC';
    if (c.contains('mp4a') || m.contains('mp4')) return 'AAC';
    if (m.contains('mpeg')) return 'MP3';
    return 'Audio';
  }
}

class _StreamFormat {
  final int? itag;
  final String mimeType;
  final String codecs;
  final int bitrate;
  final int? height;
  final String url;

  const _StreamFormat({
    this.itag,
    required this.mimeType,
    required this.codecs,
    required this.bitrate,
    this.height,
    required this.url,
  });
}

class _CachedPlayerStreams {
  final List<_StreamFormat> audio;
  final List<_StreamFormat> video;
  final Map<String, String> headers;
  final String clientName;
  final DateTime expiresAt;

  const _CachedPlayerStreams({
    required this.audio,
    required this.video,
    required this.headers,
    required this.clientName,
    required this.expiresAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);
}

class MatchedMusicVideo {
  final String videoId;
  final String title;
  final double autoOffsetSec;
  final bool isOfficialCounterpart;
  final List<MusicItem> candidates;

  const MatchedMusicVideo({
    required this.videoId,
    required this.title,
    this.autoOffsetSec = 0.0,
    this.isOfficialCounterpart = false,
    this.candidates = const [],
  });
}

class _InnerTubePlayerProfile {
  final String name;
  final String clientId;
  final String clientVersion;
  final String userAgent;
  final Map<String, dynamic> clientPayload;
  final bool requiresAuth;
  final bool sendWebOrigin;
  final bool sendThirdPartyEmbed;
  final String? originUrl;
  final bool preferMusicEndpoint;
  final bool musicOnly;
  final bool ytOnly;
  final bool verify512KiB;
  final bool supportsCipher;

  const _InnerTubePlayerProfile({
    required this.name,
    required this.clientId,
    required this.clientVersion,
    required this.userAgent,
    required this.clientPayload,
    this.requiresAuth = false,
    this.sendWebOrigin = false,
    this.sendThirdPartyEmbed = false,
    this.originUrl,
    this.preferMusicEndpoint = false,
    this.musicOnly = false,
    this.ytOnly = false,
    this.verify512KiB = false,
    this.supportsCipher = false,
  });
}

class _PlayerJsCipher {
  final String sts;
  final List<({String op, int arg})> ops;
  final DateTime fetchedAt;

  const _PlayerJsCipher({
    required this.sts,
    required this.ops,
    required this.fetchedAt,
  });

  bool get isExpired => DateTime.now().difference(fetchedAt) > const Duration(hours: 3);

  String decipher(String sig) {
    if (ops.isEmpty || sig.isEmpty) return sig;
    final chars = sig.split('');
    for (final step in ops) {
      switch (step.op) {
        case 'r':
          var left = 0;
          var right = chars.length - 1;
          while (left < right) {
            final tmp = chars[left];
            chars[left] = chars[right];
            chars[right] = tmp;
            left++;
            right--;
          }
          break;
        case 's':
          if (step.arg > 0 && step.arg < chars.length) {
            chars.removeRange(0, step.arg);
          } else if (step.arg >= chars.length) {
            chars.clear();
          }
          break;
        case 'w':
          if (chars.isNotEmpty) {
            final idx = step.arg % chars.length;
            final tmp = chars[0];
            chars[0] = chars[idx];
            chars[idx] = tmp;
          }
          break;
      }
    }
    return chars.join('');
  }
}

class InnerTubeService {
  static const String _musicApiBase = 'https://music.youtube.com/youtubei/v1';
  static const String _ytApiBase = 'https://www.youtube.com/youtubei/v1';
  static const String _webRemixVersion = '1.20261117.06.00';
  static const String _webUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
  static const String _visionOsUa =
      'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_6) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15';
  static const String _mobileAndroidUa =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  static const String _prefVisitorData = 'ytm_visitor_data_v1';
  static const String _prefCookie = 'ytm_cookie_v1';
  static const String _prefSapisid = 'ytm_sapisid_v1';

  static const Map<String, String> _filters = {
    'all': '',
    'songs': 'EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D',
    'videos': 'EgWKAQIQAWoKEAkQChAFEAMQBA%3D%3D',
    'albums': 'EgWKAQIYAWoKEAkQChAFEAMQBA%3D%3D',
    'artists': 'EgWKAQIgAWoKEAkQChAFEAMQBA%3D%3D',
    'playlists': 'EgWKAQIoAWoKEAkQChAFEAMQBA%3D%3D',
    'community_playlists': 'EgeKAQQoAEABahIQBRADEAkQBBAKEBUQDhAQEBE%3D',
    'featured_playlists': 'EgeKAQQoADgBahIQBRADEAkQBBAKEBUQDhAQEBE%3D',
    'profiles': 'EgWKAQJYAWoSEAUQAxAJEAQQChAVEA4QEBAR',
    'episodes': 'EgWKAQJIAWoSEAUQAxAJEAQQChAVEA4QEBAR',
    'podcasts': 'EgWKAQJQAWoSEAUQAxAJEAQQChAVEA4QEBAR',
  };

  // Metrolist-aligned playback client catalog (Nov 2026)
  static const List<_InnerTubePlayerProfile> _playerProfiles = [
    _InnerTubePlayerProfile(
      name: 'VISIONOS_0_1',
      clientId: '101',
      clientVersion: '0.1',
      userAgent: _visionOsUa,
      preferMusicEndpoint: true,
      clientPayload: {
        'clientName': 'VISIONOS',
        'clientVersion': '0.1',
        'deviceMake': 'Apple',
        'deviceModel': 'RealityDevice14,1',
        'osName': 'VISION_OS',
        'osVersion': '1.3',
        'platform': 'MOBILE',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'TVHTML5',
      clientId: '7',
      clientVersion: '7.20260707.07.00',
      userAgent: 'Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version',
      requiresAuth: true,
      sendWebOrigin: true,
      originUrl: 'https://www.youtube.com',
      ytOnly: true,
      supportsCipher: true,
      clientPayload: {
        'clientName': 'TVHTML5',
        'clientVersion': '7.20260707.07.00',
        'platform': 'TV',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'WEB_REMIX',
      clientId: '67',
      clientVersion: _webRemixVersion,
      userAgent: _webUserAgent,
      requiresAuth: true,
      sendWebOrigin: true,
      originUrl: 'https://music.youtube.com',
      musicOnly: true,
      supportsCipher: true,
      clientPayload: {
        'clientName': 'WEB_REMIX',
        'clientVersion': _webRemixVersion,
        'platform': 'DESKTOP',
        'browserName': 'Chrome',
        'browserVersion': '131.0.0.0',
        'osName': 'Windows',
        'osVersion': '10.0',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'IOS_PRODUCER',
      clientId: '92',
      clientVersion: '0.10',
      userAgent:
          'com.google.ios.youtubeproducer/0.10 (iPhone16,2; U; CPU iOS 18_6_2 like Mac OS X;)',
      ytOnly: true,
      clientPayload: {
        'clientName': 'IOS_PRODUCER',
        'clientVersion': '0.10',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'osName': 'iPhone',
        'osVersion': '18.6.2.22G100',
        'platform': 'MOBILE',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'VISIONOS_1_02',
      clientId: '101',
      clientVersion: '1.02',
      userAgent: _visionOsUa,
      ytOnly: true,
      clientPayload: {
        'clientName': 'VISIONOS',
        'clientVersion': '1.02',
        'deviceMake': 'Apple',
        'deviceModel': 'RealityDevice14,1',
        'osName': 'VISION_OS',
        'osVersion': '1.3',
        'platform': 'MOBILE',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'IOS',
      clientId: '5',
      clientVersion: '21.03.38',
      userAgent:
          'com.google.ios.youtube/21.03.38 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X;)',
      ytOnly: true,
      clientPayload: {
        'clientName': 'IOS',
        'clientVersion': '21.03.38',
        'deviceMake': 'Apple',
        'deviceModel': 'iPhone16,2',
        'osName': 'iPhone',
        'osVersion': '18.1.0.22B83',
        'platform': 'MOBILE',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'ANDROID_VR',
      clientId: '28',
      clientVersion: '1.65.10',
      userAgent:
          'com.google.android.apps.youtube.vr.oculus/1.65.10 (Linux; U; Android 14; eureka-user Build/UP1A.231005.007.A1)',
      ytOnly: true,
      verify512KiB: true,
      clientPayload: {
        'clientName': 'ANDROID_VR',
        'clientVersion': '1.65.10',
        'deviceMake': 'Oculus',
        'deviceModel': 'Quest 3',
        'osName': 'Android',
        'osVersion': '14',
        'androidSdkVersion': 34,
        'platform': 'MOBILE',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'MWEB',
      clientId: '2',
      clientVersion: '2.20250601.01.00',
      userAgent: _mobileAndroidUa,
      sendWebOrigin: true,
      originUrl: 'https://m.youtube.com',
      ytOnly: true,
      supportsCipher: true,
      clientPayload: {
        'clientName': 'MWEB',
        'clientVersion': '2.20250601.01.00',
        'platform': 'MOBILE',
        'osName': 'Android',
        'osVersion': '14',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
      clientId: '85',
      clientVersion: '2.0',
      userAgent: _webUserAgent,
      sendWebOrigin: true,
      sendThirdPartyEmbed: true,
      originUrl: 'https://www.youtube.com',
      ytOnly: true,
      supportsCipher: true,
      clientPayload: {
        'clientName': 'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
        'clientVersion': '2.0',
        'clientScreen': 'EMBED',
        'platform': 'TV',
      },
    ),
    _InnerTubePlayerProfile(
      name: 'WEB_EMBEDDED_PLAYER',
      clientId: '56',
      clientVersion: '1.20250601.01.00',
      userAgent: _webUserAgent,
      sendWebOrigin: true,
      sendThirdPartyEmbed: true,
      originUrl: 'https://www.youtube.com',
      ytOnly: true,
      supportsCipher: true,
      clientPayload: {
        'clientName': 'WEB_EMBEDDED_PLAYER',
        'clientVersion': '1.20250601.01.00',
        'clientScreen': 'EMBED',
        'platform': 'DESKTOP',
      },
    ),
  ];

  // Shared in-memory stream cache across MusicApiClient rebuilds so rapid skip/retry is instant.
  static final Map<String, _CachedPlayerStreams> _streamCache = {};
  static final Map<String, Future<_CachedPlayerStreams>> _inFlightStreams = {};
  static final Map<String, ResolvedMediaStream?> _webVideoCache = {};
  static final Map<String, MatchedMusicVideo> _mvMatchCache = {};
  static final Map<String, Future<MatchedMusicVideo>> _inFlightMvMatch = {};
  static _PlayerJsCipher? _cachedCipher;
  static String? _snapYtNonce;
  static DateTime _snapYtNonceExpires = DateTime.fromMillisecondsSinceEpoch(0);

  final SharedPreferences? _prefs;
  final String hl;
  final String gl;
  final Dio _dio;
  String? _visitorData;

  InnerTubeService({
    SharedPreferences? prefs,
    this.hl = 'en',
    this.gl = 'ID',
  })  : _prefs = prefs,
        _visitorData = prefs?.getString(_prefVisitorData),
        _dio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 20),
            headers: const {
              'Accept': 'application/json',
            },
          ),
        );

  static Future<void> saveYtmAuth({
    required SharedPreferences prefs,
    String? cookie,
    String? sapisid,
    String? visitorData,
  }) async {
    if (cookie != null && cookie.trim().isNotEmpty) {
      await prefs.setString(_prefCookie, cookie.trim());
    }
    if (sapisid != null && sapisid.trim().isNotEmpty) {
      await prefs.setString(_prefSapisid, sapisid.trim());
    }
    if (visitorData != null && visitorData.trim().isNotEmpty) {
      await prefs.setString(_prefVisitorData, visitorData.trim());
    }
  }

  static Future<void> clearYtmAuth(SharedPreferences prefs) async {
    await prefs.remove(_prefCookie);
    await prefs.remove(_prefSapisid);
  }

  String? get _cookieHeader {
    final raw = _prefs?.getString(_prefCookie)?.trim();
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  String? get _sapisid {
    final explicit = _prefs?.getString(_prefSapisid)?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final cookie = _cookieHeader;
    if (cookie == null) return null;
    for (final key in const ['__Secure-3PAPISID', 'SAPISID', '__Secure-1PAPISID']) {
      final m = RegExp('(?:^|;\\s*)${RegExp.escape(key)}=([^;]+)').firstMatch(cookie);
      if (m != null && m.group(1) != null && m.group(1)!.trim().isNotEmpty) {
        return m.group(1)!.trim();
      }
    }
    return null;
  }

  Map<String, dynamic> _buildWebRemixContext({String? visitorData}) {
    final vd = visitorData ?? _visitorData;
    return {
      'client': {
        'clientName': 'WEB_REMIX',
        'clientVersion': _webRemixVersion,
        'hl': hl,
        'gl': gl,
        'userAgent': _webUserAgent,
        'platform': 'DESKTOP',
        'browserName': 'Chrome',
        'browserVersion': '128.0.0.0',
        'osName': 'Windows',
        'osVersion': '10.0',
        if (vd != null && vd.isNotEmpty) 'visitorData': vd,
      },
      'user': {'lockedSafetyMode': false},
      'request': {'useSsl': true},
    };
  }

  Map<String, String> _buildWebRemixAuthHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'X-YouTube-Client-Name': '67',
      'X-YouTube-Client-Version': _webRemixVersion,
      'Origin': 'https://music.youtube.com',
      'Referer': 'https://music.youtube.com/',
      'User-Agent': _webUserAgent,
    };
    final vd = _visitorData;
    if (vd != null && vd.isNotEmpty) {
      headers['X-Goog-Visitor-Id'] = vd;
    }
    final cookie = _cookieHeader;
    if (cookie != null) {
      headers['Cookie'] = cookie;
      headers['X-Goog-AuthUser'] = '0';
      headers['X-Origin'] = 'https://music.youtube.com';
      final sapisid = _sapisid;
      if (sapisid != null) {
        final ts = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
        final digest = _sha1Hex('$ts $sapisid https://music.youtube.com');
        headers['Authorization'] = 'SAPISIDHASH ${ts}_$digest';
      }
    }
    return headers;
  }

  Future<String?> _ensureVisitorData() async {
    if (_visitorData != null && _visitorData!.isNotEmpty) return _visitorData;
    const sources = [
      (
        url: 'https://music.youtube.com/sw.js_data',
        referer: 'https://music.youtube.com/',
      ),
      (
        url: 'https://www.youtube.com/sw.js_data',
        referer: 'https://www.youtube.com/',
      ),
    ];
    for (final src in sources) {
      try {
        final res = await _dio.get<dynamic>(
          src.url,
          options: Options(
            responseType: ResponseType.plain,
            headers: {
              'User-Agent': _webUserAgent,
              'Referer': src.referer,
            },
            connectTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
          ),
        );
        final raw = res.data?.toString() ?? '';
        final match = RegExp(r'"(Cg[^"\\]{10,})"').firstMatch(raw);
        if (match != null && match.group(1) != null) {
          final vd = match.group(1)!;
          _visitorData = vd;
          final prefs = _prefs;
          if (prefs != null) {
            unawaited(prefs.setString(_prefVisitorData, vd));
          }
          return _visitorData;
        }
      } catch (_) {}
    }
    return _visitorData;
  }

  void _captureVisitorData(Map<String, dynamic> data) {
    final rc = _asMap(data['responseContext']);
    final vd = rc['visitorData']?.toString().trim();
    if (vd != null && vd.isNotEmpty && vd != _visitorData) {
      _visitorData = vd;
      final prefs = _prefs;
      if (prefs != null) {
        unawaited(prefs.setString(_prefVisitorData, vd));
      }
    }
  }

  Future<Map<String, dynamic>> request(
    String endpoint,
    Map<String, dynamic> body, {
    bool useYtApi = false,
  }) async {
    await _ensureVisitorData();
    final base = useYtApi ? _ytApiBase : _musicApiBase;
    final url = '$base/$endpoint?prettyPrint=false';
    final payload = <String, dynamic>{
      'context': _buildWebRemixContext(),
      ...body,
    };
    try {
      final res = await _dio.post<dynamic>(
        url,
        data: payload,
        options: Options(headers: _buildWebRemixAuthHeaders()),
      );
      final map = _asMap(res.data);
      _captureVisitorData(map);
      return map;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      throw MusicApiException(
        code != null
            ? 'InnerTube $endpoint gagal (HTTP $code)'
            : 'Gagal terhubung ke YouTube Music. Periksa koneksi internet.',
        statusCode: code,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Browse / Home / Explore / Charts / Moods
  // ---------------------------------------------------------------------------

  Future<List<MusicSection>> getHome() async {
    final data = await request('browse', {'browseId': 'FEmusic_home'});
    return _parseSections(data, fallbackTitle: 'Home');
  }

  Future<List<MusicSection>> getExplore() async {
    final data = await request('browse', {'browseId': 'FEmusic_explore'});
    return _parseSections(data, fallbackTitle: 'Browse');
  }

  Future<List<MusicSection>> getCharts() async {
    final data = await request('browse', {'browseId': 'FEmusic_charts'});
    return _parseSections(data, fallbackTitle: 'Charts');
  }

  Future<List<MusicMood>> getMoods() async {
    final data = await request('browse', {'browseId': 'FEmusic_moods_and_genres'});
    final moods = <MusicMood>[];
    for (final list in _sectionLists(data)) {
      for (final section in _asList(list['contents'])) {
        final secMap = _asMap(section);
        final grid = _asMap(secMap['gridRenderer']);
        if (grid.isEmpty) continue;
        for (final item in _asList(grid['items'])) {
          final btn = _asMap(_asMap(item)['musicNavigationButtonRenderer']);
          if (btn.isEmpty) continue;
          final browse = _asMap(_asMap(btn['clickCommand'])['browseEndpoint']);
          final name = _text(btn['buttonText']).trim();
          final browseId = (browse['browseId'] ?? '').toString().trim();
          final params = (browse['params'] ?? '').toString().trim();
          if (name.isNotEmpty && browseId.isNotEmpty) {
            moods.add(MusicMood(name: name, browseId: browseId, params: params));
          }
        }
      }
    }
    return moods;
  }

  Future<List<MusicSection>> getMoodPlaylists(String browseId, String params) async {
    final data = await request('browse', {
      'browseId': browseId,
      if (params.trim().isNotEmpty) 'params': params.trim(),
    });
    return _parseSections(data, fallbackTitle: 'Mood');
  }

  // ---------------------------------------------------------------------------
  // Search & Suggestions
  // ---------------------------------------------------------------------------

  Future<List<String>> getSuggestions(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return const [];
    final data = await request('music/get_search_suggestions', {'input': clean});
    final out = <String>[];
    final seen = <String>{};
    for (final section in _asList(data['contents'])) {
      final renderer = _asMap(_asMap(section)['searchSuggestionsSectionRenderer']);
      for (final item in _asList(renderer['contents'])) {
        final suggestion = _asMap(_asMap(item)['searchSuggestionRenderer']);
        final q = _text(suggestion['suggestion']).trim();
        if (q.isNotEmpty && seen.add(q)) {
          out.add(q);
        }
      }
    }
    return out;
  }

  Future<SearchResponseModel> search(
    String query, {
    String filter = 'all',
    String? continuation,
  }) async {
    final clean = query.trim();
    final token = continuation?.trim() ?? '';
    if (clean.isEmpty && token.isEmpty) {
      throw const MusicApiException('Kata kunci pencarian kosong', statusCode: 400);
    }
    final params = _filters[filter] ?? '';
    final body = token.isNotEmpty
        ? <String, dynamic>{'continuation': token}
        : <String, dynamic>{
            'query': clean,
            if (params.isNotEmpty) 'params': params,
          };
    final data = await request('search', body);
    if (token.isNotEmpty) {
      final parsed = _parseContinuation(data);
      return SearchResponseModel(
        results: parsed?.items ?? const [],
        continuation: parsed?.continuation,
      );
    }
    return _parseSearchResults(data);
  }

  // ---------------------------------------------------------------------------
  // Artist / Album / Playlist / Song / Radio
  // ---------------------------------------------------------------------------

  Future<MusicArtistDetail> getArtist(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) {
      throw const MusicApiException('ID artis tidak valid', statusCode: 400);
    }
    final data = await request('browse', {'browseId': cleanId});
    final header = _parseHeader(_findHeader(data));
    return MusicArtistDetail(
      id: cleanId,
      name: header?.title ?? 'Artist',
      description: header?.description ?? '',
      subscribers: header?.subscribers,
      thumbnails: header?.thumbnails ?? const [],
      sections: _parseSections(data, fallbackTitle: 'Songs'),
    );
  }

  Future<MusicAlbumDetail> getAlbum(String id, {String? continuation}) async {
    final cleanId = id.trim();
    final token = continuation?.trim() ?? '';
    if (cleanId.isEmpty && token.isEmpty) {
      throw const MusicApiException('ID album tidak valid', statusCode: 400);
    }
    final data = await request(
      'browse',
      token.isNotEmpty ? {'continuation': token} : {'browseId': cleanId},
    );
    if (token.isNotEmpty) {
      final parsed = _parseContinuation(data);
      return MusicAlbumDetail(
        id: cleanId,
        title: '',
        tracks: parsed?.items ?? const [],
        continuation: parsed?.continuation,
      );
    }
    final header = _parseHeader(_findHeader(data));
    final sections = _parseSections(data, fallbackTitle: 'Tracks');
    MusicSection? trackSection;
    for (final sec in sections) {
      if (sec.title == 'Tracks' && sec.items.isNotEmpty) {
        trackSection = sec;
        break;
      }
    }
    if (trackSection == null) {
      final nonEmpty = sections.where((s) => s.items.isNotEmpty);
      if (nonEmpty.isNotEmpty) trackSection = nonEmpty.first;
    }

    final rawTracks = trackSection?.items ?? const <MusicItem>[];
    final enrichedTracks = rawTracks.map((track) {
      return track.copyWith(
        album: track.album ??
            (header != null && header.title.isNotEmpty
                ? MusicRef(name: header.title, id: cleanId)
                : null),
        artists: track.artists.isNotEmpty
            ? track.artists
            : (header?.artists ?? const []),
        thumbnails: track.thumbnails.isNotEmpty
            ? track.thumbnails
            : (header?.thumbnails ?? const []),
      );
    }).toList();

    final label = (header?.type ?? '').toLowerCase();
    final type = (label == 'single' || label == 'singel')
        ? 'single'
        : (label == 'ep' ? 'ep' : 'album');
    final extraSections = sections
        .where((s) => !identical(s, trackSection) && s.items.isNotEmpty)
        .toList();

    return MusicAlbumDetail(
      id: cleanId,
      type: type,
      title: header?.title ?? 'Album',
      year: header?.year,
      trackCount: header?.trackCount ?? enrichedTracks.length,
      duration: header?.duration,
      description: header?.description ?? '',
      artists: header?.artists ?? const [],
      thumbnails: header?.thumbnails ?? const [],
      tracks: enrichedTracks,
      sections: extraSections,
      continuation: trackSection?.continuation,
    );
  }

  Future<MusicPlaylistDetail> getPlaylist(String id, {String? continuation}) async {
    final cleanId = id.trim();
    final token = continuation?.trim() ?? '';
    if (cleanId.isEmpty && token.isEmpty) {
      throw const MusicApiException('ID playlist tidak valid', statusCode: 400);
    }
    final browseId = cleanId.startsWith('VL') ? cleanId : 'VL$cleanId';
    final data = await request(
      'browse',
      token.isNotEmpty ? {'continuation': token} : {'browseId': browseId},
    );
    if (token.isNotEmpty) {
      final parsed = _parseContinuation(data);
      return MusicPlaylistDetail(
        id: cleanId,
        title: '',
        tracks: parsed?.items ?? const [],
        continuation: parsed?.continuation,
      );
    }
    final header = _parseHeader(_findHeader(data));
    final sections = _parseSections(data, fallbackTitle: 'Tracks');
    MusicSection? trackSection;
    for (final sec in sections) {
      if (sec.title == 'Tracks' && sec.items.isNotEmpty) {
        trackSection = sec;
        break;
      }
    }
    if (trackSection == null) {
      final nonEmpty = sections.where((s) => s.items.isNotEmpty);
      if (nonEmpty.isNotEmpty) trackSection = nonEmpty.first;
    }
    final tracks = trackSection?.items ?? const <MusicItem>[];

    return MusicPlaylistDetail(
      id: browseId.startsWith('VL') ? browseId.substring(2) : browseId,
      title: header?.title ?? 'Playlist',
      author: header?.author,
      duration: header?.duration,
      trackCount: header?.trackCount ?? tracks.length,
      description: header?.description ?? '',
      thumbnails: header?.thumbnails ?? const [],
      tracks: tracks,
      continuation: trackSection?.continuation,
    );
  }

  Future<MusicSongDetail> getSongDetail(String videoId) async {
    final id = _extractVideoId(videoId) ?? videoId.trim();
    if (id.isEmpty) {
      throw const MusicApiException('ID lagu tidak valid', statusCode: 400);
    }
    final next = await request('next', {'videoId': id});
    final tabs = _extractWatchTabs(next);
    final queue = _extractQueueFromTabs(tabs);
    final matching = queue.where((t) => t.id == id);
    final current = matching.isNotEmpty ? matching.first : (queue.isNotEmpty ? queue.first : null);

    String? relatedBrowseId;
    for (final tab in tabs) {
      if (_tabPageType(tab) == 'MUSIC_PAGE_TYPE_TRACK_RELATED') {
        relatedBrowseId = _asMap(_asMap(_asMap(_asMap(tab)['tabRenderer'])['endpoint'])['browseEndpoint'])['browseId']?.toString();
        break;
      }
    }

    List<MusicItem> related = const [];
    if (relatedBrowseId != null && relatedBrowseId.isNotEmpty) {
      try {
        final relData = await request('browse', {'browseId': relatedBrowseId});
        related = _parseSections(relData, fallbackTitle: 'Related')
            .expand((s) => s.items)
            .toList();
      } catch (_) {}
    }

    return MusicSongDetail(
      id: id,
      title: current?.title ?? '',
      artists: current?.artists ?? const [],
      album: current?.album,
      durationSeconds: current?.durationSeconds,
      thumbnails: current?.thumbnails ?? const [],
      related: related,
      upNext: queue.where((item) => item.id != id).toList(),
    );
  }

  Future<List<MusicItem>> getRadioQueue(String videoId) async {
    final id = _extractVideoId(videoId) ?? videoId.trim();
    if (id.isEmpty) return const [];
    final next = await request('next', {
      'videoId': id,
      'enablePersistentPlaylistPanel': true,
      'isAudioOnly': true,
    });
    final tabs = _extractWatchTabs(next);
    final queue = _extractQueueFromTabs(tabs).where((item) => item.id.isNotEmpty && item.id != id).toList();

    String? relatedBrowseId;
    for (final tab in tabs) {
      if (_tabPageType(tab) == 'MUSIC_PAGE_TYPE_TRACK_RELATED') {
        relatedBrowseId = _asMap(_asMap(_asMap(_asMap(tab)['tabRenderer'])['endpoint'])['browseEndpoint'])['browseId']?.toString();
        break;
      }
    }
    var relatedSongs = const <MusicItem>[];
    if (relatedBrowseId != null && relatedBrowseId.isNotEmpty) {
      try {
        final relData = await request('browse', {'browseId': relatedBrowseId});
        relatedSongs = _parseSections(relData, fallbackTitle: 'Related')
            .expand((s) => s.items)
            .where((item) =>
                item.id.isNotEmpty &&
                item.id != id &&
                (item.type == 'song' || item.type == 'video'))
            .toList();
      } catch (_) {}
    }

    final seen = <String>{};
    final out = <MusicItem>[];
    for (final item in [...queue, ...relatedSongs]) {
      if (seen.add(item.id)) out.add(item);
    }
    return out;
  }

  /// Fetch YouTube Music watch metadata & optional plain lyrics browse tab.
  Future<({String title, String artist, int? durationSeconds, String? ytLyrics, String? ytLyricsSource})>
      fetchTrackLyricsContext(String videoId) async {
    final id = _extractVideoId(videoId) ?? videoId.trim();
    if (id.isEmpty) {
      return (title: '', artist: '', durationSeconds: null, ytLyrics: null, ytLyricsSource: null);
    }
    final next = await request('next', {'videoId': id});
    final tabs = _extractWatchTabs(next);
    final queue = _extractQueueFromTabs(tabs);
    final matching = queue.where((t) => t.id == id);
    final current = matching.isNotEmpty ? matching.first : (queue.isNotEmpty ? queue.first : null);

    final title = current?.title ?? '';
    final artist = current?.artists.map((a) => a.name).where((n) => n.isNotEmpty).join(', ') ?? '';
    final durationSeconds = current?.durationSeconds;

    String? lyricsBrowseId;
    for (final tab in tabs) {
      if (_tabPageType(tab) == 'MUSIC_PAGE_TYPE_TRACK_LYRICS') {
        lyricsBrowseId = _asMap(_asMap(_asMap(_asMap(tab)['tabRenderer'])['endpoint'])['browseEndpoint'])['browseId']?.toString();
        break;
      }
    }

    String? ytLyrics;
    String? ytLyricsSource;
    if (lyricsBrowseId != null && lyricsBrowseId.isNotEmpty) {
      try {
        final data = await request('browse', {'browseId': lyricsBrowseId});
        final contents = _asList(_asMap(_asMap(data['contents'])['sectionListRenderer'])['contents']);
        for (final sec in contents) {
          final shelf = _asMap(_asMap(sec)['musicDescriptionShelfRenderer']);
          if (shelf.isNotEmpty) {
            final lyricText = _text(shelf['description']).trim();
            if (lyricText.isNotEmpty) {
              ytLyrics = lyricText;
              final footer = _text(shelf['footer']).trim();
              ytLyricsSource = footer.isNotEmpty ? footer : 'YouTube Music';
              break;
            }
          }
        }
      } catch (_) {}
    }

    return (
      title: title,
      artist: artist,
      durationSeconds: durationSeconds,
      ytLyrics: ytLyrics,
      ytLyricsSource: ytLyricsSource,
    );
  }

  /// Optional: pull liked tracks directly from logged-in YouTube Music library (`FEmusic_liked_videos`).
  Future<List<MusicItem>> getYtmLikedSongs() async {
    if (_cookieHeader == null) return const [];
    try {
      final data = await request('browse', {'browseId': 'FEmusic_liked_videos'});
      final sections = _parseSections(data, fallbackTitle: 'Liked');
      final out = <MusicItem>[];
      final seen = <String>{};
      for (final s in sections) {
        for (final item in s.items) {
          if (item.id.isNotEmpty && item.isPlayable && seen.add(item.id)) {
            out.add(item);
          }
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Pull recently played songs directly from signed-in YouTube Music (`FEmusic_history`).
  Future<List<MusicItem>> getYtmHistory() async {
    if (_cookieHeader == null) return const [];
    try {
      final data = await request('browse', {'browseId': 'FEmusic_history'});
      final sections = _parseSections(data, fallbackTitle: 'History');
      final out = <MusicItem>[];
      final seen = <String>{};
      for (final s in sections) {
        for (final item in s.items) {
          if (item.id.isNotEmpty && item.isPlayable && seen.add(item.id)) {
            out.add(item);
          }
        }
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  // ---------------------------------------------------------------------------
  // Direct Multi-Client Stream Resolver (Metrolist YTPlayerUtils style)
  // ---------------------------------------------------------------------------

  Future<ResolvedMediaStream> resolveAudioStream(
    String trackId, {
    AudioQuality quality = AudioQuality.hires,
    bool forceRefresh = false,
  }) async {
    final id = _extractVideoId(trackId) ?? trackId.trim();
    if (id.isEmpty) {
      throw const MusicApiException('ID lagu kosong', statusCode: 400);
    }

    final bundle = await _resolvePlayerBundle(id, forceRefresh: forceRefresh);
    final chosen = _pickAudioFormat(bundle.audio, quality);
    if (chosen == null) {
      throw const MusicApiException('Stream audio tidak tersedia untuk lagu ini', statusCode: 404);
    }
    final lowerMime = chosen.mimeType.toLowerCase();
    final isHls = lowerMime.contains('mpegurl') || chosen.url.contains('.m3u8');
    final isMp4 = lowerMime.contains('mp4') || lowerMime.contains('m4a');
    final isMp3 = lowerMime.contains('mpeg') && !isHls;
    final isFlac = lowerMime.contains('flac');
    return ResolvedMediaStream(
      url: chosen.url,
      headers: bundle.headers,
      mimeType: chosen.mimeType.split(';').first.trim(),
      extension: isFlac
          ? 'flac'
          : (isMp3 ? 'mp3' : (isMp4 ? 'm4a' : (isHls ? 'm3u8' : 'webm'))),
      expiresAt: bundle.expiresAt,
      clientName: bundle.clientName,
      bitrate: chosen.bitrate,
      codecs: chosen.codecs,
      sampleRateHz: chosen.codecs.toLowerCase().contains('opus') ? 48000 : 44100,
    );
  }

  Future<ResolvedMediaStream?> resolveVideoStream(
    String trackId, {
    String quality = 'medium',
    bool forceRefresh = false,
    bool forWebView = true,
  }) async {
    final id = _extractVideoId(trackId) ?? trackId.trim();
    if (id.isEmpty) return null;

    if (!forWebView) {
      try {
        final bundle = await _resolvePlayerBundle(id, forceRefresh: forceRefresh);
        final chosen = _pickVideoFormat(bundle.video, quality);
        if (chosen == null) return null;
        return ResolvedMediaStream(
          url: chosen.url,
          headers: bundle.headers,
          mimeType: chosen.mimeType.split(';').first.trim(),
          extension: 'mp4',
          expiresAt: bundle.expiresAt,
          clientName: bundle.clientName,
        );
      } catch (_) {
        return null;
      }
    }

    final cacheKey = '$id:$quality';
    if (!forceRefresh) {
      final cached = _webVideoCache[cacheKey];
      if (cached != null && !cached.isExpired) return cached;
      if (_webVideoCache.containsKey(cacheKey) && cached == null) return null;
    } else {
      _webVideoCache.remove(cacheKey);
    }

    const webViewHeaders = <String, String>{
      'User-Agent': _mobileAndroidUa,
      'Accept': '*/*',
    };

    bool _isChromiumCompatibleUrl(String url, String clientName) {
      if (clientName == 'ANDROID_VR') return false;
      final q = Uri.tryParse(url)?.queryParameters ?? const <String, String>{};
      final cParam = (q['c'] ?? '').toUpperCase();
      // iOS & Android VR googlevideo tokens are TLS/UA-bound and fail 403 inside Chromium <video>.
      if (cParam == 'IOS' ||
          cParam == 'IOS_PRODUCER' ||
          cParam == 'ANDROID_VR' ||
          cParam == 'VISIONOS') {
        return false;
      }
      return true;
    }

    Future<ResolvedMediaStream?> tryPickReachable(
      _CachedPlayerStreams? bundle, {
      required bool checkHeaders,
    }) async {
      if (bundle == null || bundle.video.isEmpty) return null;
      final compatible = bundle.video
          .where((f) => _isChromiumCompatibleUrl(f.url, bundle.clientName))
          .toList();
      if (compatible.isEmpty) return null;
      // Prefer progressive MP4s (18/22) -> AVC video/mp4 -> HLS m3u8 playable via hls.js
      final progressive = compatible
          .where((f) => f.itag == 18 || f.itag == 22)
          .toList();
      final chosen = progressive.isNotEmpty
          ? _pickVideoFormat(progressive, quality)
          : _pickVideoFormat(compatible, quality);
      if (chosen == null) return null;
      final hdrs = checkHeaders ? webViewHeaders : bundle.headers;
      final lowerMime = chosen.mimeType.toLowerCase();
      final isHls = lowerMime.contains('mpegurl') || chosen.url.contains('.m3u8');
      final ok = await _validateStreamUrl(
        chosen.url,
        hdrs,
        check512KiB: !isHls && chosen.url.contains('googlevideo.com'),
      );
      if (!ok) return null;
      return ResolvedMediaStream(
        url: chosen.url,
        headers: hdrs,
        mimeType: chosen.mimeType.split(';').first.trim(),
        extension: isHls ? 'm3u8' : 'mp4',
        expiresAt: bundle.expiresAt,
        clientName: bundle.clientName,
      );
    }

    // 1. Check already cached stream bundle from Chromium/WebView-compatible sources.
    final cachedBundle = _streamCache[id];
    if (cachedBundle != null && !cachedBundle.isExpired) {
      final res = await tryPickReachable(cachedBundle, checkHeaders: true);
      if (res != null) {
        _webVideoCache[cacheKey] = res;
        return res;
      }
    }

    // 2. Actively query WebView/Chromium-compatible InnerTube profiles (no UA/TLS lock!).
    await _ensureVisitorData();
    final hasCookies = _cookieHeader != null;
    for (final profileName in const [
      'MWEB',
      'TVHTML5_SIMPLY_EMBEDDED_PLAYER',
      'WEB_EMBEDDED_PLAYER',
      'WEB_REMIX',
      'TVHTML5',
      'VISIONOS_0_1',
    ]) {
      _InnerTubePlayerProfile? profile;
      for (final p in _playerProfiles) {
        if (p.name == profileName) {
          profile = p;
          break;
        }
      }
      if (profile == null) continue;
      if (profile.requiresAuth && !hasCookies) continue;
      try {
        final bundle = await _requestPlayerWithProfile(id, profile).timeout(
          const Duration(seconds: 6),
          onTimeout: () => _CachedPlayerStreams(
            audio: const [],
            video: const [],
            headers: const {},
            clientName: profileName,
            expiresAt: DateTime.now(),
          ),
        );
        final res = await tryPickReachable(bundle, checkHeaders: true);
        if (res != null) {
          _webVideoCache[cacheKey] = res;
          return res;
        }
      } catch (_) {}
    }

    // 3. Try SnapYT progressive MP4s (works cleanly in Chromium WebView without UA lock).
    try {
      final snapBundle = await _fetchSnapYtFallback(id).timeout(
        const Duration(seconds: 6),
        onTimeout: () => null,
      );
      final snapStream = await tryPickReachable(snapBundle, checkHeaders: true);
      if (snapStream != null) {
        _webVideoCache[cacheKey] = snapStream;
        return snapStream;
      }
    } catch (_) {}

    // 4. Try Piped progressive MP4s.
    try {
      final pipedBundle = await _fetchPipedFallback(id).timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
      final pipedStream = await tryPickReachable(pipedBundle, checkHeaders: true);
      if (pipedStream != null) {
        _webVideoCache[cacheKey] = pipedStream;
        return pipedStream;
      }
    } catch (_) {}

    // 5. Try Invidious public API progressive MP4s.
    try {
      final invBundle = await _fetchInvidiousFallback(id).timeout(
        const Duration(seconds: 5),
        onTimeout: () => null,
      );
      final invStream = await tryPickReachable(invBundle, checkHeaders: true);
      if (invStream != null) {
        _webVideoCache[cacheKey] = invStream;
        return invStream;
      }
    } catch (_) {}

    // Leave uncached so YouTube mobile watch WebView fallback runs immediately.
    return null;
  }

  /// Metrolist-style automatic matching from any playing Audio Track (`ATV`)
  /// to its corresponding Official Music Video (`OMV`) + segmentMap intro offset.
  Future<MatchedMusicVideo> resolveMatchingMusicVideo(MusicItem track) async {
    final id = _extractVideoId(track.id) ?? track.id.trim();
    if (id.isEmpty) {
      return MatchedMusicVideo(
        videoId: track.id,
        title: track.title,
      );
    }

    final cached = _mvMatchCache[id];
    if (cached != null) return cached;

    final inflight = _inFlightMvMatch[id];
    if (inflight != null) return inflight;

    final future = _resolveMatchingMusicVideoUncached(id, track);
    _inFlightMvMatch[id] = future;
    try {
      final res = await future;
      if (_mvMatchCache.length > 180) {
        _mvMatchCache.remove(_mvMatchCache.keys.first);
      }
      _mvMatchCache[id] = res;
      return res;
    } finally {
      _inFlightMvMatch.remove(id);
    }
  }

  Future<MatchedMusicVideo> _resolveMatchingMusicVideoUncached(
    String id,
    MusicItem track,
  ) async {
    // 1. Query InnerTube `next` for YouTube Music native `playlistPanelVideoWrapperRenderer`
    //    which maps ATV <-> OMV + `segmentMap` millisecond offset directly.
    try {
      final next = await request('next', {
        'videoId': id,
        'enablePersistentPlaylistPanel': true,
      }).timeout(const Duration(seconds: 6));
      final tabs = _extractWatchTabs(next);
      for (final tab in tabs) {
        final queueRenderer = _asMap(
          _asMap(_asMap(_asMap(tab)['tabRenderer'])['content'])['musicQueueRenderer'],
        );
        if (queueRenderer.isEmpty) continue;
        final panel = _asMap(
          _asMap(queueRenderer['content'])['playlistPanelRenderer'],
        );
        for (final rawEntry in _asList(panel['contents'])) {
          final entry = _asMap(rawEntry);
          final wrapper = _asMap(entry['playlistPanelVideoWrapperRenderer']);
          if (wrapper.isNotEmpty) {
            final primaryMap = _asMap(
              _asMap(wrapper['primaryRenderer'])['playlistPanelVideoRenderer'],
            );
            final primaryId = (primaryMap['videoId'] ??
                    _asMap(_asMap(primaryMap['navigationEndpoint'])['watchEndpoint'])['videoId'] ??
                    '')
                .toString()
                .trim();
            if (primaryId != id && primaryId.isNotEmpty) continue;

            final primaryType = _videoTypeOf(
              _asMap(_asMap(primaryMap['navigationEndpoint'])['watchEndpoint']),
            );
            final counterparts = _asList(wrapper['counterpart']);
            for (final rawCp in counterparts) {
              final cpWrap = _asMap(rawCp);
              final cpRenderer = _asMap(
                _asMap(cpWrap['counterpartRenderer'])['playlistPanelVideoRenderer'],
              );
              if (cpRenderer.isEmpty) continue;
              final cpItem = _parsePlaylistPanelItem(cpRenderer);
              final cpWatch = _asMap(
                _asMap(cpRenderer['navigationEndpoint'])['watchEndpoint'],
              );
              final cpType = _videoTypeOf(cpWatch);
              if (cpItem.id.isEmpty || cpItem.id == id) continue;

              // Calculate exact intro offset from segmentMap if present
              var autoOffsetSec = 0.0;
              final segments = _asList(_asMap(cpWrap['segmentMap'])['segment']);
              if (segments.isNotEmpty) {
                final firstSeg = _asMap(segments.first);
                final primaryStartMs = double.tryParse(
                      (firstSeg['primaryVideoStartTimeMilliseconds'] ?? '0')
                          .toString(),
                    ) ??
                    0.0;
                final counterpartStartMs = double.tryParse(
                      (firstSeg['counterpartVideoStartTimeMilliseconds'] ?? '0')
                          .toString(),
                    ) ??
                    0.0;
                autoOffsetSec =
                    ((counterpartStartMs - primaryStartMs) / 1000.0)
                        .clamp(-30.0, 30.0);
              }

              final isCpVideo = cpType == 'MUSIC_VIDEO_TYPE_OMV' ||
                  cpType == 'MUSIC_VIDEO_TYPE_UGC' ||
                  cpItem.type == 'video';
              final isPrimaryVideo = primaryType == 'MUSIC_VIDEO_TYPE_OMV' ||
                  primaryType == 'MUSIC_VIDEO_TYPE_UGC';
              if (!isPrimaryVideo && isCpVideo) {
                return MatchedMusicVideo(
                  videoId: cpItem.id,
                  title: cpItem.title.isNotEmpty ? cpItem.title : track.title,
                  autoOffsetSec: (autoOffsetSec * 10).round() / 10.0,
                  isOfficialCounterpart: true,
                  candidates: [cpItem],
                );
              }
            }

            if (primaryType == 'MUSIC_VIDEO_TYPE_OMV' ||
                primaryType == 'MUSIC_VIDEO_TYPE_UGC') {
              final primaryItem = _parsePlaylistPanelItem(primaryMap);
              return MatchedMusicVideo(
                videoId: id,
                title: primaryItem.title.isNotEmpty ? primaryItem.title : track.title,
                autoOffsetSec: 0.0,
                isOfficialCounterpart: true,
                candidates: [primaryItem],
              );
            }
          } else if (entry.containsKey('playlistPanelVideoRenderer')) {
            final itemMap = _asMap(entry['playlistPanelVideoRenderer']);
            final itemId = (itemMap['videoId'] ?? '').toString().trim();
            if (itemId == id) {
              final vt = _videoTypeOf(
                _asMap(_asMap(itemMap['navigationEndpoint'])['watchEndpoint']),
              );
              if (vt == 'MUSIC_VIDEO_TYPE_OMV' || vt == 'MUSIC_VIDEO_TYPE_UGC') {
                return MatchedMusicVideo(
                  videoId: id,
                  title: track.title,
                  autoOffsetSec: 0.0,
                  isOfficialCounterpart: true,
                  candidates: [_parsePlaylistPanelItem(itemMap)],
                );
              }
            }
          }
        }
      }
    } catch (_) {}

    if (track.type == 'video') {
      return MatchedMusicVideo(
        videoId: id,
        title: track.title,
        autoOffsetSec: 0.0,
        isOfficialCounterpart: true,
        candidates: [track],
      );
    }

    // 2. Automatically search YTM + YouTube Web videos and pick the closest Official Music Video.
    try {
      final candidates = await searchMusicVideos(track.title, track.artistDisplay);
      if (candidates.isNotEmpty) {
        final ranked = List<({MusicItem item, int score})>.from(
          candidates.map((c) => (item: c, score: _scoreMvCandidate(c, track))),
        )..sort((a, b) => b.score.compareTo(a.score));

        final top = ranked.first;
        if (top.score >= 16) {
          return MatchedMusicVideo(
            videoId: top.item.id,
            title: top.item.title,
            autoOffsetSec: 0.0,
            isOfficialCounterpart: false,
            candidates: ranked.map((e) => e.item).toList(),
          );
        }
        return MatchedMusicVideo(
          videoId: id,
          title: track.title,
          candidates: ranked.map((e) => e.item).toList(),
        );
      }
    } catch (_) {}

    return MatchedMusicVideo(
      videoId: id,
      title: track.title,
    );
  }

  static String _normMatchText(String s) {
    return s
        .toLowerCase()
        .replaceAll(
          RegExp(r'\s*[\(\[](?:feat|ft|prod|with|from|official|audio|lyrics?|video|mv)\.?[^\)\]]*[\)\]]', caseSensitive: false),
          ' ',
        )
        .replaceAll(RegExp(r'[^a-z0-9\u00c0-\u024f]+'), ' ')
        .trim();
  }

  static int _scoreMvCandidate(MusicItem candidate, MusicItem track) {
    if (candidate.id.isEmpty) return -1000;
    var score = 0;

    final trackTitleNorm = _normMatchText(track.title);
    final candTitleLower = candidate.title.toLowerCase();
    final candTitleNorm = _normMatchText(candidate.title);
    final candMetaLower =
        '${candidate.title} ${candidate.artistDisplay} ${candidate.subtitle ?? ''}'
            .toLowerCase();
    final trackTitleLower = track.title.toLowerCase();
    final primaryArtist = track.artistDisplay.split(',').first.trim().toLowerCase();

    // Title token overlap
    final titleTokens = trackTitleNorm
        .split(' ')
        .where((w) => w.length >= 2)
        .toSet();
    if (titleTokens.isNotEmpty) {
      var hits = 0;
      for (final tok in titleTokens) {
        if (candTitleNorm.contains(tok)) hits++;
      }
      score += ((hits / titleTokens.length) * 42).round();
    }
    if (trackTitleNorm.isNotEmpty && candTitleNorm == trackTitleNorm) {
      score += 14;
    }

    // Artist overlap
    if (primaryArtist.length >= 2 && candMetaLower.contains(primaryArtist)) {
      score += 26;
    }

    // Official Music Video indicators
    if (candidate.type == 'video') score += 12;
    if (candTitleLower.contains('official music video')) {
      score += 28;
    } else if (candTitleLower.contains('official video')) {
      score += 22;
    } else if (candTitleLower.contains('music video')) {
      score += 18;
    } else if (RegExp(r'\bmv\b').hasMatch(candTitleLower)) {
      score += 14;
    } else if (candTitleLower.contains('official')) {
      score += 10;
    }

    // Prefer matching original audio duration over teasers or 1-hour loops
    if (track.durationSeconds != null &&
        track.durationSeconds! > 0 &&
        candidate.durationSeconds != null &&
        candidate.durationSeconds! > 0) {
      final diff = (candidate.durationSeconds! - track.durationSeconds!).abs();
      if (diff <= 8) {
        score += 20;
      } else if (diff <= 22) {
        score += 12;
      } else if (diff <= 45) {
        score += 4;
      } else if (diff > 120) {
        score -= 32;
      }
    }

    // Penalize non-MV / low-match uploads unless track title explicitly contains them
    const avoidTerms = [
      'shorts',
      '#shorts',
      'reaction',
      'karaoke',
      'instrumental',
      'slowed',
      'sped up',
      'nightcore',
      '8d audio',
      '1 hour',
      'teaser',
      'trailer',
      'tutorial',
      'cover',
      'making of',
      'behind the scenes',
    ];
    for (final term in avoidTerms) {
      if (candMetaLower.contains(term) && !trackTitleLower.contains(term)) {
        score -= 28;
      }
    }
    if ((candTitleLower.contains('lyric video') || candTitleLower.contains('lirik')) &&
        !trackTitleLower.contains('lyric') &&
        !trackTitleLower.contains('lirik')) {
      score -= 8;
    }
    if (candTitleLower.contains('official audio') &&
        !candTitleLower.contains('video')) {
      score -= 14;
    }
    return score;
  }

  /// Finds actual YouTube Music / YouTube music videos matching a track so
  /// audio-only album tracks automatically resolve a real synced music video.
  Future<List<MusicItem>> searchMusicVideos(
    String title,
    String artist,
  ) async {
    final cleanTitle = title
        .replaceAll(RegExp(r'\s*[\(\[](?:feat|ft|prod|with|from)\.?[^\)\]]*[\)\]]', caseSensitive: false), '')
        .trim();
    final cleanArtist = artist.split(',').first.trim();
    final queries = <String>[
      if (cleanTitle.isNotEmpty && cleanArtist.isNotEmpty)
        '$cleanTitle $cleanArtist official music video',
      if (cleanTitle.isNotEmpty && cleanArtist.isNotEmpty)
        '$cleanTitle $cleanArtist official video',
      if (cleanTitle.isNotEmpty && cleanArtist.isNotEmpty)
        '$cleanTitle $cleanArtist',
      if (cleanTitle.isNotEmpty) cleanTitle,
    ];

    final out = <MusicItem>[];
    final seen = <String>{};
    for (final q in queries) {
      try {
        final res = await search(q, filter: 'videos');
        for (final item in res.results) {
          if (item.id.isNotEmpty && item.isPlayable && seen.add(item.id)) {
            out.add(item);
          }
        }
        if (out.length >= 6) break;
      } catch (_) {}
    }

    // Fallback to standard YouTube Web search (`youtube.com/youtubei/v1/search`)
    // when YouTube Music `videos` returns fewer than 2 candidates.
    if (out.length < 2 && cleanTitle.isNotEmpty) {
      final ytQuery = cleanArtist.isNotEmpty
          ? '$cleanTitle $cleanArtist official music video'
          : '$cleanTitle official music video';
      try {
        final ytItems = await _searchYoutubeWebVideos(ytQuery);
        for (final item in ytItems) {
          if (item.id.isNotEmpty && seen.add(item.id)) {
            out.add(item);
          }
        }
      } catch (_) {}
    }
    return out;
  }

  Future<List<MusicItem>> _searchYoutubeWebVideos(String query) async {
    await _ensureVisitorData();
    final res = await _dio.post<dynamic>(
      '$_ytApiBase/search?prettyPrint=false',
      data: {
        'context': {
          'client': {
            'clientName': 'WEB',
            'clientVersion': '2.20250601.01.00',
            'hl': hl,
            'gl': gl,
            'userAgent': _webUserAgent,
            if (_visitorData != null && _visitorData!.isNotEmpty)
              'visitorData': _visitorData,
          },
        },
        'query': query,
        'params': 'EgIQAQ%3D%3D',
      },
      options: Options(
        headers: const {
          'Content-Type': 'application/json',
          'User-Agent': _webUserAgent,
          'Origin': 'https://www.youtube.com',
          'Referer': 'https://www.youtube.com/',
        },
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 8),
      ),
    );
    final data = _asMap(res.data);
    final twoCol = _asMap(_asMap(data['contents'])['twoColumnSearchResultsRenderer']);
    final primary = _asMap(_asMap(twoCol['primaryContents'])['sectionListRenderer']);
    final out = <MusicItem>[];
    final seen = <String>{};
    for (final sec in _asList(primary['contents'])) {
      final itemSec = _asMap(_asMap(sec)['itemSectionRenderer']);
      for (final raw in _asList(itemSec['contents'])) {
        final vr = _asMap(_asMap(raw)['videoRenderer']);
        if (vr.isEmpty) continue;
        final vid = (vr['videoId'] ?? '').toString().trim();
        if (vid.isEmpty || !seen.add(vid)) continue;
        final title = _text(vr['title']);
        final author = _text(vr['ownerText']).isNotEmpty
            ? _text(vr['ownerText'])
            : _text(vr['shortBylineText']);
        final lenText = _text(vr['lengthText']);
        final dur = _durationOf([lenText]);
        final thumbs = _thumbs(vr);
        out.add(
          MusicItem(
            id: vid,
            title: title.isNotEmpty ? title : query,
            type: 'video',
            artists: author.isNotEmpty ? [MusicRef(name: author)] : const [],
            duration: dur.text,
            durationSeconds: dur.seconds,
            subtitle: author,
            thumbnails: thumbs,
          ),
        );
        if (out.length >= 8) return out;
      }
    }
    return out;
  }

  Future<_CachedPlayerStreams> _resolvePlayerBundle(
    String videoId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = _streamCache[videoId];
      if (cached != null && !cached.isExpired && cached.audio.isNotEmpty) {
        return cached;
      }
      final inflight = _inFlightStreams[videoId];
      if (inflight != null) return inflight;
    } else {
      _streamCache.remove(videoId);
    }

    final future = _fetchPlayerBundleUncached(videoId);
    _inFlightStreams[videoId] = future;
    try {
      final res = await future;
      if (_streamCache.length > 150) {
        final oldestKey = _streamCache.keys.first;
        _streamCache.remove(oldestKey);
      }
      _streamCache[videoId] = res;
      return res;
    } finally {
      _inFlightStreams.remove(videoId);
    }
  }

  Future<_CachedPlayerStreams> _fetchPlayerBundleUncached(String videoId) async {
    await _ensureVisitorData();
    MusicApiException? lastErr;
    final hasCookies = _cookieHeader != null;

    for (final profile in _playerProfiles) {
      if (profile.requiresAuth && !hasCookies) continue;
      try {
        final bundle = await _requestPlayerWithProfile(videoId, profile);
        if (bundle.audio.isEmpty) continue;

        // Validate every quality bucket candidate or the primary picked URL past any CDN cutoff
        final probeTarget = _pickAudioFormat(bundle.audio, AudioQuality.high) ?? bundle.audio.first;
        final isHls = probeTarget.mimeType.toLowerCase().contains('mpegurl') ||
            probeTarget.url.contains('.m3u8');
        final reachable = await _validateStreamUrl(
          probeTarget.url,
          bundle.headers,
          check512KiB: !isHls && profile.verify512KiB,
        );
        if (reachable) {
          return bundle;
        }
        lastErr = MusicApiException(
          'Stream ${profile.name} ditolak CDN (403/410)',
          statusCode: 403,
        );
      } on MusicApiException catch (err) {
        lastErr = err;
      } catch (err) {
        lastErr = MusicApiException(err.toString());
      }
    }

    // Serverless backup #1: SnapYT direct resolver (data-force CDN URLs, no Archys server needed)
    try {
      final snapBundle = await _fetchSnapYtFallback(videoId);
      if (snapBundle != null && snapBundle.audio.isNotEmpty) {
        return snapBundle;
      }
    } catch (err) {
      lastErr ??= err is MusicApiException ? err : MusicApiException(err.toString());
    }

    // Serverless backup #2: Public Piped / streams API
    try {
      final pipedBundle = await _fetchPipedFallback(videoId);
      if (pipedBundle != null && pipedBundle.audio.isNotEmpty) {
        return pipedBundle;
      }
    } catch (_) {}

    throw lastErr ??
        const MusicApiException(
          'Tidak dapat memutar lagu ini secara langsung. Periksa jaringan atau masuk ke akun YouTube Music.',
          statusCode: 502,
        );
  }

  Future<_CachedPlayerStreams> _requestPlayerWithProfile(
    String videoId,
    _InnerTubePlayerProfile profile,
  ) async {
    _PlayerJsCipher? cipher;
    if (profile.supportsCipher) {
      cipher = await _ensurePlayerCipher(videoId);
    }

    final clientMap = <String, dynamic>{
      ...profile.clientPayload,
      'hl': hl,
      'gl': gl,
      'userAgent': profile.userAgent,
      if (_visitorData != null && _visitorData!.isNotEmpty) 'visitorData': _visitorData,
    };
    final context = <String, dynamic>{
      'client': clientMap,
      'user': {'lockedSafetyMode': false},
      'request': {'useSsl': true},
    };

    final reqHeaders = <String, String>{
      'Content-Type': 'application/json',
      'X-YouTube-Client-Name': profile.clientId,
      'X-YouTube-Client-Version': profile.clientVersion,
      'User-Agent': profile.userAgent,
      if (_visitorData != null && _visitorData!.isNotEmpty)
        'X-Goog-Visitor-Id': _visitorData!,
    };

    if (profile.sendWebOrigin) {
      final origin = profile.originUrl ?? 'https://music.youtube.com';
      reqHeaders['Origin'] = origin;
      reqHeaders['Referer'] = '$origin/';
      if (_cookieHeader != null) {
        reqHeaders['Cookie'] = _cookieHeader!;
        reqHeaders['X-Goog-AuthUser'] = '0';
        reqHeaders['X-Origin'] = origin;
        final sapisid = _sapisid;
        if (sapisid != null) {
          final ts = (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString();
          final digest = _sha1Hex('$ts $sapisid $origin');
          reqHeaders['Authorization'] = 'SAPISIDHASH ${ts}_$digest';
        }
      }
    }

    final contentPlaybackContext = <String, dynamic>{
      'html5Preference': 'HTML5_PREF_WANTS',
      if (cipher != null && cipher.sts.isNotEmpty)
        'signatureTimestamp': int.tryParse(cipher.sts) ?? cipher.sts,
    };

    final playbackContext = <String, dynamic>{
      'contentPlaybackContext': contentPlaybackContext,
      if (profile.sendThirdPartyEmbed)
        'thirdParty': {'embedUrl': 'https://www.youtube.com/embed/$videoId'},
    };

    final payload = <String, dynamic>{
      'context': context,
      'videoId': videoId,
      'contentCheckOk': true,
      'racyCheckOk': true,
      'playbackContext': playbackContext,
    };

    final List<String> endpoints;
    if (profile.musicOnly) {
      endpoints = ['$_musicApiBase/player?prettyPrint=false'];
    } else if (profile.ytOnly) {
      endpoints = ['$_ytApiBase/player?prettyPrint=false'];
    } else if (profile.preferMusicEndpoint) {
      endpoints = [
        '$_musicApiBase/player?prettyPrint=false',
        '$_ytApiBase/player?prettyPrint=false',
      ];
    } else {
      endpoints = [
        '$_ytApiBase/player?prettyPrint=false',
        '$_musicApiBase/player?prettyPrint=false',
      ];
    }

    Map<String, dynamic>? responseMap;
    MusicApiException? endpointErr;
    for (final url in endpoints) {
      try {
        final res = await _dio.post<dynamic>(
          url,
          data: payload,
          options: Options(
            headers: reqHeaders,
            connectTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 8),
          ),
        );
        final map = _asMap(res.data);
        _captureVisitorData(map);
        final playability = _asMap(map['playabilityStatus']);
        final status = (playability['status'] ?? '').toString().toUpperCase();
        if (status.isEmpty || status == 'OK') {
          if (_asMap(map['streamingData']).isNotEmpty) {
            responseMap = map;
            break;
          }
        } else {
          final reason = (playability['reason'] ?? 'Playability status $status').toString();
          endpointErr = MusicApiException(
            reason,
            statusCode: (status == 'UNPLAYABLE' || status == 'LOGIN_REQUIRED') ? 403 : 404,
          );
        }
      } on DioException catch (e) {
        endpointErr = MusicApiException(
          e.message ?? 'Player ${profile.name} gagal',
          statusCode: e.response?.statusCode,
        );
      } catch (e) {
        endpointErr = MusicApiException(e.toString());
      }
    }

    if (responseMap == null) {
      throw endpointErr ?? MusicApiException('Player ${profile.name} tidak mengembalikan stream');
    }

    final streamingData = _asMap(responseMap['streamingData']);
    final adaptiveRaw = _asList(streamingData['adaptiveFormats']);
    final muxedRaw = _asList(streamingData['formats']);

    final audio = <_StreamFormat>[];
    final video = <_StreamFormat>[];

    void addFormat(dynamic raw, {required bool isMuxed}) {
      final f = _asMap(raw);
      var directUrl = (f['url'] ?? '').toString().trim();
      if (directUrl.isEmpty) {
        final rawCipher = (f['signatureCipher'] ?? f['cipher'] ?? '').toString().trim();
        if (rawCipher.isNotEmpty && cipher != null) {
          directUrl = _decipherSignatureUrl(rawCipher, cipher) ?? '';
        }
      }
      if (directUrl.isEmpty) return;

      final mime = (f['mimeType'] ?? '').toString();
      final lowerMime = mime.toLowerCase();
      final codecsMatch = RegExp(r'codecs="([^"]+)"').firstMatch(mime);
      final parsed = _StreamFormat(
        itag: (f['itag'] as num?)?.toInt(),
        mimeType: mime,
        codecs: codecsMatch?.group(1) ?? '',
        bitrate: (f['bitrate'] as num?)?.toInt() ??
            (f['averageBitrate'] as num?)?.toInt() ??
            0,
        height: (f['height'] as num?)?.toInt(),
        url: directUrl,
      );

      if (lowerMime.startsWith('audio/')) {
        audio.add(parsed);
      } else if (lowerMime.startsWith('video/')) {
        video.add(parsed);
        // Muxed progressive MP4 (e.g. itag 18 from IOS_PRODUCER) also works natively as audio in ExoPlayer!
        if (isMuxed &&
            (lowerMime.contains('mp4') || (f['audioQuality'] ?? '').toString().isNotEmpty)) {
          audio.add(
            _StreamFormat(
              itag: parsed.itag,
              mimeType: 'audio/mp4',
              codecs: 'mp4a.40.2',
              bitrate: parsed.bitrate > 0 ? min(parsed.bitrate, 128000) : 96000,
              url: directUrl,
            ),
          );
        }
      }
    }

    for (final raw in adaptiveRaw) {
      addFormat(raw, isMuxed: false);
    }
    for (final raw in muxedRaw) {
      addFormat(raw, isMuxed: true);
    }

    // Fallback to HLS master playlist if adaptive formats lacked usable audio/video URLs
    final hlsUrl = (streamingData['hlsManifestUrl'] ?? '').toString().trim();
    if (hlsUrl.isNotEmpty) {
      if (audio.isEmpty) {
        audio.add(
          _StreamFormat(
            mimeType: 'application/vnd.apple.mpegurl',
            codecs: 'mp4a.40.2',
            bitrate: 128000,
            url: hlsUrl,
          ),
        );
      }
      video.add(
        _StreamFormat(
          mimeType: 'application/vnd.apple.mpegurl',
          codecs: 'avc1,mp4a.40.2',
          bitrate: 900000,
          height: 480,
          url: hlsUrl,
        ),
      );
    }

    final expiresInSec = int.tryParse((streamingData['expiresInSeconds'] ?? '').toString()) ?? 18000;
    final safeTtlSec = max(120, expiresInSec - 180);

    // Strip "gzip" marker from playback headers so Android ExoPlayer doesn't mismatch headers.
    final playbackUa = profile.userAgent.replaceAll(' gzip', '').trim();
    final streamHeaders = <String, String>{
      'User-Agent': playbackUa,
      'Accept': '*/*',
      if (profile.sendWebOrigin) ...{
        'Origin': profile.originUrl ?? 'https://music.youtube.com',
        'Referer': '${profile.originUrl ?? 'https://music.youtube.com'}/',
      },
    };

    return _CachedPlayerStreams(
      audio: audio,
      video: video,
      headers: streamHeaders,
      clientName: profile.name,
      expiresAt: DateTime.now().add(Duration(seconds: safeTtlSec)),
    );
  }

  Future<_PlayerJsCipher?> _ensurePlayerCipher(String videoId) async {
    final cached = _cachedCipher;
    if (cached != null && !cached.isExpired) return cached;

    try {
      final res = await _dio.get<dynamic>(
        'https://www.youtube.com/embed/$videoId',
        options: Options(
          responseType: ResponseType.plain,
          headers: const {
            'User-Agent': _webUserAgent,
            'Referer': 'https://www.youtube.com/',
          },
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final html = res.data?.toString() ?? '';
      final stsMatch = RegExp(r'"sts"\s*:\s*(\d+)').firstMatch(html);
      final jsMatch = RegExp(r'"jsUrl"\s*:\s*"([^"]+)"').firstMatch(html) ??
          RegExp(r'(/s/player/[a-zA-Z0-9_-]+/[^"]+?/base\.js)').firstMatch(html);
      final sts = stsMatch?.group(1) ?? '';
      final jsPath = jsMatch?.group(1)?.replaceAll(r'\/', '/') ?? '';
      if (jsPath.isEmpty) {
        return sts.isNotEmpty
            ? _PlayerJsCipher(sts: sts, ops: const [], fetchedAt: DateTime.now())
            : null;
      }
      final jsUrl = jsPath.startsWith('http') ? jsPath : 'https://www.youtube.com$jsPath';
      final jsRes = await _dio.get<dynamic>(
        jsUrl,
        options: Options(
          responseType: ResponseType.plain,
          headers: const {'User-Agent': _webUserAgent},
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      final jsBody = jsRes.data?.toString() ?? '';
      final ops = _parseSignatureOps(jsBody);
      final parsed = _PlayerJsCipher(
        sts: sts,
        ops: ops,
        fetchedAt: DateTime.now(),
      );
      _cachedCipher = parsed;
      return parsed;
    } catch (_) {
      return _cachedCipher;
    }
  }

  static List<({String op, int arg})> _parseSignatureOps(String js) {
    if (js.isEmpty) return const [];
    final fnMatch = RegExp(
      r'([a-zA-Z0-9_$]+)=function\(([a-zA-Z0-9_$]+)\)\{\2=\2\.split\(""\);(.*?)return \2\.join\(""\)',
      dotAll: true,
    ).firstMatch(js);
    if (fnMatch == null) return const [];
    final body = fnMatch.group(3) ?? '';
    final callMatches = RegExp(
      r'([a-zA-Z0-9_$]+)\.(?:([a-zA-Z0-9_$]+)|\["([^"]+)"\])\([a-zA-Z0-9_$]+,\s*(\d+)\)',
    ).allMatches(body).toList();
    if (callMatches.isEmpty) return const [];
    final helperName = callMatches.first.group(1) ?? '';
    if (helperName.isEmpty) return const [];

    final escapedHelper = RegExp.escape(helperName);
    final helperMatch = RegExp(
      'var $escapedHelper=\\{(.*?)\\};',
      dotAll: true,
    ).firstMatch(js);
    if (helperMatch == null) return const [];
    final helperBody = helperMatch.group(1) ?? '';

    final methodKind = <String, String>{};
    for (final m in RegExp(r'([a-zA-Z0-9_$]+):function\([^)]*\)\{([^}]+)\}').allMatches(helperBody)) {
      final name = m.group(1)!;
      final code = m.group(2)!;
      if (code.contains('.reverse()')) {
        methodKind[name] = 'r';
      } else if (code.contains('.splice(')) {
        methodKind[name] = 's';
      } else {
        methodKind[name] = 'w';
      }
    }

    final ops = <({String op, int arg})>[];
    for (final call in callMatches) {
      final mName = call.group(2) ?? call.group(3) ?? '';
      final op = methodKind[mName];
      final arg = int.tryParse(call.group(4) ?? '0') ?? 0;
      if (op != null) {
        ops.add((op: op, arg: arg));
      }
    }
    return ops;
  }

  static String? _decipherSignatureUrl(String rawCipher, _PlayerJsCipher cipher) {
    final params = Uri.splitQueryString(rawCipher);
    final baseUrl = (params['url'] ?? '').trim();
    if (baseUrl.isEmpty) return null;
    final sig = (params['s'] ?? '').trim();
    if (sig.isEmpty) return baseUrl;
    if (cipher.ops.isEmpty) return null;

    final sp = (params['sp'] ?? 'signature').trim();
    final deciphered = cipher.decipher(sig);
    final uri = Uri.tryParse(baseUrl);
    if (uri == null) return null;
    final nextQuery = Map<String, String>.from(uri.queryParameters)..[sp] = deciphered;
    return uri.replace(queryParameters: nextQuery).toString();
  }

  Future<_CachedPlayerStreams?> _fetchSnapYtFallback(String videoId) async {
    const base = 'https://www.snapyt.app';
    const ajax = '$base/wp-admin/admin-ajax.php';
    const homeId = '$base/id/';
    const headers = <String, String>{
      'User-Agent': _mobileAndroidUa,
      'Accept': 'text/html,application/json,application/xhtml+xml,*/*;q=0.8',
      'Accept-Language': 'id-ID,id;q=0.9,en;q=0.8',
      'Referer': homeId,
      'Origin': base,
      'X-Requested-With': 'XMLHttpRequest',
    };

    Future<String?> fetchNonce() async {
      if (_snapYtNonce != null && DateTime.now().isBefore(_snapYtNonceExpires)) {
        return _snapYtNonce;
      }
      try {
        final r = await _dio.post<dynamic>(
          ajax,
          data: 'action=vd_fresh_nonce',
          options: Options(
            contentType: Headers.formUrlEncodedContentType,
            headers: headers,
            connectTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 8),
          ),
        );
        final map = _asMap(r.data);
        final nonce = _asMap(map['data'])['nonce']?.toString().trim();
        if (nonce != null && nonce.isNotEmpty) {
          _snapYtNonce = nonce;
          _snapYtNonceExpires = DateTime.now().add(const Duration(minutes: 7));
          return nonce;
        }
      } catch (_) {}
      try {
        final homeRes = await _dio.get<dynamic>(
          homeId,
          options: Options(
            responseType: ResponseType.plain,
            headers: const {'User-Agent': _mobileAndroidUa},
            connectTimeout: const Duration(seconds: 6),
            receiveTimeout: const Duration(seconds: 8),
          ),
        );
        final m = RegExp(r'"nonce"\s*:\s*"([a-f0-9]+)"').firstMatch(homeRes.data?.toString() ?? '');
        if (m != null && m.group(1) != null) {
          _snapYtNonce = m.group(1);
          _snapYtNonceExpires = DateTime.now().add(const Duration(minutes: 7));
          return _snapYtNonce;
        }
      } catch (_) {}
      return null;
    }

    var nonce = await fetchNonce();
    if (nonce == null || nonce.isEmpty) return null;

    final ytUrl = 'https://www.youtube.com/watch?v=$videoId';
    String? redirectUrl;
    for (var attempt = 0; attempt < 2; attempt++) {
      final res = await _dio.post<dynamic>(
        ajax,
        data: {
          'action': 'process_video_url',
          'video_url': ytUrl,
          'security': nonce,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: headers,
          connectTimeout: const Duration(seconds: 7),
          receiveTimeout: const Duration(seconds: 12),
          validateStatus: (c) => c != null && c < 500,
        ),
      );
      if (res.statusCode == 403 || res.data == -1 || res.data?.toString().trim() == '-1') {
        _snapYtNonce = null;
        nonce = await fetchNonce();
        if (nonce == null) break;
        continue;
      }
      final map = _asMap(res.data);
      final data = _asMap(map['data']);
      final redir = (data['redirect'] ?? '').toString().trim();
      if (redir.isNotEmpty) {
        redirectUrl = redir.startsWith('http') ? redir : '$base$redir';
        break;
      }
      break;
    }
    if (redirectUrl == null || redirectUrl.isEmpty) return null;

    final previewRes = await _dio.get<dynamic>(
      redirectUrl,
      options: Options(
        responseType: ResponseType.plain,
        headers: const {'User-Agent': _mobileAndroidUa, 'Referer': homeId},
        connectTimeout: const Duration(seconds: 7),
        receiveTimeout: const Duration(seconds: 12),
      ),
    );
    final html = previewRes.data?.toString() ?? '';
    if (html.isEmpty) return null;

    final audio = <_StreamFormat>[];
    final video = <_StreamFormat>[];
    for (final optMatch in RegExp(r'<option([^>]*)>([^<]*)</option>', caseSensitive: false).allMatches(html)) {
      final attrs = optMatch.group(1) ?? '';
      final text = _decodeHtmlEntities(optMatch.group(2) ?? '');
      String? attrOf(String key) {
        final m = RegExp('\\b$key="([^"]*)"', caseSensitive: false).firstMatch(attrs);
        return m != null ? _decodeHtmlEntities(m.group(1) ?? '') : null;
      }

      // SnapYT's data-force endpoint works cleanly without IP-lock; data-url is IP-locked.
      final forceUrl = (attrOf('data-force') ?? '').trim();
      if (forceUrl.isEmpty || !forceUrl.startsWith('http')) continue;

      final kind = (attrOf('data-kind') ?? '').toLowerCase();
      final ext = (attrOf('data-ext') ?? '').toLowerCase();
      final mp3Attr = attrOf('data-mp3');
      final kbpsMatch = RegExp(r'(\d{2,3})\s*kbps', caseSensitive: false).firstMatch(text);
      final kbps = int.tryParse(mp3Attr ?? '') ??
          int.tryParse(kbpsMatch?.group(1) ?? '') ??
          128;
      final resMatch = RegExp(r'(\d{3,4})p').firstMatch(text);
      final height = int.tryParse(resMatch?.group(1) ?? '');

      if (kind == 'audio-only' || ext == 'm4a' || ext == 'mp3' || mp3Attr != null) {
        final mime = ext == 'mp3' || mp3Attr != null
            ? 'audio/mpeg'
            : (ext == 'webm' ? 'audio/webm' : 'audio/mp4');
        audio.add(
          _StreamFormat(
            mimeType: mime,
            codecs: mime == 'audio/mp4' ? 'mp4a.40.2' : '',
            bitrate: kbps * 1000,
            url: forceUrl,
          ),
        );
      } else if (kind.contains('video')) {
        video.add(
          _StreamFormat(
            mimeType: 'video/mp4',
            codecs: 'avc1',
            bitrate: (height ?? 360) * 1500,
            height: height,
            url: forceUrl,
          ),
        );
      }
    }

    if (audio.isEmpty && video.isEmpty) return null;
    if (audio.isEmpty && video.isNotEmpty) {
      audio.add(
        _StreamFormat(
          mimeType: 'audio/mp4',
          codecs: 'mp4a.40.2',
          bitrate: 96000,
          url: video.first.url,
        ),
      );
    }

    final probe = _pickAudioFormat(audio, AudioQuality.high) ?? audio.first;
    final ok = await _validateStreamUrl(
      probe.url,
      const {'User-Agent': _mobileAndroidUa, 'Accept': '*/*'},
    );
    if (!ok) return null;

    return _CachedPlayerStreams(
      audio: audio,
      video: video,
      headers: const {
        'User-Agent': _mobileAndroidUa,
        'Accept': '*/*',
      },
      clientName: 'SNAPYT',
      expiresAt: DateTime.now().add(const Duration(minutes: 45)),
    );
  }

  Future<_CachedPlayerStreams?> _fetchPipedFallback(String videoId) async {
    const hosts = [
      'https://pipedapi.kavin.rocks',
      'https://pipedapi.adminforge.de',
      'https://api.piped.private.coffee',
    ];
    for (final host in hosts) {
      try {
        final res = await _dio.get<dynamic>(
          '$host/streams/$videoId',
          options: Options(
            connectTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 5),
          ),
        );
        final map = _asMap(res.data);
        final rawAudio = _asList(map['audioStreams']);
        final rawVideo = _asList(map['videoStreams']);
        final audio = <_StreamFormat>[];
        final video = <_StreamFormat>[];

        for (final item in rawAudio) {
          final f = _asMap(item);
          final u = (f['url'] ?? '').toString().trim();
          if (u.isEmpty) continue;
          audio.add(
            _StreamFormat(
              itag: (f['itag'] as num?)?.toInt(),
              mimeType: (f['mimeType'] ?? 'audio/mp4').toString(),
              codecs: (f['codec'] ?? '').toString(),
              bitrate: (f['bitrate'] as num?)?.toInt() ?? 128000,
              url: u,
            ),
          );
        }
        for (final item in rawVideo) {
          final f = _asMap(item);
          if (f['videoOnly'] == true) continue;
          final u = (f['url'] ?? '').toString().trim();
          if (u.isEmpty) continue;
          final qMatch = RegExp(r'(\d+)').firstMatch((f['quality'] ?? '').toString());
          video.add(
            _StreamFormat(
              itag: (f['itag'] as num?)?.toInt(),
              mimeType: (f['mimeType'] ?? 'video/mp4').toString(),
              codecs: (f['codec'] ?? '').toString(),
              bitrate: (f['bitrate'] as num?)?.toInt() ?? 500000,
              height: int.tryParse(qMatch?.group(1) ?? ''),
              url: u,
            ),
          );
        }

        if (audio.isEmpty) continue;
        final probe = _pickAudioFormat(audio, AudioQuality.high) ?? audio.first;
        const h = {'User-Agent': _webUserAgent, 'Accept': '*/*'};
        if (await _validateStreamUrl(probe.url, h)) {
          return _CachedPlayerStreams(
            audio: audio,
            video: video,
            headers: h,
            clientName: 'PIPED',
            expiresAt: DateTime.now().add(const Duration(minutes: 45)),
          );
        }
      } catch (_) {}
    }
    return null;
  }

  Future<_CachedPlayerStreams?> _fetchInvidiousFallback(String videoId) async {
    const hosts = [
      'https://inv.nadeko.net',
      'https://invidious.nerdvpn.de',
      'https://yewtu.be',
      'https://vid.puffyan.us',
    ];
    for (final host in hosts) {
      try {
        final res = await _dio.get<dynamic>(
          '$host/api/v1/videos/$videoId',
          options: Options(
            connectTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 5),
          ),
        );
        final map = _asMap(res.data);
        final formatStreams = _asList(map['formatStreams']);
        final adaptive = _asList(map['adaptiveFormats']);
        final audio = <_StreamFormat>[];
        final video = <_StreamFormat>[];

        for (final item in formatStreams) {
          final f = _asMap(item);
          final u = (f['url'] ?? '').toString().trim();
          if (u.isEmpty) continue;
          final type = (f['type'] ?? 'video/mp4').toString();
          final resLabel = (f['resolution'] ?? '').toString();
          final hMatch = RegExp(r'(\d+)').firstMatch(resLabel);
          video.add(
            _StreamFormat(
              itag: int.tryParse((f['itag'] ?? '').toString()),
              mimeType: type,
              codecs: 'avc1,mp4a.40.2',
              bitrate: 700000,
              height: int.tryParse(hMatch?.group(1) ?? ''),
              url: u,
            ),
          );
        }

        for (final item in adaptive) {
          final f = _asMap(item);
          final u = (f['url'] ?? '').toString().trim();
          final type = (f['type'] ?? '').toString();
          if (u.isEmpty) continue;
          if (type.toLowerCase().startsWith('audio/')) {
            audio.add(
              _StreamFormat(
                itag: int.tryParse((f['itag'] ?? '').toString()),
                mimeType: type,
                codecs: (f['encoding'] ?? '').toString(),
                bitrate: int.tryParse((f['bitrate'] ?? '').toString()) ?? 128000,
                url: u,
              ),
            );
          }
        }

        if (video.isEmpty && audio.isEmpty) continue;
        if (audio.isEmpty && video.isNotEmpty) {
          audio.add(
            _StreamFormat(
              mimeType: 'audio/mp4',
              codecs: 'mp4a.40.2',
              bitrate: 96000,
              url: video.first.url,
            ),
          );
        }
        final probe = video.isNotEmpty ? video.first : audio.first;
        const h = {'User-Agent': _mobileAndroidUa, 'Accept': '*/*'};
        if (await _validateStreamUrl(probe.url, h)) {
          return _CachedPlayerStreams(
            audio: audio,
            video: video,
            headers: h,
            clientName: 'INVIDIOUS',
            expiresAt: DateTime.now().add(const Duration(minutes: 45)),
          );
        }
      } catch (_) {}
    }
    return null;
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'");
  }

  Future<bool> _validateStreamUrl(
    String url,
    Map<String, String> headers, {
    bool check512KiB = false,
  }) async {
    Future<bool> probeRange(String rangeHeader) async {
      try {
        final res = await _dio.get<List<int>>(
          url,
          options: Options(
            responseType: ResponseType.bytes,
            connectTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 5),
            sendTimeout: const Duration(seconds: 4),
            headers: {
              ...headers,
              'Range': rangeHeader,
            },
            validateStatus: (code) => code != null && code < 500,
          ),
        );
        final code = res.statusCode ?? 0;
        if (code == 200 || code == 206 || code == 416) return true;
        if (code == 401 || code == 403 || code == 404 || code == 410) return false;
        return false;
      } catch (_) {
        // Network blip shouldn't permanently kill an otherwise valid stream URL unless explicit 403
        return true;
      }
    }

    if (check512KiB) {
      // ANDROID_VR often allows bytes=0-1 (206) then fails with 403 past 512 KiB; probe 512 KiB directly.
      return probeRange('bytes=524288-524289');
    }
    return probeRange('bytes=0-1');
  }

  _StreamFormat? _pickAudioFormat(List<_StreamFormat> list, AudioQuality quality) {
    if (list.isEmpty) return null;
    final mp4s = list
        .where((f) =>
            f.mimeType.toLowerCase().contains('audio/mp4') ||
            f.mimeType.toLowerCase().contains('audio/mpeg'))
        .toList();
    if (quality == AudioQuality.hires) {
      final allSorted = List<_StreamFormat>.from(list)
        ..sort((a, b) => a.bitrate.compareTo(b.bitrate));
      final lossless = allSorted.where((f) {
        final m = f.mimeType.toLowerCase();
        final c = f.codecs.toLowerCase();
        return m.contains('flac') || c.contains('flac') || c.contains('alac');
      }).toList();
      if (lossless.isNotEmpty) return lossless.last;
      return allSorted.last;
    }
    final pool = mp4s.isNotEmpty ? mp4s : list;
    final sorted = List<_StreamFormat>.from(pool)
      ..sort((a, b) => a.bitrate.compareTo(b.bitrate));
    if (quality == AudioQuality.low) return sorted.first;
    if (quality == AudioQuality.medium && sorted.length > 1) {
      return sorted[(sorted.length - 1) ~/ 2];
    }
    return sorted.last;
  }

  _StreamFormat? _pickVideoFormat(List<_StreamFormat> list, String quality) {
    if (list.isEmpty) return null;
    final mp4Pool = list.where((f) => f.mimeType.toLowerCase().contains('video/mp4')).toList();
    final pool = mp4Pool.isNotEmpty ? mp4Pool : list;
    final avcPool = pool
        .where((f) => f.codecs.toLowerCase().contains('avc1') || f.codecs.isEmpty)
        .toList();
    final preferred = avcPool.isNotEmpty ? avcPool : pool;
    final under720 = preferred.where((f) => f.height == null || f.height! <= 720).toList();
    final candidates = quality == 'high'
        ? preferred
        : (under720.isNotEmpty ? under720 : preferred);
    final sorted = List<_StreamFormat>.from(candidates)
      ..sort((a, b) => a.bitrate.compareTo(b.bitrate));
    if (quality == 'low') return sorted.first;
    if (quality == 'medium' && sorted.length > 1) {
      return sorted[(sorted.length - 1) ~/ 2];
    }
    return sorted.last;
  }

  // ---------------------------------------------------------------------------
  // InnerTube Response Parsers (1:1 parity with Archys backend scraper)
  // ---------------------------------------------------------------------------

  List<Map<String, dynamic>> _sectionLists(Map<String, dynamic> data) {
    final root = _asMap(data['contents']);
    final tabs = [
      ..._asList(_asMap(root['singleColumnBrowseResultsRenderer'])['tabs']),
      ..._asList(_asMap(root['twoColumnBrowseResultsRenderer'])['tabs']),
      ..._asList(_asMap(root['tabbedSearchResultsRenderer'])['tabs']),
    ];

    final out = <Map<String, dynamic>>[];
    final rootSec = _asMap(root['sectionListRenderer']);
    if (rootSec.isNotEmpty) out.add(rootSec);

    for (final t in tabs) {
      final sec = _asMap(_asMap(_asMap(_asMap(t)['tabRenderer'])['content'])['sectionListRenderer']);
      if (sec.isNotEmpty) out.add(sec);
    }

    final secondary = _asMap(_asMap(_asMap(root['twoColumnBrowseResultsRenderer'])['secondaryContents'])['sectionListRenderer']);
    if (secondary.isNotEmpty) out.add(secondary);

    return out;
  }

  Map<String, dynamic>? _findHeader(Map<String, dynamic> data) {
    final root = _asMap(data['contents']);
    final tabs = [
      ..._asList(_asMap(root['singleColumnBrowseResultsRenderer'])['tabs']),
      ..._asList(_asMap(root['twoColumnBrowseResultsRenderer'])['tabs']),
    ];
    for (final t in tabs) {
      final contents = _asList(_asMap(_asMap(_asMap(_asMap(t)['tabRenderer'])['content'])['sectionListRenderer'])['contents']);
      for (final sec in contents) {
        final secMap = _asMap(sec);
        if (secMap.containsKey('musicResponsiveHeaderRenderer')) {
          return _asMap(secMap['musicResponsiveHeaderRenderer']);
        }
        if (secMap.containsKey('musicDetailHeaderRenderer')) {
          return _asMap(secMap['musicDetailHeaderRenderer']);
        }
      }
    }
    final hdr = _asMap(data['header']);
    if (hdr.containsKey('musicImmersiveHeaderRenderer')) {
      return _asMap(hdr['musicImmersiveHeaderRenderer']);
    }
    if (hdr.containsKey('musicVisualHeaderRenderer')) {
      return _asMap(hdr['musicVisualHeaderRenderer']);
    }
    return null;
  }

  _ParsedHeader? _parseHeader(Map<String, dynamic>? header) {
    if (header == null || header.isEmpty) return null;
    final subtitle = _text(header['subtitle']);
    final secondSubtitle = _text(header['secondSubtitle']);
    final trackMatch = RegExp(r'([\d,]+)\s+(?:songs?|tracks?|episodes?|videos?|lagu)', caseSensitive: false)
        .firstMatch(secondSubtitle);
    final durationMatch = RegExp(
      r'((?:\d+\s+)?(?:hours?|minutes?|seconds?|jam|menit|detik)(?:,\s*)?)+',
      caseSensitive: false,
    ).firstMatch(secondSubtitle);

    final desc = _text(header['description']).isNotEmpty
        ? _text(header['description'])
        : _text(_asMap(_asMap(header['description'])['musicDescriptionShelfRenderer'])['description']);

    final subscribers = _text(_asMap(_asMap(header['subscriptionButton'])['subscribeButtonRenderer'])['subscriberCountText']);
    final author = _asMap(_asMap(_asMap(_asMap(header['facepile'])['avatarStackViewModel'])['rendererContext'])['accessibilityContext'])['label']?.toString();

    return _ParsedHeader(
      title: _text(header['title']),
      subtitle: subtitle,
      type: subtitle.split('•').first.trim().isNotEmpty
          ? subtitle.split('•').first.trim()
          : 'Artist',
      year: _yearOf(subtitle),
      trackCount: trackMatch != null
          ? int.tryParse(trackMatch.group(1)!.replaceAll(',', ''))
          : null,
      duration: durationMatch?.group(0)?.trim(),
      description: desc,
      subscribers: subscribers.isNotEmpty ? subscribers : null,
      author: (author != null && author.isNotEmpty) ? author : null,
      artists: _artistsOf(_asList(_asMap(header['straplineTextOne'])['runs'])),
      thumbnails: _thumbs(header),
    );
  }

  List<MusicSection> _parseSections(
    Map<String, dynamic> data, {
    String fallbackTitle = '',
  }) {
    final sections = <MusicSection>[];
    for (final list in _sectionLists(data)) {
      for (final rawSec in _asList(list['contents'])) {
        final secMap = _asMap(rawSec);
        if (secMap.isEmpty) continue;
        final key = secMap.keys.first;
        final value = _asMap(secMap[key]);
        if (key == 'musicCarouselShelfRenderer') {
          final items = _asList(value['contents'])
              .map(_parseItem)
              .whereType<MusicItem>()
              .where((i) => i.id.isNotEmpty)
              .toList();
          if (items.isEmpty) continue;
          final title = _text(_asMap(_asMap(value['header'])['musicCarouselShelfBasicHeaderRenderer'])['title']);
          sections.add(MusicSection(title: title, items: items));
        } else if (key == 'musicShelfRenderer' || key == 'musicPlaylistShelfRenderer') {
          final items = _asList(value['contents'])
              .map(_parseItem)
              .whereType<MusicItem>()
              .where((i) => i.id.isNotEmpty)
              .toList();
          if (items.isEmpty) continue;
          final title = _text(_asMap(_asMap(value['header'])['musicShelfBasicHeaderRenderer'])['title']);
          sections.add(MusicSection(
            title: title.isNotEmpty ? title : fallbackTitle,
            items: items,
            continuation: _continuation(value),
          ));
        } else if (key == 'gridRenderer' || key == 'itemSectionRenderer') {
          final rawItems = _asList(value['contents']).isNotEmpty
              ? _asList(value['contents'])
              : _asList(value['items']);
          final items = rawItems
              .map(_parseItem)
              .whereType<MusicItem>()
              .where((i) => i.id.isNotEmpty)
              .toList();
          if (items.isEmpty) continue;
          sections.add(MusicSection(title: fallbackTitle, items: items));
        }
      }
    }
    return sections;
  }

  SearchResponseModel _parseSearchResults(Map<String, dynamic> data) {
    MusicItem? topResult;
    String? token;
    final results = <MusicItem>[];

    for (final list in _sectionLists(data)) {
      for (final rawSec in _asList(list['contents'])) {
        final secMap = _asMap(rawSec);
        if (secMap.isEmpty) continue;
        final key = secMap.keys.first;
        final value = _asMap(secMap[key]);
        if (key == 'musicCardShelfRenderer') {
          final card = _parseCardShelf(value);
          if (card != null && card.id.isNotEmpty) {
            topResult = card;
          }
          // Also collect any sub-items inside the top card shelf if results end up sparse
          for (final subRaw in _asList(value['contents'])) {
            final subItem = _parseItem(subRaw);
            if (subItem != null && subItem.id.isNotEmpty) {
              results.add(subItem);
            }
          }
        } else if (key == 'musicShelfRenderer' || key == 'musicPlaylistShelfRenderer') {
          for (final rawItem in _asList(value['contents'])) {
            final parsed = _parseItem(rawItem);
            if (parsed != null && parsed.id.isNotEmpty) {
              results.add(parsed);
            }
          }
          token ??= _continuation(value);
        } else if (key == 'itemSectionRenderer') {
          for (final rawItem in _asList(value['contents'])) {
            final parsed = _parseItem(rawItem);
            if (parsed != null && parsed.id.isNotEmpty) {
              results.add(parsed);
            }
          }
        }
      }
    }

    // Deduplicate while keeping order
    final seen = <String>{};
    final deduped = <MusicItem>[];
    for (final r in results) {
      if (topResult != null && r.id == topResult.id) continue;
      if (seen.add(r.id)) deduped.add(r);
    }

    return SearchResponseModel(
      topResult: topResult,
      results: deduped,
      continuation: token,
    );
  }

  ({List<MusicItem> items, String? continuation})? _parseContinuation(Map<String, dynamic> data) {
    final contContents = _asMap(data['continuationContents']);
    final shelf = _asMap(contContents['musicPlaylistShelfContinuation']).isNotEmpty
        ? _asMap(contContents['musicPlaylistShelfContinuation'])
        : _asMap(contContents['musicShelfContinuation']);
    if (shelf.isNotEmpty) {
      final items = _asList(shelf['contents'])
          .map(_parseItem)
          .whereType<MusicItem>()
          .where((i) => i.id.isNotEmpty)
          .toList();
      return (items: items, continuation: _continuation(shelf));
    }
    final actions = _asList(data['onResponseReceivedActions']);
    for (final action in actions) {
      final append = _asMap(_asMap(action)['appendContinuationItemsAction']);
      if (append.isNotEmpty) {
        final rawItems = _asList(append['continuationItems']);
        final items = rawItems
            .map(_parseItem)
            .whereType<MusicItem>()
            .where((i) => i.id.isNotEmpty)
            .toList();
        return (items: items, continuation: _continuation({'contents': rawItems}));
      }
    }
    return null;
  }

  MusicItem? _parseItem(dynamic renderer) {
    final map = _asMap(renderer);
    if (map.isEmpty) return null;
    if (map.containsKey('musicResponsiveListItemRenderer')) {
      return _parseResponsiveItem(_asMap(map['musicResponsiveListItemRenderer']));
    }
    if (map.containsKey('musicTwoRowItemRenderer')) {
      return _parseTwoRowItem(_asMap(map['musicTwoRowItemRenderer']));
    }
    if (map.containsKey('musicCardShelfRenderer')) {
      return _parseCardShelf(_asMap(map['musicCardShelfRenderer']));
    }
    if (map.containsKey('playlistPanelVideoWrapperRenderer')) {
      final primary = _asMap(
        _asMap(map['playlistPanelVideoWrapperRenderer'])['primaryRenderer'],
      );
      if (primary.containsKey('playlistPanelVideoRenderer')) {
        return _parsePlaylistPanelItem(
          _asMap(primary['playlistPanelVideoRenderer']),
        );
      }
    }
    if (map.containsKey('playlistPanelVideoRenderer')) {
      return _parsePlaylistPanelItem(_asMap(map['playlistPanelVideoRenderer']));
    }
    return null;
  }

  MusicItem _parseResponsiveItem(Map<String, dynamic> item) {
    final colMaps = _asList(item['flexColumns'])
        .map((c) => _asMap(_asMap(_asMap(c)['musicResponsiveListItemFlexColumnRenderer'])['text']))
        .toList();
    final flex = colMaps.map(_text).toList();
    final fixed = _asList(item['fixedColumns']).map((c) {
      final cm = _asMap(c);
      final col = _asMap(
        cm['musicResponsiveListItemFixedColumnRenderer'] ??
            cm['musicResponsiveListItemFlexColumnRenderer'],
      );
      return _text(col['text']);
    }).toList();
    final runs = colMaps.expand((c) => _asList(c['runs'])).toList();

    final play = _asMap(_asMap(_asMap(_asMap(item['overlay'])['musicItemThumbnailOverlayRenderer'])['content'])['musicPlayButtonRenderer'])['playNavigationEndpoint'];
    final playMap = _asMap(play);

    var watch = _asMap(playMap['watchEndpoint']);
    if (watch.isEmpty) watch = _asMap(_asMap(item['navigationEndpoint'])['watchEndpoint']);
    if (watch.isEmpty) {
      for (final r in runs) {
        final w = _asMap(_asMap(_asMap(r)['navigationEndpoint'])['watchEndpoint']);
        if (w.isNotEmpty) {
          watch = w;
          break;
        }
      }
    }

    var browse = _asMap(_asMap(item['navigationEndpoint'])['browseEndpoint']);
    if (browse.isEmpty) {
      for (final r in runs) {
        final b = _asMap(_asMap(_asMap(r)['navigationEndpoint'])['browseEndpoint']);
        if (b.isNotEmpty) {
          browse = b;
          break;
        }
      }
    }

    final subtitle = flex.length > 1 ? flex[1] : '';
    final duration = _durationOf([...flex, ...fixed]);
    final playlistId = (_asMap(playMap['watchPlaylistEndpoint'])['playlistId'] ??
            watch['playlistId'] ??
            '')
        .toString()
        .trim();
    final videoId = (watch['videoId'] ?? '').toString().trim();
    final browseId = (browse['browseId'] ?? '').toString().trim();
    final resolvedId = videoId.isNotEmpty
        ? videoId
        : (browseId.isNotEmpty ? browseId : playlistId);

    return MusicItem(
      id: resolvedId,
      title: flex.isNotEmpty ? flex.first : '',
      type: _detectType(
        pageType: _pageTypeOf(browse),
        videoType: _videoTypeOf(watch),
        subtitle: subtitle,
      ),
      artists: _artistsOf(runs),
      album: _albumOf(runs),
      duration: duration.text,
      durationSeconds: duration.seconds,
      explicit: _hasExplicitBadge(item['badges']),
      subtitle: subtitle,
      thumbnails: _thumbs(item),
    );
  }

  MusicItem _parseTwoRowItem(Map<String, dynamic> item) {
    var nav = _asMap(item['navigationEndpoint']);
    if (nav.isEmpty) {
      for (final r in _asList(_asMap(item['title'])['runs'])) {
        final n = _asMap(_asMap(r)['navigationEndpoint']);
        if (n.isNotEmpty) {
          nav = n;
          break;
        }
      }
    }
    final browse = _asMap(nav['browseEndpoint']);
    var watch = _asMap(nav['watchEndpoint']);
    if (watch.isEmpty) {
      final playEp = _asMap(
        _asMap(
          _asMap(
            _asMap(
              _asMap(item['thumbnailOverlay'])['musicItemThumbnailOverlayRenderer'],
            )['content'],
          )['musicPlayButtonRenderer'],
        )['playNavigationEndpoint'],
      );
      watch = _asMap(playEp['watchEndpoint']);
    }
    final subtitle = _text(item['subtitle']);
    final runs = _asList(_asMap(item['subtitle'])['runs']);
    final duration = _durationOf([subtitle]);
    final videoId = (watch['videoId'] ?? '').toString().trim();
    final browseId = (browse['browseId'] ?? '').toString().trim();
    final playlistId = (_asMap(nav['watchPlaylistEndpoint'])['playlistId'] ?? '').toString().trim();

    return MusicItem(
      id: videoId.isNotEmpty ? videoId : (browseId.isNotEmpty ? browseId : playlistId),
      title: _text(item['title']),
      type: _detectType(
        pageType: _pageTypeOf(browse),
        videoType: _videoTypeOf(watch),
        subtitle: subtitle,
      ),
      artists: _artistsOf(runs),
      album: _albumOf(runs),
      duration: duration.text,
      durationSeconds: duration.seconds,
      explicit: _hasExplicitBadge(item['badges']),
      subtitle: subtitle,
      thumbnails: _thumbs(item),
    );
  }

  MusicItem? _parseCardShelf(Map<String, dynamic> item) {
    var nav = _asMap(item['onTap']);
    if (nav.isEmpty) {
      for (final r in _asList(_asMap(item['title'])['runs'])) {
        final n = _asMap(_asMap(r)['navigationEndpoint']);
        if (n.isNotEmpty) {
          nav = n;
          break;
        }
      }
    }
    final browse = _asMap(nav['browseEndpoint']);
    final watch = _asMap(nav['watchEndpoint']);
    final subtitle = _text(item['subtitle']);
    final videoId = (watch['videoId'] ?? '').toString().trim();
    final browseId = (browse['browseId'] ?? '').toString().trim();
    final id = videoId.isNotEmpty ? videoId : browseId;
    if (id.isEmpty) return null;

    return MusicItem(
      id: id,
      title: _text(item['title']),
      type: _detectType(
        pageType: _pageTypeOf(browse),
        videoType: _videoTypeOf(watch),
        subtitle: subtitle,
      ),
      artists: _artistsOf(_asList(_asMap(item['subtitle'])['runs'])),
      subtitle: subtitle,
      thumbnails: _thumbs(item),
    );
  }

  MusicItem _parsePlaylistPanelItem(Map<String, dynamic> item) {
    final subtitle = _text(item['longBylineText']);
    final duration = _durationOf([_text(item['lengthText'])]);
    final watch = _asMap(_asMap(item['navigationEndpoint'])['watchEndpoint']);
    final runs = _asList(_asMap(item['longBylineText'])['runs']);
    final videoId = (item['videoId'] ?? watch['videoId'] ?? '').toString().trim();
    final rawThumbs = _asList(_asMap(item['thumbnail'])['thumbnails'])
        .map((t) {
          final m = _asMap(t);
          return MusicThumbnail(
            url: (m['url'] ?? '').toString(),
            width: (m['width'] as num?)?.toInt(),
            height: (m['height'] as num?)?.toInt(),
          );
        })
        .where((t) => t.url.isNotEmpty)
        .toList();

    return MusicItem(
      id: videoId,
      title: _text(item['title']),
      type: _detectType(
        pageType: null,
        videoType: _videoTypeOf(watch),
        subtitle: subtitle,
      ),
      artists: _artistsOf(runs),
      album: _albumOf(runs),
      duration: duration.text,
      durationSeconds: duration.seconds,
      explicit: _hasExplicitBadge(item['badges']),
      subtitle: subtitle,
      thumbnails: rawThumbs,
    );
  }

  // ---------------------------------------------------------------------------
  // Small Helpers + Pure-Dart SHA-1 (zero external package dependency)
  // ---------------------------------------------------------------------------

  static Map<String, dynamic> _asMap(dynamic v) {
    if (v is Map<String, dynamic>) return v;
    if (v is Map) return Map<String, dynamic>.from(v);
    if (v is String) {
      final trimmed = v.trim();
      if (trimmed.startsWith('{')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
    }
    return const {};
  }

  static List<dynamic> _asList(dynamic v) {
    if (v is List) return v;
    return const [];
  }

  static String _text(dynamic value) {
    final map = _asMap(value);
    if (map.isEmpty) return '';
    final runs = map['runs'];
    if (runs is List && runs.isNotEmpty) {
      return runs.map((r) => (_asMap(r)['text'] ?? '').toString()).join('');
    }
    return (map['simpleText'] ?? '').toString();
  }

  static String? _pageTypeOf(Map<String, dynamic> browse) {
    final configs = _asMap(browse['browseEndpointContextSupportedConfigs']);
    final musicCfg = _asMap(configs['browseEndpointContextMusicConfig']);
    final pt = musicCfg['pageType']?.toString().trim();
    return (pt == null || pt.isEmpty) ? null : pt;
  }

  static String? _videoTypeOf(Map<String, dynamic> watch) {
    final configs = _asMap(watch['watchEndpointMusicSupportedConfigs']);
    final musicCfg = _asMap(configs['watchEndpointMusicConfig']);
    final vt = musicCfg['musicVideoType']?.toString().trim();
    return (vt == null || vt.isEmpty) ? null : vt;
  }

  static String? _tabPageType(dynamic tab) {
    final browse = _asMap(_asMap(_asMap(_asMap(tab)['tabRenderer'])['endpoint'])['browseEndpoint']);
    return _pageTypeOf(browse);
  }

  static List<dynamic> _extractWatchTabs(Map<String, dynamic> next) {
    final single = _asMap(_asMap(next['contents'])['singleColumnMusicWatchNextResultsRenderer']);
    final tabbed = _asMap(single['tabbedRenderer']);
    final watchNext = _asMap(tabbed['watchNextTabbedResultsRenderer']);
    return _asList(watchNext['tabs']);
  }

  List<MusicItem> _extractQueueFromTabs(List<dynamic> tabs) {
    for (final tab in tabs) {
      final queueRenderer = _asMap(_asMap(_asMap(_asMap(tab)['tabRenderer'])['content'])['musicQueueRenderer']);
      if (queueRenderer.isNotEmpty) {
        final panel = _asMap(_asMap(queueRenderer['content'])['playlistPanelRenderer']);
        return _asList(panel['contents'])
            .map(_parseItem)
            .whereType<MusicItem>()
            .where((i) => i.id.isNotEmpty)
            .toList();
      }
    }
    return const [];
  }

  static List<MusicThumbnail> _thumbs(Map<String, dynamic> renderer) {
    final thumb = _asMap(renderer['thumbnail']);
    final thumbRend = _asMap(renderer['thumbnailRenderer']);
    final list = _asList(_asMap(_asMap(thumb['musicThumbnailRenderer'])['thumbnail'])['thumbnails']).isNotEmpty
        ? _asList(_asMap(_asMap(thumb['musicThumbnailRenderer'])['thumbnail'])['thumbnails'])
        : _asList(_asMap(_asMap(thumb['croppedSquareThumbnailRenderer'])['thumbnail'])['thumbnails']).isNotEmpty
            ? _asList(_asMap(_asMap(thumb['croppedSquareThumbnailRenderer'])['thumbnail'])['thumbnails'])
            : _asList(thumb['thumbnails']).isNotEmpty
                ? _asList(thumb['thumbnails'])
                : _asList(_asMap(_asMap(thumbRend['musicThumbnailRenderer'])['thumbnail'])['thumbnails']);
    return list
        .map((t) {
          final m = _asMap(t);
          return MusicThumbnail(
            url: (m['url'] ?? '').toString(),
            width: (m['width'] as num?)?.toInt(),
            height: (m['height'] as num?)?.toInt(),
          );
        })
        .where((t) => t.url.isNotEmpty)
        .toList();
  }

  static String? _continuation(Map<String, dynamic> value) {
    final conts = _asList(value['continuations']);
    if (conts.isNotEmpty) {
      final first = _asMap(conts.first);
      final token = (_asMap(first['nextContinuationData'])['continuation'] ??
              _asMap(first['nextRadioContinuationData'])['continuation'])
          ?.toString()
          .trim();
      if (token != null && token.isNotEmpty) return token;
    }
    final items = _asList(value['contents']).isNotEmpty
        ? _asList(value['contents'])
        : _asList(value['items']);
    if (items.isNotEmpty) {
      final last = _asMap(items.last);
      final token = _asMap(_asMap(_asMap(last['continuationItemRenderer'])['continuationEndpoint'])['continuationCommand'])['token']
          ?.toString()
          .trim();
      if (token != null && token.isNotEmpty) return token;
    }
    return null;
  }

  static int? _yearOf(String? value) {
    if (value == null || value.isEmpty) return null;
    final m = RegExp(r'\b(19|20)\d{2}\b').firstMatch(value);
    return m != null ? int.tryParse(m.group(0)!) : null;
  }

  static List<MusicRef> _artistsOf(List<dynamic> runs) {
    final seen = <String>{};
    final out = <MusicRef>[];
    for (final raw in runs) {
      final run = _asMap(raw);
      final browse = _asMap(_asMap(run['navigationEndpoint'])['browseEndpoint']);
      final name = (run['text'] ?? '').toString().trim();
      final browseId = (browse['browseId'] ?? '').toString().trim();
      if (_pageTypeOf(browse) == 'MUSIC_PAGE_TYPE_ARTIST' &&
          name.isNotEmpty &&
          browseId.isNotEmpty &&
          seen.add(browseId)) {
        out.add(MusicRef(name: name, id: browseId));
      }
    }
    return out;
  }

  static MusicRef? _albumOf(List<dynamic> runs) {
    for (final raw in runs) {
      final run = _asMap(raw);
      final browse = _asMap(_asMap(run['navigationEndpoint'])['browseEndpoint']);
      if (_pageTypeOf(browse) == 'MUSIC_PAGE_TYPE_ALBUM') {
        final name = (run['text'] ?? '').toString().trim();
        final id = (browse['browseId'] ?? '').toString().trim();
        if (name.isNotEmpty) {
          return MusicRef(name: name, id: id.isEmpty ? null : id);
        }
      }
    }
    return null;
  }

  static ({String? text, int? seconds}) _durationOf(List<String> values) {
    for (final v in values) {
      final m = RegExp(r'\b(\d{1,2}):(\d{2})\b').firstMatch(v);
      if (m != null) {
        final minPart = int.tryParse(m.group(1)!) ?? 0;
        final secPart = int.tryParse(m.group(2)!) ?? 0;
        return (text: m.group(0), seconds: minPart * 60 + secPart);
      }
    }
    return (text: null, seconds: null);
  }

  static bool _hasExplicitBadge(dynamic badges) {
    for (final b in _asList(badges)) {
      final iconType = _asMap(_asMap(_asMap(b)['musicInlineBadgeRenderer'])['icon'])['iconType']?.toString();
      if (iconType == 'MUSIC_EXPLICIT_BADGE') return true;
    }
    return false;
  }

  static String _detectType({
    required String? pageType,
    required String? videoType,
    required String subtitle,
  }) {
    if (videoType == 'MUSIC_VIDEO_TYPE_ATV') return 'song';
    if (videoType == 'MUSIC_VIDEO_TYPE_OMV' || videoType == 'MUSIC_VIDEO_TYPE_UGC') {
      return 'video';
    }
    final label = subtitle.split('•').first.trim().toLowerCase();
    if (pageType == 'MUSIC_PAGE_TYPE_ALBUM') {
      if (label == 'single' || label == 'singel') return 'single';
      if (label == 'ep') return 'ep';
      return 'album';
    }
    switch (pageType) {
      case 'MUSIC_PAGE_TYPE_ARTIST':
        return 'artist';
      case 'MUSIC_PAGE_TYPE_PLAYLIST':
        return 'playlist';
      case 'MUSIC_PAGE_TYPE_USER_CHANNEL':
        return 'profile';
      case 'MUSIC_PAGE_TYPE_PODCAST':
        return 'podcast';
      case 'MUSIC_PAGE_TYPE_NON_MUSIC_AUDIO_TRACK_PAGE':
        return 'episode';
    }
    if (label == 'lagu') return 'song';
    if (label == 'singel') return 'single';
    if (label == 'artis') return 'artist';
    if (label == 'daftar putar') return 'playlist';
    const known = {
      'song',
      'video',
      'album',
      'single',
      'ep',
      'playlist',
      'artist',
      'profile',
      'podcast',
      'episode',
    };
    return known.contains(label) ? label : 'song';
  }

  static String? _extractVideoId(String input) {
    final trimmed = input.trim();
    if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(trimmed)) return trimmed;
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      final v = uri.queryParameters['v'];
      if (v != null && RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(v)) return v;
      if (uri.pathSegments.isNotEmpty) {
        final last = uri.pathSegments.last;
        if (RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(last)) return last;
      }
    }
    return null;
  }

  static String _sha1Hex(String input) {
    final bytes = utf8.encode(input);
    final bitLen = bytes.length * 8;
    final padLen = ((56 - (bytes.length + 1) % 64) + 64) % 64;
    final totalLen = bytes.length + 1 + padLen + 8;
    final data = Uint8List(totalLen);
    data.setRange(0, bytes.length, bytes);
    data[bytes.length] = 0x80;

    final bd = ByteData.sublistView(data);
    bd.setUint32(totalLen - 8, (bitLen >> 32) & 0xffffffff, Endian.big);
    bd.setUint32(totalLen - 4, bitLen & 0xffffffff, Endian.big);

    var h0 = 0x67452301;
    var h1 = 0xEFCDAB89;
    var h2 = 0x98BADCFE;
    var h3 = 0x10325476;
    var h4 = 0xC3D2E1F0;

    final w = Uint32List(80);
    int rotl(int x, int n) => ((x << n) | ((x & 0xffffffff) >> (32 - n))) & 0xffffffff;

    for (var offset = 0; offset < totalLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 80; i++) {
        w[i] = rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;

      for (var i = 0; i < 80; i++) {
        int f;
        int k;
        if (i < 20) {
          f = (b & c) | ((~b) & d);
          k = 0x5A827999;
        } else if (i < 40) {
          f = b ^ c ^ d;
          k = 0x6ED9EBA1;
        } else if (i < 60) {
          f = (b & c) | (b & d) | (c & d);
          k = 0x8F1BBCDC;
        } else {
          f = b ^ c ^ d;
          k = 0xCA62C1D6;
        }
        final temp = (rotl(a, 5) + f + e + k + w[i]) & 0xffffffff;
        e = d;
        d = c;
        c = rotl(b, 30);
        b = a;
        a = temp;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
    }

    String hex8(int v) => (v & 0xffffffff).toRadixString(16).padLeft(8, '0');
    return '${hex8(h0)}${hex8(h1)}${hex8(h2)}${hex8(h3)}${hex8(h4)}';
  }
}

class _ParsedHeader {
  final String title;
  final String subtitle;
  final String type;
  final int? year;
  final int? trackCount;
  final String? duration;
  final String description;
  final String? subscribers;
  final String? author;
  final List<MusicRef> artists;
  final List<MusicThumbnail> thumbnails;

  const _ParsedHeader({
    required this.title,
    required this.subtitle,
    required this.type,
    this.year,
    this.trackCount,
    this.duration,
    required this.description,
    this.subscribers,
    this.author,
    required this.artists,
    required this.thumbnails,
  });
}
