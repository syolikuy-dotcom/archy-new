import 'dart:convert';
import 'package:dio/dio.dart';
import '../models/music_models.dart';
import 'innertube_service.dart';

class DirectLyricsService {
  final Dio _dio;
  final InnerTubeService _innerTube;

  static final Map<String, LyricsResult> _lyricsCache = {};
  static final Map<String, List<({String? romanized, String? translated})>> _assistCache = {};

  DirectLyricsService({
    required InnerTubeService innerTube,
  })  : _innerTube = innerTube,
        _dio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 7),
            receiveTimeout: const Duration(seconds: 10),
            headers: const {
              'User-Agent': 'ArchysMusic/5.0.0 (Direct InnerTube Client)',
              'Accept': 'application/json',
            },
          ),
        );

  static final RegExp _titleNoiseRe = RegExp(
    r'\s*[\[(](?:official\s*(?:music\s*)?video|lyrics?|audio|hd|4k|visualizer|remastered|mv|lyric\s*video)[\])]',
    caseSensitive: false,
  );

  static String _cleanTitle(String raw) =>
      raw.replaceAll(_titleNoiseRe, '').replaceAll(RegExp(r'\s+'), ' ').trim();

  Future<LyricsResult> getLyrics(
    String trackId, {
    String? title,
    String? artist,
    int? durationSeconds,
    String sourcePreference = 'Auto Terbaik',
  }) async {
    final cacheKey = '$trackId|${sourcePreference.toLowerCase()}|${title ?? ''}|${artist ?? ''}';
    final cached = _lyricsCache[cacheKey];
    if (cached != null) return cached;

    var trackTitle = (title ?? '').trim();
    var trackArtist = (artist ?? '').trim();
    var trackDuration = durationSeconds;
    String? ytPlain;
    String? ytSource;

    // Fetch YTM context if title/artist missing or YTM lyrics needed
    final needsYtContext = trackTitle.isEmpty ||
        sourcePreference == 'YouTube Music' ||
        sourcePreference == 'Auto Terbaik' ||
        sourcePreference == 'Archys Sync';

    if (needsYtContext) {
      try {
        final ctx = await _innerTube.fetchTrackLyricsContext(trackId);
        if (trackTitle.isEmpty && ctx.title.isNotEmpty) trackTitle = ctx.title;
        if (trackArtist.isEmpty && ctx.artist.isNotEmpty) trackArtist = ctx.artist;
        trackDuration ??= ctx.durationSeconds;
        if (ctx.ytLyrics != null && ctx.ytLyrics!.isNotEmpty) {
          ytPlain = ctx.ytLyrics;
          ytSource = ctx.ytLyricsSource ?? 'YouTube Music';
        }
      } catch (_) {}
    }

    // If user explicitly chose YouTube Music only and YTM returned lyrics, return immediately
    if (sourcePreference == 'YouTube Music' && ytPlain != null && ytPlain.isNotEmpty) {
      final res = LyricsResult(
        id: trackId,
        synced: false,
        lines: _plainToLines(ytPlain),
        plain: ytPlain,
        source: ytSource ?? 'YouTube Music',
      );
      _cacheLyrics(cacheKey, res);
      return res;
    }

    final cleanTitle = _cleanTitle(trackTitle);
    final primaryArtist = trackArtist.split(',').first.trim();

    // 1. LRCLIB (primary synced lyrics provider, matching Metrolist)
    if (cleanTitle.isNotEmpty) {
      final lrcRes = await _fetchLrclib(
        trackId: trackId,
        title: cleanTitle,
        artist: primaryArtist,
        durationSeconds: trackDuration,
        ytPlainFallback: ytPlain,
      );
      if (lrcRes != null && lrcRes.synced && lrcRes.lines.isNotEmpty) {
        _cacheLyrics(cacheKey, lrcRes);
        return lrcRes;
      }
      if (lrcRes != null && (ytPlain == null || ytPlain.isEmpty) && (lrcRes.plain?.isNotEmpty ?? false)) {
        ytPlain = lrcRes.plain;
        ytSource = lrcRes.source;
      }
    }

    // 2. KuGou fallback (Metrolist backup synced provider when LRCLIB has no synced LRC)
    if (cleanTitle.isNotEmpty && sourcePreference != 'LRCLIB Sync') {
      final kugouRes = await _fetchKugou(
        trackId: trackId,
        title: cleanTitle,
        artist: primaryArtist,
        durationSeconds: trackDuration,
      );
      if (kugouRes != null && kugouRes.lines.isNotEmpty) {
        _cacheLyrics(cacheKey, kugouRes);
        return kugouRes;
      }
    }

    final finalRes = LyricsResult(
      id: trackId,
      synced: false,
      lines: ytPlain != null ? _plainToLines(ytPlain) : const [],
      plain: ytPlain,
      source: ytSource,
    );
    if (finalRes.lines.isNotEmpty) {
      _cacheLyrics(cacheKey, finalRes);
    }
    return finalRes;
  }

  void _cacheLyrics(String key, LyricsResult res) {
    if (_lyricsCache.length > 100) {
      _lyricsCache.remove(_lyricsCache.keys.first);
    }
    _lyricsCache[key] = res;
  }

  List<LyricLine> _plainToLines(String plain) {
    return plain
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => LyricLine(text: l))
        .toList();
  }

  Future<LyricsResult?> _fetchLrclib({
    required String trackId,
    required String title,
    required String artist,
    int? durationSeconds,
    String? ytPlainFallback,
  }) async {
    try {
      final query = <String, dynamic>{'track_name': title};
      if (artist.isNotEmpty) query['artist_name'] = artist;
      if (durationSeconds != null && durationSeconds > 0) {
        query['duration'] = durationSeconds;
      }

      Map<String, dynamic>? candidate;
      try {
        final getRes = await _dio.get<dynamic>(
          'https://lrclib.net/api/get',
          queryParameters: query,
        );
        if (getRes.data is Map) {
          candidate = Map<String, dynamic>.from(getRes.data as Map);
        }
      } catch (_) {}

      final hasSyncedDirect = (candidate?['syncedLyrics']?.toString().trim().isNotEmpty ?? false);
      if (!hasSyncedDirect) {
        final q = '$title $artist'.trim();
        try {
          final searchRes = await _dio.get<dynamic>(
            'https://lrclib.net/api/search',
            queryParameters: {'q': q},
          );
          if (searchRes.data is List && (searchRes.data as List).isNotEmpty) {
            final list = (searchRes.data as List)
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList();
            final syncedHit = list.where((m) => (m['syncedLyrics']?.toString().trim().isNotEmpty ?? false));
            if (syncedHit.isNotEmpty) {
              candidate = syncedHit.first;
            } else if (candidate == null && list.isNotEmpty) {
              candidate = list.first;
            }
          }
        } catch (_) {}
      }

      if (candidate == null) return null;
      final syncedLrc = candidate['syncedLyrics']?.toString() ?? '';
      final plainText = candidate['plainLyrics']?.toString().trim();

      if (syncedLrc.trim().isNotEmpty) {
        final parsed = parseLrc(syncedLrc);
        if (parsed.isNotEmpty) {
          return LyricsResult(
            id: trackId,
            synced: true,
            lines: parsed,
            plain: (plainText != null && plainText.isNotEmpty)
                ? plainText
                : (ytPlainFallback ?? parsed.map((l) => l.text).join('\n')),
            source: 'LRCLIB Synced',
          );
        }
      }

      if (plainText != null && plainText.isNotEmpty) {
        return LyricsResult(
          id: trackId,
          synced: false,
          lines: _plainToLines(plainText),
          plain: plainText,
          source: 'LRCLIB',
        );
      }
    } catch (_) {}
    return null;
  }

  Future<LyricsResult?> _fetchKugou({
    required String trackId,
    required String title,
    required String artist,
    int? durationSeconds,
  }) async {
    try {
      final keyword = artist.isNotEmpty ? '$artist - $title' : title;
      final searchRes = await _dio.get<dynamic>(
        'https://lyrics.kugou.com/search',
        queryParameters: {
          'ver': 1,
          'man': 'yes',
          'client': 'mobi',
          'keyword': keyword,
          if (durationSeconds != null && durationSeconds > 0)
            'duration': durationSeconds * 1000,
        },
        options: Options(receiveTimeout: const Duration(seconds: 6)),
      );
      final map = _decodeJsonMap(searchRes.data);
      final candidates = map['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;
      final best = candidates.first;
      if (best is! Map) return null;
      final cid = best['id']?.toString();
      final accesskey = best['accesskey']?.toString();
      if (cid == null || cid.isEmpty || accesskey == null || accesskey.isEmpty) {
        return null;
      }

      final dlRes = await _dio.get<dynamic>(
        'https://lyrics.kugou.com/download',
        queryParameters: {
          'ver': 1,
          'client': 'pc',
          'id': cid,
          'accesskey': accesskey,
          'fmt': 'lrc',
          'charset': 'utf8',
        },
        options: Options(receiveTimeout: const Duration(seconds: 6)),
      );
      final dlMap = _decodeJsonMap(dlRes.data);
      final b64 = dlMap['content']?.toString() ?? '';
      if (b64.isEmpty) return null;
      final lrcText = utf8.decode(base64Decode(b64), allowMalformed: true);
      final lines = parseLrc(lrcText);
      if (lines.isEmpty) return null;
      return LyricsResult(
        id: trackId,
        synced: true,
        lines: lines,
        plain: lines.map((l) => l.text).join('\n'),
        source: 'KuGou Synced',
      );
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _decodeJsonMap(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) return Map<String, dynamic>.from(d);
      } catch (_) {}
    }
    return const {};
  }

  static List<LyricLine> parseLrc(String lrcText) {
    if (lrcText.trim().isEmpty) return const [];
    final timeTagRe = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
    final parsed = <LyricLine>[];

    for (final rawLine in lrcText.split(RegExp(r'\r?\n'))) {
      final matches = timeTagRe.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;
      final content = rawLine.replaceAll(timeTagRe, '').trim();
      if (content.isEmpty) continue;

      for (final m in matches) {
        final min = int.tryParse(m.group(1) ?? '0') ?? 0;
        final sec = int.tryParse(m.group(2) ?? '0') ?? 0;
        final fracRaw = m.group(3) ?? '0';
        final fracNum = int.tryParse(fracRaw) ?? 0;
        final ms = fracRaw.length == 3
            ? fracNum
            : (fracRaw.length == 2 ? fracNum * 10 : fracNum * 100);
        final timeMs = min * 60000 + sec * 1000 + ms;
        parsed.add(LyricLine(timeMs: timeMs, text: content));
      }
    }

    parsed.sort((a, b) => (a.timeMs ?? 0).compareTo(b.timeMs ?? 0));
    return parsed;
  }

  // ---------------------------------------------------------------------------
  // Pure-Dart Romanization + Direct Google Translate Batching
  // ---------------------------------------------------------------------------

  Future<List<({String? romanized, String? translated})>> getLyricsAssist({
    required List<String> lines,
    required String targetLang,
    required bool romanize,
    required bool translate,
  }) async {
    if (lines.isEmpty || (!romanize && !translate)) return const [];

    final cleanLines = lines
        .take(120)
        .map((e) => e.trim().length > 300 ? e.trim().substring(0, 300) : e.trim())
        .toList();
    final lang = (targetLang == 'en' || targetLang == 'id') ? targetLang : 'id';
    final cacheKey = '$lang|${romanize ? 1 : 0}|${translate ? 1 : 0}|${cleanLines.join('\u0001')}';
    final hit = _assistCache[cacheKey];
    if (hit != null) return hit;

    var translated = List<String?>.filled(cleanLines.length, null);
    if (translate) {
      const chunkSize = 15;
      final futures = <Future<List<String?>>>[];
      for (var i = 0; i < cleanLines.length; i += chunkSize) {
        final end = (i + chunkSize < cleanLines.length) ? i + chunkSize : cleanLines.length;
        futures.add(_translateLinesBatch(cleanLines.sublist(i, end), lang));
      }
      final chunks = await Future.wait(futures);
      translated = chunks.expand((c) => c).toList();
    }

    final result = <({String? romanized, String? translated})>[];
    for (var i = 0; i < cleanLines.length; i++) {
      final line = cleanLines[i];
      final rom = romanize ? romanizeLyricText(line) : null;
      final tr = (translate && i < translated.length) ? translated[i] : null;
      final cleanTr = (tr != null && tr.toLowerCase() != line.toLowerCase()) ? tr : null;
      result.add((romanized: rom, translated: cleanTr));
    }

    if (_assistCache.length > 60) {
      _assistCache.remove(_assistCache.keys.first);
    }
    _assistCache[cacheKey] = result;
    return result;
  }

  Future<List<String?>> _translateLinesBatch(List<String> lines, String targetLang) async {
    if (lines.isEmpty) return const [];
    try {
      final joined = lines.join('\n');
      final res = await _dio.get<dynamic>(
        'https://translate.googleapis.com/translate_a/single',
        queryParameters: {
          'client': 'gtx',
          'sl': 'auto',
          'tl': targetLang,
          'dt': 't',
          'q': joined,
        },
        options: Options(receiveTimeout: const Duration(seconds: 6)),
      );
      final data = res.data;
      if (data is List && data.isNotEmpty && data[0] is List) {
        final segs = data[0] as List;
        final buf = StringBuffer();
        for (final seg in segs) {
          if (seg is List && seg.isNotEmpty && seg[0] != null) {
            buf.write(seg[0].toString());
          }
        }
        final translatedJoined = buf.toString();
        if (translatedJoined.isNotEmpty) {
          final split = translatedJoined.split('\n');
          return List<String?>.generate(lines.length, (i) {
            if (i >= split.length) return null;
            final s = split[i].trim();
            return s.isEmpty ? null : s;
          });
        }
      }
    } catch (_) {}
    return List<String?>.filled(lines.length, null);
  }

  static const List<String> _hangulInitials = [
    'g', 'kk', 'n', 'd', 'tt', 'r', 'm', 'b', 'pp', 's', 'ss',
    '', 'j', 'jj', 'ch', 'k', 't', 'p', 'h',
  ];
  static const List<String> _hangulMedials = [
    'a', 'ae', 'ya', 'yae', 'eo', 'e', 'yeo', 'ye', 'o', 'wa', 'wae',
    'oe', 'yo', 'u', 'wo', 'we', 'wi', 'yu', 'eu', 'ui', 'i',
  ];
  static const List<String> _hangulFinals = [
    '', 'k', 'k', 'ks', 'n', 'nj', 'nh', 't', 'l', 'lk', 'lm', 'lb',
    'ls', 'lt', 'lp', 'lh', 'm', 'p', 'ps', 't', 't', 'ng', 't', 't',
    'k', 't', 'p', 't',
  ];

  static const Map<String, String> _kanaMap = {
    'あ': 'a', 'い': 'i', 'う': 'u', 'え': 'e', 'お': 'o',
    'か': 'ka', 'き': 'ki', 'く': 'ku', 'け': 'ke', 'こ': 'ko',
    'が': 'ga', 'ぎ': 'gi', 'ぐ': 'gu', 'げ': 'ge', 'ご': 'go',
    'さ': 'sa', 'し': 'shi', 'す': 'su', 'せ': 'se', 'そ': 'so',
    'ざ': 'za', 'じ': 'ji', 'ず': 'zu', 'ぜ': 'ze', 'ぞ': 'zo',
    'た': 'ta', 'ち': 'chi', 'つ': 'tsu', 'て': 'te', 'と': 'to',
    'だ': 'da', 'ぢ': 'ji', 'づ': 'zu', 'で': 'de', 'ど': 'do',
    'な': 'na', 'に': 'ni', 'ぬ': 'nu', 'ね': 'ne', 'の': 'no',
    'は': 'ha', 'ひ': 'hi', 'ふ': 'fu', 'へ': 'he', 'ほ': 'ho',
    'ば': 'ba', 'び': 'bi', 'ぶ': 'bu', 'べ': 'be', 'ぼ': 'bo',
    'ぱ': 'pa', 'ぴ': 'pi', 'ぷ': 'pu', 'ぺ': 'pe', 'ぽ': 'po',
    'ま': 'ma', 'み': 'mi', 'む': 'mu', 'め': 'me', 'も': 'mo',
    'や': 'ya', 'ゆ': 'yu', 'よ': 'yo',
    'ら': 'ra', 'り': 'ri', 'る': 'ru', 'れ': 're', 'ろ': 'ro',
    'わ': 'wa', 'を': 'o', 'ん': 'n',
    'ぁ': 'a', 'ぃ': 'i', 'ぅ': 'u', 'ぇ': 'e', 'ぉ': 'o',
    'ゃ': 'ya', 'ゅ': 'yu', 'ょ': 'yo', 'ゔ': 'vu',
    'ア': 'a', 'イ': 'i', 'ウ': 'u', 'エ': 'e', 'オ': 'o',
    'カ': 'ka', 'キ': 'ki', 'ク': 'ku', 'ケ': 'ke', 'コ': 'ko',
    'ガ': 'ga', 'ギ': 'gi', 'グ': 'gu', 'ゲ': 'ge', 'ゴ': 'go',
    'サ': 'sa', 'シ': 'shi', 'ス': 'su', 'セ': 'se', 'ソ': 'so',
    'ザ': 'za', 'ジ': 'ji', 'ズ': 'zu', 'ゼ': 'ze', 'ゾ': 'zo',
    'タ': 'ta', 'チ': 'chi', 'ツ': 'tsu', 'テ': 'te', 'ト': 'to',
    'ダ': 'da', 'ヂ': 'ji', 'ヅ': 'zu', 'デ': 'de', 'ド': 'do',
    'ナ': 'na', 'ニ': 'ni', 'ヌ': 'nu', 'ネ': 'ne', 'ノ': 'no',
    'ハ': 'ha', 'ヒ': 'hi', 'フ': 'fu', 'ヘ': 'he', 'ホ': 'ho',
    'バ': 'ba', 'ビ': 'bi', 'ブ': 'bu', 'ベ': 'be', 'ボ': 'bo',
    'パ': 'pa', 'ピ': 'pi', 'プ': 'pu', 'ペ': 'pe', 'ポ': 'po',
    'マ': 'ma', 'ミ': 'mi', 'ム': 'mu', 'メ': 'me', 'モ': 'mo',
    'ヤ': 'ya', 'ユ': 'yu', 'ヨ': 'yo',
    'ラ': 'ra', 'リ': 'ri', 'ル': 'ru', 'レ': 're', 'ロ': 'ro',
    'ワ': 'wa', 'ヲ': 'o', 'ン': 'n',
    'ァ': 'a', 'ィ': 'i', 'ゥ': 'u', 'ェ': 'e', 'ォ': 'o',
    'ャ': 'ya', 'ュ': 'yu', 'ョ': 'yo', 'ヴ': 'vu',
  };

  static const Map<String, String> _cyrillicMap = {
    'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'д': 'd', 'е': 'e', 'ё': 'yo',
    'ж': 'zh', 'з': 'z', 'и': 'i', 'й': 'y', 'к': 'k', 'л': 'l', 'м': 'm',
    'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r', 'с': 's', 'т': 't', 'у': 'u',
    'ф': 'f', 'х': 'kh', 'ц': 'ts', 'ч': 'ch', 'ш': 'sh', 'щ': 'shch',
    'ъ': '', 'ы': 'y', 'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya',
  };

  static String? romanizeLyricText(String input) {
    final text = input.trim();
    if (text.isEmpty) return null;
    final hasNonLatin = RegExp(
      r'[\u3040-\u30FF\uAC00-\uD7A3\u0400-\u04FF\u4E00-\u9FFF]',
    ).hasMatch(text);
    if (!hasNonLatin) return null;

    final out = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      final code = ch.codeUnitAt(0);

      if (code >= 0xAC00 && code <= 0xD7A3) {
        final syl = code - 0xAC00;
        final ini = syl ~/ 588;
        final med = (syl % 588) ~/ 28;
        final fin = syl % 28;
        out.write(_hangulInitials[ini]);
        out.write(_hangulMedials[med]);
        out.write(_hangulFinals[fin]);
        continue;
      }

      if (ch == 'っ' || ch == 'ッ') {
        if (i + 1 < text.length) {
          final next = _kanaMap[text[i + 1]] ?? '';
          if (next.isNotEmpty && RegExp(r'^[a-z]').hasMatch(next)) {
            out.write(next[0]);
          }
        }
        continue;
      }

      if (ch == 'ー') {
        final currentStr = out.toString();
        final lastVowel = RegExp(r'[aeiou]$', caseSensitive: false).firstMatch(currentStr);
        if (lastVowel != null) {
          out.write(lastVowel.group(0));
        }
        continue;
      }

      if (i + 1 < text.length && 'ゃゅょャュョ'.contains(text[i + 1])) {
        final base = _kanaMap[ch];
        final small = _kanaMap[text[i + 1]];
        if (base != null && base.isNotEmpty && small != null) {
          out.write(base.substring(0, base.length - 1));
          out.write(small);
          i++;
          continue;
        }
      }

      final kana = _kanaMap[ch];
      if (kana != null) {
        out.write(kana);
        continue;
      }

      final lower = ch.toLowerCase();
      if (_cyrillicMap.containsKey(lower)) {
        final mapped = _cyrillicMap[lower]!;
        if (ch != lower && mapped.isNotEmpty) {
          out.write('${mapped[0].toUpperCase()}${mapped.substring(1)}');
        } else {
          out.write(mapped);
        }
        continue;
      }

      out.write(ch);
    }

    final normalized = out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.isEmpty || normalized == text) return null;
    return normalized;
  }
}
