import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config/app_config.dart';
import '../models/music_models.dart';
import 'archys_network_client.dart';
import 'direct_lyrics_service.dart';
import 'external_import_service.dart';
import 'innertube_service.dart';

class MusicApiClient {
  final String baseUrl;
  final String apiKey;
  final String lyricsSourceName;
  late final Dio _dio;
  late final InnerTubeService innerTube;
  late final DirectLyricsService lyricsService;
  late final ExternalImportService externalImport;

  MusicApiClient({
    required String baseUrl,
    this.apiKey = '',
    SharedPreferences? prefs,
    String hl = 'en',
    String gl = 'ID',
    this.lyricsSourceName = 'Auto Terbaik',
  }) : baseUrl = AppConfig.sanitizeCompiledUrl(baseUrl) {
    _dio = Dio(
      BaseOptions(
        baseUrl: this.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 25),
        headers: {
          'Accept': 'application/json',
          'User-Agent': ArchysNetworkClient.userAgent,
          if (apiKey.trim().isNotEmpty) 'X-API-Key': apiKey.trim(),
        },
      ),
    );
    ArchysNetworkClient.configureDio(
      _dio,
      connectTimeout: const Duration(seconds: 15),
    );
    innerTube = InnerTubeService(prefs: prefs, hl: hl, gl: gl);
    lyricsService = DirectLyricsService(innerTube: innerTube);
    externalImport = ExternalImportService();
  }

  Map<String, String> get authHeaders => {
        if (apiKey.trim().isNotEmpty) 'X-API-Key': apiKey.trim(),
      };

  String buildGoogleLoginUrl() {
    return '$baseUrl/api/auth/google/start?platform=flutter';
  }

  // ---------------------------------------------------------------------------
  // Direct Serverless InnerTube Music Operations (Metrolist Architecture)
  // ---------------------------------------------------------------------------

  Future<List<MusicSection>> getHome() => innerTube.getHome();

  Future<List<MusicMood>> getMoods() => innerTube.getMoods();

  Future<List<MusicSection>> getMoodPlaylists(String browseId, String params) =>
      innerTube.getMoodPlaylists(browseId, params);

  Future<List<MusicSection>> getExplore() => innerTube.getExplore();

  Future<List<MusicSection>> getCharts() => innerTube.getCharts();

  Future<List<String>> getSuggestions(String query) =>
      innerTube.getSuggestions(query);

  Future<SearchResponseModel> search(
    String query, {
    String filter = 'all',
    String? continuation,
  }) =>
      innerTube.search(query, filter: filter, continuation: continuation);

  Future<MusicArtistDetail> getArtist(String id) => innerTube.getArtist(id);

  Future<MusicAlbumDetail> getAlbum(String id, {String? continuation}) =>
      innerTube.getAlbum(id, continuation: continuation);

  Future<MusicPlaylistDetail> getPlaylist(String id, {String? continuation}) =>
      innerTube.getPlaylist(id, continuation: continuation);

  Future<MusicSongDetail> getSongDetail(String id) => innerTube.getSongDetail(id);

  Future<List<MusicItem>> getRadioQueue(String id) => innerTube.getRadioQueue(id);

  Future<List<MusicItem>> getYtmLikedSongs() => innerTube.getYtmLikedSongs();

  Future<LyricsResult> getLyrics(
    String id, {
    String? title,
    String? artist,
    int? durationSeconds,
  }) =>
      lyricsService.getLyrics(
        id,
        title: title,
        artist: artist,
        durationSeconds: durationSeconds,
        sourcePreference: lyricsSourceName,
      );

  Future<List<({String? romanized, String? translated})>> getLyricsAssist({
    required List<String> lines,
    required String targetLang,
    required bool romanize,
    required bool translate,
  }) =>
      lyricsService.getLyricsAssist(
        lines: lines,
        targetLang: targetLang,
        romanize: romanize,
        translate: translate,
      );

  Future<ResolvedMediaStream> resolveAudioStream(
    String trackId, {
    AudioQuality quality = AudioQuality.hires,
    bool forceRefresh = false,
  }) =>
      innerTube.resolveAudioStream(
        trackId,
        quality: quality,
        forceRefresh: forceRefresh,
      );

  Future<ResolvedMediaStream?> resolveVideoStream(
    String trackId, {
    String quality = 'medium',
    bool forceRefresh = false,
    bool forWebView = true,
  }) =>
      innerTube.resolveVideoStream(
        trackId,
        quality: quality,
        forceRefresh: forceRefresh,
        forWebView: forWebView,
      );

  Future<List<MusicItem>> searchMusicVideos(String title, String artist) =>
      innerTube.searchMusicVideos(title, artist);

  Future<MatchedMusicVideo> resolveMatchingMusicVideo(MusicItem track) =>
      innerTube.resolveMatchingMusicVideo(track);

  Future<String> downloadTrackOffline(
    MusicItem track, {
    required AudioQuality quality,
    void Function(int received, int total)? onProgress,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/offline_audio');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final resolved = await resolveAudioStream(track.id, quality: quality);
    final safeId = track.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final filePath = '${folder.path}/$safeId.${resolved.extension}';
    final dlDio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(minutes: 5),
      ),
    );
    try {
      await dlDio.download(
        resolved.url,
        filePath,
        onReceiveProgress: onProgress,
        options: Options(headers: resolved.headers),
      );
      return filePath;
    } catch (err) {
      // Retry once with fresh stream URL in case CDN URL expired mid-download
      try {
        final refreshed = await resolveAudioStream(
          track.id,
          quality: quality,
          forceRefresh: true,
        );
        await dlDio.download(
          refreshed.url,
          filePath,
          onReceiveProgress: onProgress,
          options: Options(headers: refreshed.headers),
        );
        return filePath;
      } catch (retryErr) {
        throw _toApiError(retryErr);
      }
    }
  }

  Future<Map<String, dynamic>> importExternalPlaylist(String url) =>
      externalImport.resolveExternalPlaylist(url);

  Future<bool> checkDirectInnerTubeHealth() async {
    try {
      final sections = await innerTube.getExplore();
      return sections.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static bool isSongCacheFile(String path) {
    final lower = path.toLowerCase();
    if (lower.contains('offline_audio') || lower.contains('flutter_assets')) {
      return false;
    }
    return lower.contains('just_audio') ||
        lower.contains('exoplayer') ||
        lower.endsWith('.exo') ||
        lower.endsWith('.m4a') ||
        lower.endsWith('.mp3') ||
        lower.endsWith('.opus') ||
        lower.endsWith('.webm') ||
        lower.endsWith('.flac') ||
        lower.endsWith('.wav');
  }

  static bool isImageCacheFile(String path) {
    final lower = path.toLowerCase();
    if (lower.contains('offline_audio') || lower.contains('flutter_assets')) {
      return false;
    }
    return lower.contains('cachedimage') ||
        lower.contains('image_cache') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
  }

  static Future<void> pruneTempCaches({
    required bool songCacheEnabled,
    required int songCacheLimitMb,
    required int imageCacheLimitMb,
  }) async {
    try {
      final tmpDir = await getTemporaryDirectory();
      final supDir = await getApplicationSupportDirectory();
      final songEntries = <({File file, int size, DateTime modified})>[];
      final imgEntries = <({File file, int size, DateTime modified})>[];
      var totalSongBytes = 0;
      var totalImgBytes = 0;

      for (final root in [tmpDir, supDir]) {
        if (!await root.exists()) continue;
        await for (final entity in root.list(recursive: true, followLinks: false)) {
          if (entity is! File) continue;
          final path = entity.path;
          if (isSongCacheFile(path)) {
            if (!songCacheEnabled) {
              try {
                await entity.delete();
              } catch (_) {}
              continue;
            }
            try {
              final stat = await entity.stat();
              totalSongBytes += stat.size;
              songEntries.add((file: entity, size: stat.size, modified: stat.modified));
            } catch (_) {}
          } else if (isImageCacheFile(path)) {
            try {
              final stat = await entity.stat();
              totalImgBytes += stat.size;
              imgEntries.add((file: entity, size: stat.size, modified: stat.modified));
            } catch (_) {}
          }
        }
      }

      final songLimitBytes = songCacheLimitMb.clamp(64, 8192) * 1024 * 1024;
      if (songCacheEnabled && totalSongBytes > songLimitBytes) {
        songEntries.sort((a, b) => a.modified.compareTo(b.modified));
        for (final entry in songEntries) {
          if (totalSongBytes <= songLimitBytes) break;
          try {
            await entry.file.delete();
            totalSongBytes -= entry.size;
          } catch (_) {}
        }
      }

      final imgLimitBytes = imageCacheLimitMb.clamp(64, 2048) * 1024 * 1024;
      if (totalImgBytes > imgLimitBytes) {
        imgEntries.sort((a, b) => a.modified.compareTo(b.modified));
        for (final entry in imgEntries) {
          if (totalImgBytes <= imgLimitBytes) break;
          try {
            await entry.file.delete();
            totalImgBytes -= entry.size;
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Optional Server Endpoints (Listen Together, Cloud Sync, Admin Node)
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      final trimmed = data.trim();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {}
      }
      if (trimmed.startsWith('<!DOCTYPE') || trimmed.startsWith('<html')) {
        throw const MusicApiException('Server returned an unexpected HTML page instead of JSON.');
      }
    }
    return <String, dynamic>{};
  }

  MusicApiException _toApiError(Object err) {
    if (err is MusicApiException) return err;
    if (err is DioException) {
      final status = err.response?.statusCode;
      final raw = err.response?.data;
      if (raw is Map) {
        final msg = (raw['error'] ?? raw['message'] ?? '').toString().trim();
        if (msg.isNotEmpty) {
          if (status == 401 && msg.toLowerCase() == 'unauthorized') {
            return const MusicApiException(
              'Akses server ditolak (HTTP 401). Periksa autentikasi atau coba masuk ulang.',
              statusCode: 401,
            );
          }
          return MusicApiException(msg, statusCode: status);
        }
      } else if (raw is String) {
        final trimmed = raw.trim();
        if (trimmed.startsWith('{')) {
          try {
            final parsed = jsonDecode(trimmed);
            if (parsed is Map && (parsed['error'] != null || parsed['message'] != null)) {
              return MusicApiException(
                (parsed['error'] ?? parsed['message']).toString(),
                statusCode: status,
              );
            }
          } catch (_) {}
        }
        if (status != null) {
          if (status == 502 ||
              status == 503 ||
              status == 504 ||
              (status >= 520 && status <= 530)) {
            return MusicApiException(
              'Server backend Archys sedang offline atau restart sementara (HTTP $status). Pastikan server Node di VPS aktif.',
              statusCode: status,
            );
          }
          return MusicApiException('Server merespons dengan status HTTP $status', statusCode: status);
        }
      }
      if (status == 401) {
        return const MusicApiException(
          'Sesi server tidak valid atau akses ditolak (HTTP 401).',
          statusCode: 401,
        );
      }
      if (status == 403) {
        return const MusicApiException(
          'Akses diblokir sementara oleh server atau firewall (HTTP 403).',
          statusCode: 403,
        );
      }
      if (status == 429) {
        return const MusicApiException(
          'Terlalu banyak permintaan. Tunggu beberapa detik lalu coba lagi.',
          statusCode: 429,
        );
      }
      if (err.type == DioExceptionType.connectionTimeout ||
          err.type == DioExceptionType.sendTimeout ||
          err.type == DioExceptionType.receiveTimeout) {
        return const MusicApiException(
          'Koneksi timeout. Periksa jaringan internet atau server Dengar Bersama.',
        );
      }
      final underlying = err.error?.toString() ?? '';
      if (err.type == DioExceptionType.connectionError ||
          err.error is SocketException ||
          underlying.contains('SocketException') ||
          underlying.contains('HandshakeException')) {
        final lower = underlying.toLowerCase();
        if (lower.contains('handshake') || lower.contains('certificate')) {
          return const MusicApiException(
            'Gagal terhubung ke server Archys (koneksi TLS terganggu jaringan/ISP). Ketuk Diagnostik atau coba jaringan lain.',
          );
        }
        if (lower.contains('failed host lookup') ||
            lower.contains('no address associated')) {
          return const MusicApiException(
            'Gagal terhubung ke server Archys (DNS gagal mengurai alamat). Ketuk Diagnostik atau aktifkan DNS Pribadi.',
          );
        }
        return const MusicApiException(
          'Gagal terhubung ke server Archys. Periksa koneksi internet atau coba lagi.',
        );
      }
      final fallbackMsg = (err.message ?? '').trim();
      return MusicApiException(
        fallbackMsg.isNotEmpty
            ? fallbackMsg
            : 'Permintaan jaringan gagal. Silakan coba lagi.',
        statusCode: status,
      );
    }
    return MusicApiException(err.toString());
  }

  bool _isTransientNetworkError(Object err) {
    if (err is! DioException) return false;
    final underlying = err.error?.toString() ?? '';
    return err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.error is SocketException ||
        err.error is HttpException ||
        err.error is HandshakeException ||
        underlying.contains('SocketException') ||
        underlying.contains('HandshakeException');
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? headers,
    Dio? client,
  }) async {
    final target = client ?? _dio;
    final host = Uri.tryParse(baseUrl)?.host ?? '';
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final mergedHeaders = attempt == 0
            ? headers
            : <String, dynamic>{
                if (headers != null) ...headers,
                'Connection': 'close',
              };
        final res = await target.get<dynamic>(
          path,
          queryParameters: query,
          options: mergedHeaders != null ? Options(headers: mergedHeaders) : null,
        );
        final map = _asMap(res.data);
        if (map['success'] == false) {
          throw MusicApiException(
            (map['error'] ?? map['message'] ?? 'Request failed').toString(),
            statusCode: res.statusCode,
          );
        }
        return map;
      } catch (err) {
        if (attempt < 2 && _isTransientNetworkError(err)) {
          if (host.isNotEmpty) {
            ArchysNetworkClient.onConnectionFailure(host, err);
          }
          await Future.delayed(Duration(milliseconds: 180 * (attempt + 1)));
          continue;
        }
        throw _toApiError(err);
      }
    }
    throw const MusicApiException('Permintaan jaringan gagal. Silakan coba lagi.');
  }

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? headers,
    Dio? client,
  }) async {
    final target = client ?? _dio;
    final host = Uri.tryParse(baseUrl)?.host ?? '';
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final mergedHeaders = attempt == 0
            ? headers
            : <String, dynamic>{
                if (headers != null) ...headers,
                'Connection': 'close',
              };
        final res = await target.request<dynamic>(
          path,
          data: body,
          options: Options(method: method, headers: mergedHeaders),
        );
        final map = _asMap(res.data);
        if (map['success'] == false) {
          throw MusicApiException(
            (map['error'] ?? map['message'] ?? 'Request failed').toString(),
            statusCode: res.statusCode,
          );
        }
        return map;
      } catch (err) {
        if (attempt < 2 && _isTransientNetworkError(err)) {
          if (host.isNotEmpty) {
            ArchysNetworkClient.onConnectionFailure(host, err);
          }
          await Future.delayed(Duration(milliseconds: 180 * (attempt + 1)));
          continue;
        }
        throw _toApiError(err);
      }
    }
    throw const MusicApiException('Permintaan jaringan gagal. Silakan coba lagi.');
  }

  Map<String, String> _userHeaders([String? token]) {
    final t = token?.trim() ?? '';
    return {
      if (apiKey.trim().isNotEmpty) 'X-API-Key': apiKey.trim(),
      if (t.isNotEmpty && t != 'ytm-local-session') ...{
        'X-User-Token': t,
        'Authorization': 'Bearer $t',
      },
    };
  }

  Future<AuthStatus> getAuthStatus() async {
    final data = await _getJson('/api/auth/status');
    return AuthStatus.fromJson(data);
  }

  Future<({String token, AuthUser user})> createYtmSession({
    String? email,
    String? name,
    String? picture,
    String? accountKey,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/auth/ytm-session',
      body: {
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (picture != null && picture.trim().isNotEmpty) 'picture': picture.trim(),
        if (accountKey != null && accountKey.trim().isNotEmpty)
          'accountKey': accountKey.trim(),
      },
    );
    final token = (data['token'] ?? '').toString();
    final rawUser = data['user'];
    final user = rawUser is Map
        ? AuthUser.fromJson(Map<String, dynamic>.from(rawUser))
        : AuthUser.fromJson(data);
    return (token: token, user: user);
  }

  Future<AuthUser> getCurrentUser(String token) async {
    final data = await _getJson(
      '/api/auth/me',
      headers: _userHeaders(token),
    );
    final raw = data['user'];
    if (raw is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(raw));
    }
    return AuthUser.fromJson(data);
  }

  Future<({bool available, String normalized, String? reason})>
      checkUsernameAvailability(String candidate, {String? token}) async {
    final data = await _getJson(
      '/api/user/username-check',
      query: {'u': candidate.trim().toLowerCase()},
      headers: _userHeaders(token),
    );
    return (
      available: data['available'] == true,
      normalized: (data['normalized'] ?? candidate).toString().toLowerCase(),
      reason: data['reason']?.toString(),
    );
  }

  Future<AuthUser> updateUserProfile(
    String token, {
    String? name,
    String? username,
    String? picture,
    bool? showStatsInProfile,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (username != null) body['username'] = username;
    if (picture != null) body['picture'] = picture;
    if (showStatsInProfile != null) {
      body['showStatsInProfile'] = showStatsInProfile;
    }
    final data = await _sendJson(
      'PATCH',
      '/api/user/profile',
      body: body,
      headers: _userHeaders(token),
    );
    final raw = data['user'];
    if (raw is Map) {
      return AuthUser.fromJson(Map<String, dynamic>.from(raw));
    }
    return AuthUser.fromJson(data);
  }

  Future<void> deleteUserAccount(String token) async {
    await _sendJson(
      'DELETE',
      '/api/user/account',
      headers: _userHeaders(token),
    );
  }

  Future<PublicUserProfile> getPublicUserProfile(
    String identifier, {
    String? token,
  }) async {
    final encoded = Uri.encodeComponent(identifier.trim());
    final data = await _getJson(
      '/api/user/public/$encoded',
      headers: _userHeaders(token),
    );
    final raw = data['profile'];
    if (raw is Map) {
      return PublicUserProfile.fromJson(Map<String, dynamic>.from(raw));
    }
    return PublicUserProfile.fromJson(data);
  }

  Future<PcSyncPairInfo> createPcSyncPair(String token) async {
    final data = await _sendJson(
      'POST',
      '/api/sync/pc-pair',
      headers: _userHeaders(token),
    );
    return PcSyncPairInfo.fromJson(data);
  }

  Future<PcSyncPairInfo> getPcSyncPair(String code) async {
    final encoded = Uri.encodeComponent(code.trim().toUpperCase());
    final data = await _getJson('/api/sync/pc-pair/$encoded');
    return PcSyncPairInfo.fromJson(data);
  }

  Future<Map<String, dynamic>> claimPcSyncPair(String code) async {
    return _sendJson(
      'POST',
      '/api/sync/pc-pair/claim',
      body: {'code': code.trim().toUpperCase()},
    );
  }

  Future<CloudLibrarySnapshot> pullCloudLibrary(String token) async {
    final data = await _getJson(
      '/api/user/sync',
      headers: _userHeaders(token),
    );
    final raw = data['library'];
    if (raw is Map) {
      return CloudLibrarySnapshot.fromJson(Map<String, dynamic>.from(raw));
    }
    return CloudLibrarySnapshot.fromJson(data);
  }

  Future<CloudLibrarySnapshot> pushCloudLibrary(
    String token,
    Map<String, dynamic> payload,
  ) async {
    final data = await _sendJson(
      'PUT',
      '/api/user/sync',
      body: payload,
      headers: _userHeaders(token),
    );
    final raw = data['library'];
    if (raw is Map) {
      return CloudLibrarySnapshot.fromJson(Map<String, dynamic>.from(raw));
    }
    return CloudLibrarySnapshot.fromJson(data);
  }

  Future<AppUpdateInfo> getAppUpdate() async {
    final data = await _getJson('/api/app/update');
    return AppUpdateInfo.fromJson(data);
  }

  Uri buildNotificationsStreamUri() {
    return Uri.parse('$baseUrl/api/notifications/stream');
  }

  Future<({int serverTimeMs, List<ServerNotificationItem> notifications})>
      getNotifications({int? sinceMs, int limit = 25}) async {
    final data = await _getJson(
      '/api/notifications',
      query: {
        if (sinceMs != null && sinceMs > 0) 'sinceMs': sinceMs,
        'limit': limit,
      },
    );
    final rawList = data['notifications'];
    final items = <ServerNotificationItem>[];
    if (rawList is List) {
      for (final raw in rawList) {
        if (raw is Map) {
          items.add(
            ServerNotificationItem.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }
    return (
      serverTimeMs: (data['serverTimeMs'] as num?)?.toInt() ?? 0,
      notifications: items,
    );
  }

  Future<void> sendAppHeartbeat({
    required String clientId,
    required String appVersion,
    required int buildCode,
    required String platform,
    required String iconKey,
    required String theme,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/api/app/heartbeat',
        data: {
          'clientId': clientId,
          'appVersion': appVersion,
          'buildCode': buildCode,
          'platform': platform,
          'iconKey': iconKey,
          'theme': theme,
        },
        options: Options(
          sendTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
    } catch (_) {
      // Telemetry heartbeat must never block app startup
    }
  }

  Future<({int onlineCount, List<ListenTogetherRoom> rooms})>
      listListenTogetherRooms({String? clientId, String? token}) async {
    final data = await _getJson(
      '/api/listen-together/rooms',
      query: {
        if (clientId != null && clientId.trim().isNotEmpty)
          'clientId': clientId.trim(),
      },
      headers: _userHeaders(token),
    );
    final raw = data['rooms'];
    final rooms = <ListenTogetherRoom>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          rooms.add(
            ListenTogetherRoom.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return (
      onlineCount: (data['onlineCount'] as num?)?.toInt() ?? 0,
      rooms: rooms,
    );
  }

  Future<ListenTogetherRoom> createListenTogetherRoom(
    String hostName, {
    String? name,
    String? hostUsername,
    bool isPublic = false,
    bool allowAllControl = false,
    bool allowRequests = true,
    MusicItem? track,
    bool isPlaying = false,
    int positionMs = 0,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/host',
      body: {
        'hostName': hostName,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        if (hostUsername != null && hostUsername.trim().isNotEmpty)
          'hostUsername': hostUsername.trim(),
        'isPublic': isPublic,
        'allowAllControl': allowAllControl,
        'allowRequests': allowRequests,
        if (track != null) 'track': track.toJson(),
        'isPlaying': isPlaying,
        'positionMs': positionMs,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> joinListenTogetherRoom(
    String roomCode,
    String memberName, {
    String? username,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/join',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'memberName': memberName,
        if (username != null && username.trim().isNotEmpty)
          'username': username.trim(),
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> getListenTogetherState(
    String roomCode, {
    String? token,
  }) async {
    final data = await _getJson(
      '/api/listen-together/state',
      query: {'code': roomCode.trim().toUpperCase()},
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> syncListenTogetherRoom({
    required String roomCode,
    String hostToken = '',
    required MusicItem? track,
    required bool isPlaying,
    required int positionMs,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/sync',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        if (hostToken.isNotEmpty) 'hostToken': hostToken,
        'track': track?.toJson(),
        'isPlaying': isPlaying,
        'positionMs': positionMs,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> updateListenTogetherSettings({
    required String roomCode,
    required String hostToken,
    String? name,
    bool? isPublic,
    bool? allowAllControl,
    bool? allowRequests,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/settings',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'hostToken': hostToken,
        if (name != null) 'name': name,
        if (isPublic != null) 'isPublic': isPublic,
        if (allowAllControl != null) 'allowAllControl': allowAllControl,
        if (allowRequests != null) 'allowRequests': allowRequests,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> regenerateListenTogetherCode({
    required String roomCode,
    required String hostToken,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/regenerate-code',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'hostToken': hostToken,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> transferListenTogetherHost({
    required String roomCode,
    required String hostToken,
    String? memberId,
    String? memberName,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/transfer-host',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'hostToken': hostToken,
        if (memberId != null && memberId.isNotEmpty) 'memberId': memberId,
        if (memberName != null && memberName.isNotEmpty)
          'memberName': memberName,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> manageListenTogetherQueue({
    required String roomCode,
    String hostToken = '',
    required String action,
    MusicItem? track,
    int? index,
    int? fromIndex,
    int? toIndex,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/queue',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        if (hostToken.isNotEmpty) 'hostToken': hostToken,
        'action': action,
        if (track != null) 'track': track.toJson(),
        if (index != null) 'index': index,
        if (fromIndex != null) 'fromIndex': fromIndex,
        if (toIndex != null) 'toIndex': toIndex,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> requestListenTogetherTrack({
    required String roomCode,
    required String action,
    MusicItem? track,
    String? requestId,
    String hostToken = '',
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/request',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'action': action,
        if (track != null) 'track': track.toJson(),
        if (requestId != null) 'requestId': requestId,
        if (hostToken.isNotEmpty) 'hostToken': hostToken,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<ListenTogetherRoom> kickListenTogetherMember({
    required String roomCode,
    required String hostToken,
    String? memberId,
    String? memberName,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/kick',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'hostToken': hostToken,
        if (memberId != null && memberId.isNotEmpty) 'memberId': memberId,
        if (memberName != null && memberName.isNotEmpty)
          'memberName': memberName,
      },
      headers: _userHeaders(token),
    );
    return ListenTogetherRoom.fromJson(data);
  }

  Future<void> leaveListenTogetherRoom({
    required String roomCode,
    String? memberName,
    String? token,
  }) async {
    await _sendJson(
      'POST',
      '/api/listen-together/leave',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        if (memberName != null) 'memberName': memberName,
      },
      headers: _userHeaders(token),
    );
  }

  Future<void> endListenTogetherRoom({
    required String roomCode,
    required String hostToken,
    String? token,
  }) async {
    await _sendJson(
      'POST',
      '/api/listen-together/end',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'hostToken': hostToken,
      },
      headers: _userHeaders(token),
    );
  }

  Future<List<ListenTogetherChatMessage>> sendRoomChatMessage({
    required String roomCode,
    String type = 'text',
    String? text,
    MusicItem? track,
    GlobalChatReply? replyTo,
    String? senderName,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/chat',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'type': type,
        if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
        if (track != null) 'track': track.toJson(),
        if (replyTo != null) 'replyTo': replyTo.toJson(),
        if (senderName != null) 'senderName': senderName,
      },
      headers: _userHeaders(token),
    );
    final raw = data['messages'];
    final list = <ListenTogetherChatMessage>[];
    if (raw is List) {
      for (final m in raw) {
        if (m is Map) {
          list.add(
            ListenTogetherChatMessage.fromJson(Map<String, dynamic>.from(m)),
          );
        }
      }
    }
    return list;
  }

  Future<List<ListenTogetherChatMessage>> toggleRoomChatReaction({
    required String roomCode,
    required String messageId,
    required String emoji,
    String? token,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/chat/react',
      body: {
        'roomCode': roomCode.trim().toUpperCase(),
        'messageId': messageId,
        'emoji': emoji,
      },
      headers: _userHeaders(token),
    );
    final raw = data['messages'];
    final list = <ListenTogetherChatMessage>[];
    if (raw is List) {
      for (final m in raw) {
        if (m is Map) {
          list.add(
            ListenTogetherChatMessage.fromJson(Map<String, dynamic>.from(m)),
          );
        }
      }
    }
    return list;
  }

  Future<({
    int onlineCount,
    int activeRoomsCount,
    List<String> sampleHandles,
    GlobalChatPinnedNote? pinnedNote,
    List<String> allowedReactions,
    List<GlobalChatMessage> messages,
  })> getGlobalChat({
    String? clientId,
    String? token,
  }) async {
    final data = await _getJson(
      '/api/listen-together/global-chat',
      query: {
        if (clientId != null && clientId.trim().isNotEmpty)
          'clientId': clientId.trim(),
      },
      headers: _userHeaders(token),
    );
    final raw = data['messages'];
    final msgs = <GlobalChatMessage>[];
    if (raw is List) {
      for (final m in raw) {
        if (m is Map) {
          msgs.add(GlobalChatMessage.fromJson(Map<String, dynamic>.from(m)));
        }
      }
    }
    final rawHandles = data['sampleHandles'];
    final handles = rawHandles is List
        ? rawHandles.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final rawAllowed = data['allowedReactions'];
    final allowed = rawAllowed is List
        ? rawAllowed.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const ['❤️', '🔥', '🎵', '👏', '😂', '✨'];
    final rawPin = data['pinnedNote'];
    final pin = rawPin is Map && (rawPin['text'] ?? '').toString().trim().isNotEmpty
        ? GlobalChatPinnedNote.fromJson(Map<String, dynamic>.from(rawPin))
        : null;
    return (
      onlineCount: (data['onlineCount'] as num?)?.toInt() ?? 0,
      activeRoomsCount: (data['activeRoomsCount'] as num?)?.toInt() ?? 0,
      sampleHandles: handles,
      pinnedNote: pin,
      allowedReactions: allowed,
      messages: msgs,
    );
  }

  Future<({
    int onlineCount,
    GlobalChatPinnedNote? pinnedNote,
    List<GlobalChatMessage> messages,
  })> sendGlobalChatMessage({
    required String token,
    String type = 'text',
    String? text,
    String? roomCode,
    GlobalChatRoomInvite? roomInvite,
    MusicItem? track,
    GlobalChatReply? replyTo,
    String? clientId,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/global-chat',
      body: {
        'type': type,
        if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
        if (roomCode != null && roomCode.trim().isNotEmpty)
          'roomCode': roomCode.trim().toUpperCase(),
        if (roomInvite != null) 'roomInvite': roomInvite.toJson(),
        if (track != null) 'track': track.toJson(),
        if (replyTo != null) 'replyTo': replyTo.toJson(),
        if (clientId != null && clientId.trim().isNotEmpty)
          'clientId': clientId.trim(),
      },
      headers: _userHeaders(token),
    );
    final raw = data['messages'];
    final msgs = <GlobalChatMessage>[];
    if (raw is List) {
      for (final m in raw) {
        if (m is Map) {
          msgs.add(GlobalChatMessage.fromJson(Map<String, dynamic>.from(m)));
        }
      }
    }
    final rawPin = data['pinnedNote'];
    final pin = rawPin is Map && (rawPin['text'] ?? '').toString().trim().isNotEmpty
        ? GlobalChatPinnedNote.fromJson(Map<String, dynamic>.from(rawPin))
        : null;
    return (
      onlineCount: (data['onlineCount'] as num?)?.toInt() ?? 0,
      pinnedNote: pin,
      messages: msgs,
    );
  }

  Future<List<GlobalChatMessage>> toggleGlobalChatReaction({
    required String token,
    required String messageId,
    required String emoji,
  }) async {
    final data = await _sendJson(
      'POST',
      '/api/listen-together/global-chat/react',
      body: {
        'messageId': messageId,
        'emoji': emoji,
      },
      headers: _userHeaders(token),
    );
    final raw = data['messages'];
    final msgs = <GlobalChatMessage>[];
    if (raw is List) {
      for (final m in raw) {
        if (m is Map) {
          msgs.add(GlobalChatMessage.fromJson(Map<String, dynamic>.from(m)));
        }
      }
    }
    return msgs;
  }

  Future<List<GlobalChatMessage>> deleteGlobalChatMessage({
    required String token,
    required String messageId,
  }) async {
    final data = await _sendJson(
      'DELETE',
      '/api/listen-together/global-chat/${Uri.encodeComponent(messageId)}',
      headers: _userHeaders(token),
    );
    final raw = data['messages'];
    final msgs = <GlobalChatMessage>[];
    if (raw is List) {
      for (final m in raw) {
        if (m is Map) {
          msgs.add(GlobalChatMessage.fromJson(Map<String, dynamic>.from(m)));
        }
      }
    }
    return msgs;
  }

  Future<void> reportGlobalChatMessage({
    required String messageId,
    String reason = 'Laporkan pesan',
    String? token,
  }) async {
    await _sendJson(
      'POST',
      '/api/listen-together/global-chat/report',
      body: {'messageId': messageId, 'reason': reason},
      headers: _userHeaders(token),
    );
  }

  Future<List<MusicItem>> importYtmLikedSongsSafe() => getYtmLikedSongs();

  Future<List<MusicItem>> getYtmHistory() => innerTube.getYtmHistory();
}
