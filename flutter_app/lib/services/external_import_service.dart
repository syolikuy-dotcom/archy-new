import 'dart:convert';
import 'package:dio/dio.dart';
import '../models/music_models.dart';

class ExternalImportService {
  final Dio _dio;

  ExternalImportService()
      : _dio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 14),
            followRedirects: true,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36',
              'Accept-Language': 'id-ID,id;q=0.9,en-US;q=0.8,en;q=0.7',
            },
          ),
        );

  static String _decodeHtmlEntities(String str) {
    return str
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  Future<Map<String, dynamic>> resolveExternalPlaylist(String rawUrl) async {
    final parsed = Uri.tryParse(rawUrl.trim());
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      throw const MusicApiException('Tautan playlist tidak valid', statusCode: 400);
    }
    final host = parsed.host.toLowerCase();
    final isSpotify = host.contains('spotify.com');
    final isApple = host.contains('music.apple.com');
    if (!isSpotify && !isApple) {
      throw const MusicApiException(
        'Gunakan tautan playlist/album Spotify atau Apple Music yang valid',
        statusCode: 400,
      );
    }

    late final String html;
    try {
      final res = await _dio.get<String>(
        parsed.toString(),
        options: Options(responseType: ResponseType.plain),
      );
      html = res.data ?? '';
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      throw MusicApiException(
        code != null ? 'Gagal membuka tautan (HTTP $code)' : 'Gagal membuka tautan',
        statusCode: code ?? 400,
      );
    }

    final ogTitleMatch = RegExp(
          r'''<meta[^>]+property=["']og:title["'][^>]+content=["']([^"']+)["']''',
          caseSensitive: false,
        ).firstMatch(html) ??
        RegExp(r'<title>([^<]+)</title>', caseSensitive: false).firstMatch(html);

    var title = _decodeHtmlEntities(ogTitleMatch?.group(1) ?? '')
        .replaceAll(RegExp(r'\s*\|\s*Spotify.*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*on Apple Music.*$', caseSensitive: false), '')
        .trim();
    if (title.isEmpty) {
      title = isSpotify ? 'Playlist Spotify' : 'Playlist Apple Music';
    }

    final tracks = <Map<String, String>>[];
    final seen = <String>{};
    void pushTrack(String? songTitle, String? artistName) {
      final cleanTitle = _decodeHtmlEntities(songTitle ?? '');
      final cleanArtist = _decodeHtmlEntities(artistName ?? '');
      if (cleanTitle.isEmpty) return;
      final t = cleanTitle.length > 140 ? cleanTitle.substring(0, 140) : cleanTitle;
      final a = cleanArtist.length > 120 ? cleanArtist.substring(0, 120) : cleanArtist;
      final key = '${t.toLowerCase()}||${a.toLowerCase()}';
      if (seen.add(key)) {
        tracks.add({'title': t, 'artist': a});
      }
    }

    if (isSpotify) {
      try {
        final m = RegExp(r'/(playlist|album|track)/([A-Za-z0-9]+)').firstMatch(parsed.path);
        if (m != null) {
          final embedUrl = 'https://open.spotify.com/embed/${m.group(1)}/${m.group(2)}';
          final eRes = await _dio.get<String>(
            embedUrl,
            options: Options(responseType: ResponseType.plain),
          );
          final eHtml = eRes.data ?? '';
          final nextMatch = RegExp(
            r'<script id="__NEXT_DATA__"[^>]*>([\s\S]*?)</script>',
            caseSensitive: false,
          ).firstMatch(eHtml);
          if (nextMatch != null && nextMatch.group(1) != null) {
            final data = jsonDecode(nextMatch.group(1)!);
            if (data is Map) {
              final entity = data['props']?['pageProps']?['state']?['data']?['entity'];
              if (entity is Map) {
                final rawTitle = entity['title'] ?? entity['name'];
                if (rawTitle is String && rawTitle.trim().isNotEmpty) {
                  title = _decodeHtmlEntities(rawTitle);
                }
                final list = entity['trackList'] ?? entity['tracks']?['items'];
                if (list is List) {
                  for (final row in list) {
                    if (row is! Map) continue;
                    final tTitle = (row['title'] ?? row['track']?['name'] ?? row['name'])?.toString();
                    String? tSub = row['subtitle']?.toString();
                    if (tSub == null || tSub.trim().isEmpty) {
                      final arts = row['artists'] ?? row['track']?['artists'];
                      if (arts is List) {
                        tSub = arts
                            .whereType<Map>()
                            .map((a) => (a['name'] ?? '').toString())
                            .where((s) => s.isNotEmpty)
                            .join(', ');
                      }
                    }
                    pushTrack(tTitle, tSub);
                  }
                }
              }
            }
          }
        }
      } catch (_) {}
    }

    // Fallback JSON-LD MusicRecording
    if (tracks.isEmpty) {
      final ldRe = RegExp(
        r'''<script[^>]+type=["']application/ld\+json["'][^>]*>([\s\S]*?)</script>''',
        caseSensitive: false,
      );
      for (final lm in ldRe.allMatches(html)) {
        try {
          final parsedJson = jsonDecode(lm.group(1) ?? '');
          if (parsedJson is! Map) continue;
          final list = parsedJson['track'] ?? parsedJson['tracks'];
          if (list is List) {
            for (final item in list) {
              if (item is! Map) continue;
              final artistObj = item['byArtist'];
              String artistStr = '';
              if (artistObj is List) {
                artistStr = artistObj
                    .whereType<Map>()
                    .map((a) => (a['name'] ?? '').toString())
                    .where((s) => s.isNotEmpty)
                    .join(', ');
              } else if (artistObj is Map) {
                artistStr = (artistObj['name'] ?? '').toString();
              } else if (item['artist'] != null) {
                artistStr = item['artist'].toString();
              }
              pushTrack(item['name']?.toString(), artistStr);
            }
          }
        } catch (_) {}
      }
    }

    // Apple Music serialized-server-data fallback
    if (isApple && tracks.isEmpty) {
      for (final sm in RegExp(r'"songName":"([^"]{2,120})","artistName":"([^"]{1,100})"').allMatches(html)) {
        pushTrack(sm.group(1), sm.group(2));
      }
      if (tracks.isEmpty) {
        for (final am in RegExp(r'"name":"([^"]{2,120})","artistName":"([^"]{1,100})"').allMatches(html)) {
          pushTrack(am.group(1), am.group(2));
        }
      }
    }

    return {
      'success': true,
      'platform': isSpotify ? 'spotify' : 'apple_music',
      'title': title,
      'url': parsed.toString(),
      'total': tracks.length,
      'tracks': tracks.take(60).toList(),
    };
  }
}
