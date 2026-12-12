import 'package:flutter/material.dart';

class MusicThumbnail {
  final String url;
  final int? width;
  final int? height;

  const MusicThumbnail({
    required this.url,
    this.width,
    this.height,
  });

  factory MusicThumbnail.fromJson(Map<String, dynamic> json) {
    return MusicThumbnail(
      url: (json['url'] ?? '').toString(),
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        if (width != null) 'width': width,
        if (height != null) 'height': height,
      };
}

class MusicRef {
  final String name;
  final String? id;

  const MusicRef({
    required this.name,
    this.id,
  });

  factory MusicRef.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final cleanId = rawId?.toString().trim();
    return MusicRef(
      name: (json['name'] ?? '').toString(),
      id: (cleanId?.isEmpty ?? true) ? null : cleanId,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        if (id != null) 'id': id,
      };
}

String? _pickBestThumbnailUrl(List<MusicThumbnail> thumbnails, {int size = 400}) {
  if (thumbnails.isEmpty) return null;
  String? best;
  var bestScore = -1;
  for (final t in thumbnails) {
    if (t.url.trim().isEmpty) continue;
    final score = (t.width ?? 0) * (t.height ?? 0);
    if (best == null || score >= bestScore) {
      best = t.url.trim();
      bestScore = score;
    }
  }
  if (best == null || best.isEmpty) return null;
  final target = size;
  if (best.contains('googleusercontent.com') || best.contains('yt3.ggpht.com')) {
    // Format: =w120-h120-..., =s120-..., atau =w120-h120
    var out = best.replaceAll(
      RegExp(r'=w\d+-h\d+[^&\s]*'),
      '=w$target-h$target-l90-rj',
    );
    if (out == best) {
      out = best.replaceAll(RegExp(r'=s\d+[^&\s]*'), '=s$target-l90-rj');
    }
    return out;
  }
  if (best.contains('i.ytimg.com') || best.contains('img.youtube.com')) {
    // Thumbnail video kecil (default/mqdefault/hqdefault) -> versi resolusi tinggi
    return best
        .replaceAllMapped(
          RegExp(r'/(default|mqdefault|hqdefault|sddefault)(\.jpg|\.webp)'),
          (m) => '/${size >= 400 ? 'sddefault' : 'mqdefault'}${m[2]}',
        )
        .replaceAll(RegExp(r'\?sqp=[^&]*(&rs=[^&]*)?'), '');
  }
  return best;
}

class MusicItem {
  final String id;
  final String title;
  final String type;
  final List<MusicRef> artists;
  final MusicRef? album;
  final String? duration;
  final int? durationSeconds;
  final bool explicit;
  final String subtitle;
  final List<MusicThumbnail> thumbnails;
  final String? localAudioPath;
  final String? audioCodec;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? bitrateKbps;

  const MusicItem({
    required this.id,
    required this.title,
    this.type = 'song',
    this.artists = const [],
    this.album,
    this.duration,
    this.durationSeconds,
    this.explicit = false,
    this.subtitle = '',
    this.thumbnails = const [],
    this.localAudioPath,
    this.audioCodec,
    this.sampleRateHz,
    this.bitDepth,
    this.bitrateKbps,
  });

  bool get isPlayable =>
      type == 'song' ||
      type == 'video' ||
      type == 'episode' ||
      type == 'unknown' ||
      type.isEmpty;

  bool get isExplicitContent {
    if (explicit) return true;
    final combined = '$title $subtitle';
    return RegExp(r'\b(explicit|18\+)\b|\[E\]', caseSensitive: false)
        .hasMatch(combined);
  }

  bool get isLocalFile =>
      localAudioPath != null && localAudioPath!.trim().isNotEmpty;

  bool get isLossless {
    final c = (audioCodec ?? '').toUpperCase();
    return c.contains('FLAC') ||
        c.contains('ALAC') ||
        c.contains('WAV') ||
        c.contains('PCM') ||
        c.contains('AIFF');
  }

  bool get isHiRes =>
      isLossless && ((sampleRateHz ?? 0) > 48000 || (bitDepth ?? 0) >= 24);

  String get formatSummary {
    final c = (audioCodec ?? (isLocalFile ? 'Lokal' : 'AAC')).toUpperCase();
    final sr = sampleRateHz != null && sampleRateHz! > 0
        ? ' ${(sampleRateHz! / 1000).toStringAsFixed(sampleRateHz! % 1000 == 0 ? 0 : 1)} kHz'
        : '';
    final bd = bitDepth != null && bitDepth! > 0 ? ' · $bitDepth-bit' : '';
    if (isLossless) return '$c$bd$sr';
    final br = bitrateKbps != null && bitrateKbps! > 0 ? ' · $bitrateKbps kbps' : '';
    return '$c$br';
  }

  String get artistDisplay {
    final joined = artists.map((a) => a.name).where((n) => n.isNotEmpty).join(', ');
    if (joined.isNotEmpty) return joined;
    return subtitle.isNotEmpty ? subtitle : 'Unknown Artist';
  }

  String get displayArtist => artistDisplay;

  String? get artistId {
    for (final a in artists) {
      final clean = a.id?.trim();
      if (clean != null && clean.isNotEmpty) return clean;
    }
    return null;
  }

  String? bestThumbUrl({int size = 400}) => _pickBestThumbnailUrl(thumbnails, size: size);

  String? get thumbnailUrl => bestThumbUrl(size: 320);

  MusicItem copyWith({
    String? id,
    String? title,
    String? type,
    List<MusicRef>? artists,
    MusicRef? album,
    String? duration,
    int? durationSeconds,
    bool? explicit,
    String? subtitle,
    List<MusicThumbnail>? thumbnails,
    String? localAudioPath,
    String? audioCodec,
    int? sampleRateHz,
    int? bitDepth,
    int? bitrateKbps,
  }) {
    return MusicItem(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      artists: artists ?? this.artists,
      album: album ?? this.album,
      duration: duration ?? this.duration,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      explicit: explicit ?? this.explicit,
      subtitle: subtitle ?? this.subtitle,
      thumbnails: thumbnails ?? this.thumbnails,
      localAudioPath: localAudioPath ?? this.localAudioPath,
      audioCodec: audioCodec ?? this.audioCodec,
      sampleRateHz: sampleRateHz ?? this.sampleRateHz,
      bitDepth: bitDepth ?? this.bitDepth,
      bitrateKbps: bitrateKbps ?? this.bitrateKbps,
    );
  }

  factory MusicItem.fromJson(Map<String, dynamic> json) {
    final rawArtists = json['artists'];
    final parsedArtists = <MusicRef>[];
    if (rawArtists is List) {
      for (final a in rawArtists) {
        if (a is Map<String, dynamic>) {
          parsedArtists.add(MusicRef.fromJson(a));
        } else if (a is Map) {
          parsedArtists.add(MusicRef.fromJson(Map<String, dynamic>.from(a)));
        } else if (a != null && a.toString().trim().isNotEmpty) {
          parsedArtists.add(MusicRef(name: a.toString().trim()));
        }
      }
    }

    MusicRef? parsedAlbum;
    final rawAlbum = json['album'];
    if (rawAlbum is Map<String, dynamic>) {
      parsedAlbum = MusicRef.fromJson(rawAlbum);
    } else if (rawAlbum is Map) {
      parsedAlbum = MusicRef.fromJson(Map<String, dynamic>.from(rawAlbum));
    }

    final rawThumbs = json['thumbnails'];
    final parsedThumbs = <MusicThumbnail>[];
    if (rawThumbs is List) {
      for (final t in rawThumbs) {
        if (t is Map<String, dynamic>) {
          parsedThumbs.add(MusicThumbnail.fromJson(t));
        } else if (t is Map) {
          parsedThumbs.add(MusicThumbnail.fromJson(Map<String, dynamic>.from(t)));
        }
      }
    }

    return MusicItem(
      id: (json['id'] ?? json['videoId'] ?? '').toString(),
      title: (json['title'] ?? json['name'] ?? 'Untitled').toString(),
      type: (json['type'] ?? 'song').toString().toLowerCase(),
      artists: parsedArtists,
      album: parsedAlbum,
      duration: json['duration']?.toString(),
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      explicit: json['explicit'] == true,
      subtitle: (json['subtitle'] ?? '').toString(),
      thumbnails: parsedThumbs,
      localAudioPath: json['localAudioPath']?.toString(),
      audioCodec: json['audioCodec']?.toString(),
      sampleRateHz: (json['sampleRateHz'] as num?)?.toInt(),
      bitDepth: (json['bitDepth'] as num?)?.toInt(),
      bitrateKbps: (json['bitrateKbps'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'artists': artists.map((a) => a.toJson()).toList(),
        if (album != null) 'album': album!.toJson(),
        if (duration != null) 'duration': duration,
        if (durationSeconds != null) 'durationSeconds': durationSeconds,
        'explicit': explicit,
        'subtitle': subtitle,
        'thumbnails': thumbnails.map((t) => t.toJson()).toList(),
        if (localAudioPath != null) 'localAudioPath': localAudioPath,
        if (audioCodec != null) 'audioCodec': audioCodec,
        if (sampleRateHz != null) 'sampleRateHz': sampleRateHz,
        if (bitDepth != null) 'bitDepth': bitDepth,
        if (bitrateKbps != null) 'bitrateKbps': bitrateKbps,
      };
}

List<MusicItem> _parseMusicItemList(dynamic raw) {
  if (raw is! List) return const [];
  final out = <MusicItem>[];
  for (final entry in raw) {
    if (entry is Map<String, dynamic>) {
      final item = MusicItem.fromJson(entry);
      if (item.id.isNotEmpty) out.add(item);
    } else if (entry is Map) {
      final item = MusicItem.fromJson(Map<String, dynamic>.from(entry));
      if (item.id.isNotEmpty) out.add(item);
    }
  }
  return out;
}

class MusicSection {
  final String title;
  final List<MusicItem> items;
  final String? continuation;

  const MusicSection({
    required this.title,
    this.items = const [],
    this.continuation,
  });

  factory MusicSection.fromJson(Map<String, dynamic> json) {
    return MusicSection(
      title: (json['title'] ?? '').toString(),
      items: _parseMusicItemList(json['items']),
      continuation: json['continuation']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'items': items.map((e) => e.toJson()).toList(),
        if (continuation != null) 'continuation': continuation,
      };
}

class MusicMood {
  final String name;
  final String browseId;
  final String params;

  const MusicMood({
    required this.name,
    required this.browseId,
    required this.params,
  });

  factory MusicMood.fromJson(Map<String, dynamic> json) {
    return MusicMood(
      name: (json['name'] ?? json['title'] ?? 'Mood').toString(),
      browseId: (json['browseId'] ?? '').toString(),
      params: (json['params'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'browseId': browseId,
        'params': params,
      };
}

class SearchResponseModel {
  final MusicItem? topResult;
  final List<MusicItem> results;
  final String? continuation;

  const SearchResponseModel({
    this.topResult,
    this.results = const [],
    this.continuation,
  });

  factory SearchResponseModel.fromJson(Map<String, dynamic> json) {
    MusicItem? top;
    final rawTop = json['topResult'];
    if (rawTop is Map<String, dynamic>) {
      final parsed = MusicItem.fromJson(rawTop);
      if (parsed.id.isNotEmpty) top = parsed;
    } else if (rawTop is Map) {
      final parsed = MusicItem.fromJson(Map<String, dynamic>.from(rawTop));
      if (parsed.id.isNotEmpty) top = parsed;
    }
    return SearchResponseModel(
      topResult: top,
      results: _parseMusicItemList(json['results']),
      continuation: json['continuation']?.toString(),
    );
  }
}

class MusicArtistDetail {
  final String id;
  final String name;
  final String description;
  final String? subscribers;
  final List<MusicThumbnail> thumbnails;
  final List<MusicSection> sections;

  const MusicArtistDetail({
    required this.id,
    required this.name,
    this.description = '',
    this.subscribers,
    this.thumbnails = const [],
    this.sections = const [],
  });

  String? bestThumbUrl({int size = 600}) => _pickBestThumbnailUrl(thumbnails, size: size);

  MusicItem toMusicItem() => MusicItem(
        id: id,
        title: name,
        type: 'artist',
        subtitle: subscribers ?? 'Artist',
        thumbnails: thumbnails,
      );

  factory MusicArtistDetail.fromJson(Map<String, dynamic> json) {
    final rawThumbs = json['thumbnails'];
    final thumbs = <MusicThumbnail>[];
    if (rawThumbs is List) {
      for (final t in rawThumbs) {
        if (t is Map) thumbs.add(MusicThumbnail.fromJson(Map<String, dynamic>.from(t)));
      }
    }
    final rawSections = json['sections'];
    final sections = <MusicSection>[];
    if (rawSections is List) {
      for (final s in rawSections) {
        if (s is Map) {
          final sec = MusicSection.fromJson(Map<String, dynamic>.from(s));
          if (sec.items.isNotEmpty) sections.add(sec);
        }
      }
    }
    return MusicArtistDetail(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? json['title'] ?? 'Artist').toString(),
      description: (json['description'] ?? '').toString(),
      subscribers: json['subscribers']?.toString(),
      thumbnails: thumbs,
      sections: sections,
    );
  }
}

class MusicAlbumDetail {
  final String id;
  final String type;
  final String title;
  final int? year;
  final int? trackCount;
  final String? duration;
  final String description;
  final List<MusicRef> artists;
  final List<MusicThumbnail> thumbnails;
  final List<MusicItem> tracks;
  final List<MusicSection> sections;
  final String? continuation;

  const MusicAlbumDetail({
    required this.id,
    this.type = 'album',
    required this.title,
    this.year,
    this.trackCount,
    this.duration,
    this.description = '',
    this.artists = const [],
    this.thumbnails = const [],
    this.tracks = const [],
    this.sections = const [],
    this.continuation,
  });

  String? bestThumbUrl({int size = 600}) => _pickBestThumbnailUrl(thumbnails, size: size);

  MusicItem toMusicItem() => MusicItem(
        id: id,
        title: title,
        type: type,
        artists: artists,
        duration: duration,
        subtitle: artists.map((a) => a.name).join(', '),
        thumbnails: thumbnails,
      );

  factory MusicAlbumDetail.fromJson(Map<String, dynamic> json) {
    final rawArtists = json['artists'];
    final artists = <MusicRef>[];
    if (rawArtists is List) {
      for (final a in rawArtists) {
        if (a is Map) artists.add(MusicRef.fromJson(Map<String, dynamic>.from(a)));
      }
    }
    final rawThumbs = json['thumbnails'];
    final thumbs = <MusicThumbnail>[];
    if (rawThumbs is List) {
      for (final t in rawThumbs) {
        if (t is Map) thumbs.add(MusicThumbnail.fromJson(Map<String, dynamic>.from(t)));
      }
    }
    final rawSections = json['sections'];
    final sections = <MusicSection>[];
    if (rawSections is List) {
      for (final s in rawSections) {
        if (s is Map) sections.add(MusicSection.fromJson(Map<String, dynamic>.from(s)));
      }
    }
    return MusicAlbumDetail(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'album').toString(),
      title: (json['title'] ?? 'Album').toString(),
      year: (json['year'] as num?)?.toInt(),
      trackCount: (json['trackCount'] as num?)?.toInt(),
      duration: json['duration']?.toString(),
      description: (json['description'] ?? '').toString(),
      artists: artists,
      thumbnails: thumbs,
      tracks: _parseMusicItemList(json['tracks']),
      sections: sections,
      continuation: json['continuation']?.toString(),
    );
  }
}

class MusicPlaylistDetail {
  final String id;
  final String title;
  final String? author;
  final String? duration;
  final int? trackCount;
  final String description;
  final List<MusicThumbnail> thumbnails;
  final List<MusicItem> tracks;
  final String? continuation;

  const MusicPlaylistDetail({
    required this.id,
    required this.title,
    this.author,
    this.duration,
    this.trackCount,
    this.description = '',
    this.thumbnails = const [],
    this.tracks = const [],
    this.continuation,
  });

  String? bestThumbUrl({int size = 600}) => _pickBestThumbnailUrl(thumbnails, size: size);

  MusicItem toMusicItem() => MusicItem(
        id: id,
        title: title,
        type: 'playlist',
        duration: duration,
        subtitle: author ?? '${tracks.length} songs',
        thumbnails: thumbnails,
      );

  factory MusicPlaylistDetail.fromJson(Map<String, dynamic> json) {
    final rawThumbs = json['thumbnails'];
    final thumbs = <MusicThumbnail>[];
    if (rawThumbs is List) {
      for (final t in rawThumbs) {
        if (t is Map) thumbs.add(MusicThumbnail.fromJson(Map<String, dynamic>.from(t)));
      }
    }
    return MusicPlaylistDetail(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Playlist').toString(),
      author: json['author']?.toString(),
      duration: json['duration']?.toString(),
      trackCount: (json['trackCount'] as num?)?.toInt(),
      description: (json['description'] ?? '').toString(),
      thumbnails: thumbs,
      tracks: _parseMusicItemList(json['tracks']),
      continuation: json['continuation']?.toString(),
    );
  }
}

class LyricLine {
  final int? timeMs;
  final String text;
  final String? romanized;
  final String? translated;

  const LyricLine({
    this.timeMs,
    required this.text,
    this.romanized,
    this.translated,
  });

  LyricLine copyWith({
    int? timeMs,
    String? text,
    String? romanized,
    String? translated,
  }) {
    return LyricLine(
      timeMs: timeMs ?? this.timeMs,
      text: text ?? this.text,
      romanized: romanized ?? this.romanized,
      translated: translated ?? this.translated,
    );
  }

  factory LyricLine.fromJson(Map<String, dynamic> json) {
    return LyricLine(
      timeMs: (json['timeMs'] as num?)?.toInt(),
      text: (json['text'] ?? '').toString(),
      romanized: json['romanized']?.toString(),
      translated: json['translated']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (timeMs != null) 'timeMs': timeMs,
        'text': text,
        if (romanized != null) 'romanized': romanized,
        if (translated != null) 'translated': translated,
      };
}

class LyricsResult {
  final String id;
  final bool synced;
  final List<LyricLine> lines;
  final String? plain;
  final String? source;

  const LyricsResult({
    this.id = '',
    this.synced = false,
    this.lines = const [],
    this.plain,
    this.source,
  });

  LyricsResult copyWith({
    String? id,
    bool? synced,
    List<LyricLine>? lines,
    String? plain,
    String? source,
  }) {
    return LyricsResult(
      id: id ?? this.id,
      synced: synced ?? this.synced,
      lines: lines ?? this.lines,
      plain: plain ?? this.plain,
      source: source ?? this.source,
    );
  }

  factory LyricsResult.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'];
    final parsedLines = <LyricLine>[];
    if (rawLines is List) {
      for (final l in rawLines) {
        if (l is Map) {
          final item = LyricLine.fromJson(Map<String, dynamic>.from(l));
          if (item.text.trim().isNotEmpty) parsedLines.add(item);
        } else if (l is String && l.trim().isNotEmpty) {
          parsedLines.add(LyricLine(text: l.trim()));
        }
      }
    }
    if (parsedLines.isEmpty && json['plain'] is String) {
      for (final line in (json['plain'] as String).split(RegExp(r'\r?\n'))) {
        if (line.trim().isNotEmpty) {
          parsedLines.add(LyricLine(text: line.trim()));
        }
      }
    }
    return LyricsResult(
      id: (json['id'] ?? '').toString(),
      synced: json['synced'] == true,
      lines: parsedLines,
      plain: json['plain']?.toString(),
      source: json['source']?.toString(),
    );
  }
}

class MusicSongDetail {
  final String id;
  final String title;
  final List<MusicRef> artists;
  final MusicRef? album;
  final int? durationSeconds;
  final List<MusicThumbnail> thumbnails;
  final LyricsResult? lyrics;
  final List<MusicItem> related;
  final List<MusicItem> upNext;

  const MusicSongDetail({
    required this.id,
    required this.title,
    this.artists = const [],
    this.album,
    this.durationSeconds,
    this.thumbnails = const [],
    this.lyrics,
    this.related = const [],
    this.upNext = const [],
  });

  factory MusicSongDetail.fromJson(Map<String, dynamic> json) {
    final rawArtists = json['artists'];
    final artists = <MusicRef>[];
    if (rawArtists is List) {
      for (final a in rawArtists) {
        if (a is Map) artists.add(MusicRef.fromJson(Map<String, dynamic>.from(a)));
      }
    }
    MusicRef? album;
    if (json['album'] is Map) {
      album = MusicRef.fromJson(Map<String, dynamic>.from(json['album'] as Map));
    }
    final rawThumbs = json['thumbnails'];
    final thumbs = <MusicThumbnail>[];
    if (rawThumbs is List) {
      for (final t in rawThumbs) {
        if (t is Map) thumbs.add(MusicThumbnail.fromJson(Map<String, dynamic>.from(t)));
      }
    }
    LyricsResult? lyrics;
    if (json['lyrics'] is Map) {
      lyrics = LyricsResult.fromJson(Map<String, dynamic>.from(json['lyrics'] as Map));
    }
    return MusicSongDetail(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      artists: artists,
      album: album,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt(),
      thumbnails: thumbs,
      lyrics: lyrics,
      related: _parseMusicItemList(json['related']),
      upNext: _parseMusicItemList(json['upNext']),
    );
  }
}

class UserPlaylist {
  final String id;
  final String name;
  final List<MusicItem> tracks;

  const UserPlaylist({
    required this.id,
    required this.name,
    this.tracks = const [],
  });

  UserPlaylist copyWith({
    String? id,
    String? name,
    List<MusicItem>? tracks,
  }) {
    return UserPlaylist(
      id: id ?? this.id,
      name: name ?? this.name,
      tracks: tracks ?? this.tracks,
    );
  }

  factory UserPlaylist.fromJson(Map<String, dynamic> json) {
    return UserPlaylist(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Playlist').toString(),
      tracks: _parseMusicItemList(json['tracks']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };
}

class AuthUser {
  final String id;
  final String name;
  final String username;
  final String email;
  final String picture;
  final bool showStatsInProfile;
  final String? createdAt;
  final bool isGuest;

  const AuthUser({
    required this.id,
    required this.name,
    this.username = '',
    this.email = '',
    this.picture = '',
    this.showStatsInProfile = true,
    this.createdAt,
    this.isGuest = false,
  });

  String get displayName => name;

  String get handle => username.trim().isNotEmpty ? '@${username.trim()}' : '';

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
  }

  AuthUser copyWith({
    String? id,
    String? name,
    String? username,
    String? email,
    String? picture,
    bool? showStatsInProfile,
    String? createdAt,
    bool? isGuest,
  }) {
    return AuthUser(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      picture: picture ?? this.picture,
      showStatsInProfile: showStatsInProfile ?? this.showStatsInProfile,
      createdAt: createdAt ?? this.createdAt,
      isGuest: isGuest ?? this.isGuest,
    );
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Pendengar').toString(),
      username: (json['username'] ?? '').toString().trim().toLowerCase(),
      email: (json['email'] ?? '').toString(),
      picture: (json['picture'] ?? '').toString(),
      showStatsInProfile: json['showStatsInProfile'] != false,
      createdAt: json['createdAt']?.toString(),
      isGuest: json['isGuest'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'email': email,
        'picture': picture,
        'showStatsInProfile': showStatsInProfile,
        if (createdAt != null) 'createdAt': createdAt,
        'isGuest': isGuest,
      };
}

class AuthStatus {
  final bool googleOAuthConfigured;
  final String? callbackUrl;

  const AuthStatus({
    this.googleOAuthConfigured = false,
    this.callbackUrl,
  });

  factory AuthStatus.fromJson(Map<String, dynamic> json) {
    return AuthStatus(
      googleOAuthConfigured: json['googleOAuthConfigured'] == true,
      callbackUrl: json['callbackUrl']?.toString(),
    );
  }
}

class CloudLibrarySnapshot {
  final List<MusicItem> likedSongs;
  final List<UserPlaylist> playlists;
  final List<MusicItem> followedArtists;
  final List<MusicItem> savedAlbums;
  final List<MusicItem> savedPlaylists;
  final List<MusicItem> recentlyPlayed;
  final List<MusicItem> pinnedSpeedDial;
  final Map<String, int> playCounts;
  final Map<String, dynamic>? streakData;
  final String? updatedAt;

  const CloudLibrarySnapshot({
    this.likedSongs = const [],
    this.playlists = const [],
    this.followedArtists = const [],
    this.savedAlbums = const [],
    this.savedPlaylists = const [],
    this.recentlyPlayed = const [],
    this.pinnedSpeedDial = const [],
    this.playCounts = const {},
    this.streakData,
    this.updatedAt,
  });

  factory CloudLibrarySnapshot.fromJson(Map<String, dynamic> json) {
    final rawPlaylists = json['playlists'];
    final playlists = <UserPlaylist>[];
    if (rawPlaylists is List) {
      for (final p in rawPlaylists) {
        if (p is Map) {
          playlists.add(UserPlaylist.fromJson(Map<String, dynamic>.from(p)));
        }
      }
    }
    final rawCounts = json['playCounts'];
    final counts = <String, int>{};
    if (rawCounts is Map) {
      rawCounts.forEach((k, v) {
        counts[k.toString()] = (v as num?)?.toInt() ?? 1;
      });
    }
    final rawStreak = json['streakData'];
    return CloudLibrarySnapshot(
      likedSongs: _parseMusicItemList(json['likedSongs']),
      playlists: playlists,
      followedArtists: _parseMusicItemList(json['followedArtists']),
      savedAlbums: _parseMusicItemList(json['savedAlbums']),
      savedPlaylists: _parseMusicItemList(json['savedPlaylists']),
      recentlyPlayed: _parseMusicItemList(json['recentlyPlayed']),
      pinnedSpeedDial: _parseMusicItemList(json['pinnedSpeedDial']),
      playCounts: counts,
      streakData: rawStreak is Map ? Map<String, dynamic>.from(rawStreak) : null,
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}

class PublicProfileTrackStat {
  final String id;
  final String title;
  final String artist;
  final String thumbnailUrl;
  final int plays;

  const PublicProfileTrackStat({
    required this.id,
    required this.title,
    required this.artist,
    this.thumbnailUrl = '',
    this.plays = 1,
  });

  factory PublicProfileTrackStat.fromJson(Map<String, dynamic> json) {
    return PublicProfileTrackStat(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Lagu').toString(),
      artist: (json['artist'] ?? '').toString(),
      thumbnailUrl: (json['thumbnailUrl'] ?? '').toString(),
      plays: (json['plays'] as num?)?.toInt() ??
          (json['playCount'] as num?)?.toInt() ??
          1,
    );
  }
}

class PublicProfileArtistStat {
  final String id;
  final String name;
  final String thumbnailUrl;
  final int plays;

  const PublicProfileArtistStat({
    required this.id,
    required this.name,
    this.thumbnailUrl = '',
    this.plays = 1,
  });

  factory PublicProfileArtistStat.fromJson(Map<String, dynamic> json) {
    return PublicProfileArtistStat(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Artis').toString(),
      thumbnailUrl: (json['thumbnailUrl'] ?? '').toString(),
      plays: (json['plays'] as num?)?.toInt() ??
          (json['playCount'] as num?)?.toInt() ??
          1,
    );
  }
}

class PublicProfileStats {
  final int streakDays;
  final int longestStreak;
  final int totalActiveDays;
  final int last30Minutes;
  final int totalMinutes;
  final int totalPlays;
  final List<PublicProfileTrackStat> topTracks;
  final List<PublicProfileArtistStat> topArtists;

  const PublicProfileStats({
    this.streakDays = 1,
    this.longestStreak = 1,
    this.totalActiveDays = 1,
    this.last30Minutes = 0,
    this.totalMinutes = 0,
    this.totalPlays = 0,
    this.topTracks = const [],
    this.topArtists = const [],
  });

  factory PublicProfileStats.fromJson(Map<String, dynamic> json) {
    final rawTracks = json['topTracks'];
    final tracks = <PublicProfileTrackStat>[];
    if (rawTracks is List) {
      for (final item in rawTracks) {
        if (item is Map) {
          tracks.add(PublicProfileTrackStat.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    final rawArtists = json['topArtists'];
    final artists = <PublicProfileArtistStat>[];
    if (rawArtists is List) {
      for (final item in rawArtists) {
        if (item is Map) {
          artists.add(PublicProfileArtistStat.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    final streak = (json['streakDays'] as num?)?.toInt() ??
        (json['currentStreak'] as num?)?.toInt() ??
        1;
    final mins = (json['last30Minutes'] as num?)?.toInt() ??
        (json['totalMinutes'] as num?)?.toInt() ??
        (json['totalListeningMinutes'] as num?)?.toInt() ??
        0;
    return PublicProfileStats(
      streakDays: streak,
      longestStreak: (json['longestStreak'] as num?)?.toInt() ?? streak,
      totalActiveDays: (json['totalActiveDays'] as num?)?.toInt() ?? 1,
      last30Minutes: mins,
      totalMinutes: (json['totalMinutes'] as num?)?.toInt() ?? mins,
      totalPlays: (json['totalPlays'] as num?)?.toInt() ?? 0,
      topTracks: tracks,
      topArtists: artists,
    );
  }
}

class PublicUserProfile {
  final String id;
  final String name;
  final String username;
  final String picture;
  final String createdAt;
  final bool showStatsInProfile;
  final PublicProfileStats? stats;

  const PublicUserProfile({
    required this.id,
    required this.name,
    this.username = '',
    this.picture = '',
    this.createdAt = '',
    this.showStatsInProfile = true,
    this.stats,
  });

  factory PublicUserProfile.fromJson(Map<String, dynamic> json) {
    final rawStats = json['stats'];
    return PublicUserProfile(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Pendengar').toString(),
      username: (json['username'] ?? '').toString(),
      picture: (json['picture'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      showStatsInProfile: json['showStatsInProfile'] != false,
      stats: rawStats is Map
          ? PublicProfileStats.fromJson(Map<String, dynamic>.from(rawStats))
          : null,
    );
  }
}

class PcSyncPairInfo {
  final String code;
  final String qrUri;
  final String expiresAt;
  final bool claimed;

  const PcSyncPairInfo({
    required this.code,
    required this.qrUri,
    this.expiresAt = '',
    this.claimed = false,
  });

  factory PcSyncPairInfo.fromJson(Map<String, dynamic> json) {
    return PcSyncPairInfo(
      code: (json['code'] ?? '').toString(),
      qrUri: (json['qrUri'] ?? json['qrPayload'] ?? '').toString(),
      expiresAt: (json['expiresAt'] ?? '').toString(),
      claimed: json['claimed'] == true || json['status'] == 'linked',
    );
  }
}

class ServerNotificationItem {
  final String id;
  final String type;
  final String title;
  final String body;
  final String version;
  final int buildCode;
  final String apkUrl;
  final String roomCode;
  final String createdAt;
  final int createdAtMs;

  const ServerNotificationItem({
    required this.id,
    this.type = 'announcement',
    required this.title,
    this.body = '',
    this.version = '',
    this.buildCode = 0,
    this.apkUrl = '',
    this.roomCode = '',
    this.createdAt = '',
    this.createdAtMs = 0,
  });

  factory ServerNotificationItem.fromJson(Map<String, dynamic> json) {
    return ServerNotificationItem(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'announcement').toString(),
      title: (json['title'] ?? 'Archys Music').toString(),
      body: (json['body'] ?? '').toString(),
      version: (json['version'] ?? '').toString(),
      buildCode: (json['buildCode'] as num?)?.toInt() ?? 0,
      apkUrl: (json['apkUrl'] ?? '').toString(),
      roomCode: (json['roomCode'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class AppUpdateInfo {
  final String latestVersion;
  final int latestBuildCode;
  final String apkUrl;
  final String title;
  final String message;
  final bool forceUpdate;
  final bool announcementEnabled;
  final String announcementTitle;
  final String announcementMessage;
  final String? updatedAt;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuildCode,
    this.apkUrl = '',
    this.title = '',
    this.message = '',
    this.forceUpdate = false,
    this.announcementEnabled = false,
    this.announcementTitle = '',
    this.announcementMessage = '',
    this.updatedAt,
  });

  bool get hasSafeApkUrl {
    if (apkUrl.isEmpty) return false;
    final uri = Uri.tryParse(apkUrl);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'https' || uri.scheme == 'http';
  }

  bool isUpdateAvailable(int currentBuildCode, String currentVersion) {
    if (latestBuildCode > currentBuildCode) return true;
    return _compareSemver(latestVersion, currentVersion) > 0;
  }

  static int _compareSemver(String a, String b) {
    List<int> parse(String s) {
      final clean = s.split('-').first.split('+').first.trim();
      final parts = clean.split('.');
      return List<int>.generate(
        3,
        (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
      );
    }

    final pa = parse(a);
    final pb = parse(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      latestVersion: (json['latestVersion'] ?? '5.0.0').toString().trim(),
      latestBuildCode: (json['latestBuildCode'] as num?)?.toInt() ?? 500,
      apkUrl: (json['apkUrl'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      message: (json['message'] ?? '').toString().trim(),
      forceUpdate: json['forceUpdate'] == true,
      announcementEnabled: json['announcementEnabled'] == true,
      announcementTitle: (json['announcementTitle'] ?? '').toString().trim(),
      announcementMessage: (json['announcementMessage'] ?? '').toString().trim(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }
}

class ListenTogetherMember {
  final String id;
  final String name;
  final String username;
  final String picture;
  final bool isHost;

  const ListenTogetherMember({
    this.id = '',
    required this.name,
    this.username = '',
    this.picture = '',
    this.isHost = false,
  });

  factory ListenTogetherMember.fromJson(Map<String, dynamic> json) {
    return ListenTogetherMember(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Pendengar').toString(),
      username: (json['username'] ?? '').toString(),
      picture: (json['picture'] ?? '').toString(),
      isHost: json['isHost'] == true,
    );
  }
}

class ListenTogetherRequestItem {
  final String id;
  final MusicItem track;
  final String requestedBy;
  final String requestedUsername;
  final int createdAtMs;

  const ListenTogetherRequestItem({
    required this.id,
    required this.track,
    required this.requestedBy,
    this.requestedUsername = '',
    this.createdAtMs = 0,
  });

  factory ListenTogetherRequestItem.fromJson(Map<String, dynamic> json) {
    final rawTrack = json['track'];
    return ListenTogetherRequestItem(
      id: (json['id'] ?? '').toString(),
      track: rawTrack is Map
          ? MusicItem.fromJson(Map<String, dynamic>.from(rawTrack))
          : const MusicItem(id: '', title: 'Lagu'),
      requestedBy: (json['requestedBy'] ?? 'Pendengar').toString(),
      requestedUsername: (json['requestedUsername'] ?? '').toString(),
      createdAtMs: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

Map<String, List<String>> _parseReactionsMap(dynamic raw) {
  final out = <String, List<String>>{};
  if (raw is! Map) return out;
  raw.forEach((key, val) {
    final emoji = key?.toString().trim() ?? '';
    if (emoji.isNotEmpty && val is List) {
      final ids = val
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
      if (ids.isNotEmpty) out[emoji] = ids;
    }
  });
  return out;
}

class GlobalChatPinnedNote {
  final String title;
  final String text;
  final int updatedAtMs;

  const GlobalChatPinnedNote({
    required this.title,
    required this.text,
    this.updatedAtMs = 0,
  });

  factory GlobalChatPinnedNote.fromJson(Map<String, dynamic> json) {
    return GlobalChatPinnedNote(
      title: (json['title'] ?? 'Sorotan Komunitas').toString(),
      text: (json['text'] ?? '').toString(),
      updatedAtMs: (json['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class ListenTogetherChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String senderUsername;
  final String senderPicture;
  final String text;
  final String type;
  final MusicItem? track;
  final GlobalChatReply? replyTo;
  final Map<String, List<String>> reactions;
  final int createdAtMs;

  const ListenTogetherChatMessage({
    required this.id,
    this.senderId = '',
    required this.senderName,
    this.senderUsername = '',
    this.senderPicture = '',
    required this.text,
    this.type = 'text',
    this.track,
    this.replyTo,
    this.reactions = const {},
    this.createdAtMs = 0,
  });

  factory ListenTogetherChatMessage.fromJson(Map<String, dynamic> json) {
    final rawTrack = json['track'];
    final rawReply = json['replyTo'];
    return ListenTogetherChatMessage(
      id: (json['id'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderName: (json['senderName'] ?? 'Pendengar').toString(),
      senderUsername: (json['senderUsername'] ?? '').toString(),
      senderPicture: (json['senderPicture'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      type: (json['type'] ?? 'text').toString(),
      track: rawTrack is Map
          ? MusicItem.fromJson(Map<String, dynamic>.from(rawTrack))
          : null,
      replyTo: rawReply is Map
          ? GlobalChatReply.fromJson(Map<String, dynamic>.from(rawReply))
          : null,
      reactions: _parseReactionsMap(json['reactions']),
      createdAtMs: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class GlobalChatReply {
  final String id;
  final String senderName;
  final String text;

  const GlobalChatReply({
    required this.id,
    required this.senderName,
    required this.text,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'text': text,
      };

  factory GlobalChatReply.fromJson(Map<String, dynamic> json) {
    return GlobalChatReply(
      id: (json['id'] ?? '').toString(),
      senderName: (json['senderName'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
    );
  }
}

class GlobalChatRoomInvite {
  final String roomCode;
  final String roomName;
  final String hostUsername;
  final String trackTitle;
  final String trackArtist;
  final String trackThumb;
  final int memberCount;

  const GlobalChatRoomInvite({
    required this.roomCode,
    required this.roomName,
    this.hostUsername = '',
    this.trackTitle = '',
    this.trackArtist = '',
    this.trackThumb = '',
    this.memberCount = 1,
  });

  Map<String, dynamic> toJson() => {
        'roomCode': roomCode,
        'roomName': roomName,
        'hostUsername': hostUsername,
        'trackTitle': trackTitle,
        'trackArtist': trackArtist,
        'trackThumb': trackThumb,
        'memberCount': memberCount,
      };

  factory GlobalChatRoomInvite.fromJson(Map<String, dynamic> json) {
    return GlobalChatRoomInvite(
      roomCode: (json['roomCode'] ?? '').toString(),
      roomName: (json['roomName'] ?? '').toString(),
      hostUsername: (json['hostUsername'] ?? '').toString(),
      trackTitle: (json['trackTitle'] ?? '').toString(),
      trackArtist: (json['trackArtist'] ?? '').toString(),
      trackThumb: (json['trackThumb'] ?? '').toString(),
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 1,
    );
  }
}

class GlobalChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String senderUsername;
  final String senderPicture;
  final String type;
  final String text;
  final GlobalChatReply? replyTo;
  final GlobalChatRoomInvite? roomInvite;
  final MusicItem? track;
  final Map<String, List<String>> reactions;
  final int createdAtMs;

  const GlobalChatMessage({
    required this.id,
    this.senderId = '',
    required this.senderName,
    this.senderUsername = '',
    this.senderPicture = '',
    this.type = 'text',
    this.text = '',
    this.replyTo,
    this.roomInvite,
    this.track,
    this.reactions = const {},
    this.createdAtMs = 0,
  });

  factory GlobalChatMessage.fromJson(Map<String, dynamic> json) {
    final rawReply = json['replyTo'];
    final rawInvite = json['roomInvite'];
    final rawTrack = json['track'];
    return GlobalChatMessage(
      id: (json['id'] ?? '').toString(),
      senderId: (json['senderId'] ?? '').toString(),
      senderName: (json['senderName'] ?? 'Pendengar').toString(),
      senderUsername: (json['senderUsername'] ?? '').toString(),
      senderPicture: (json['senderPicture'] ?? '').toString(),
      type: (json['type'] ?? 'text').toString(),
      text: (json['text'] ?? '').toString(),
      replyTo: rawReply is Map
          ? GlobalChatReply.fromJson(Map<String, dynamic>.from(rawReply))
          : null,
      roomInvite: rawInvite is Map
          ? GlobalChatRoomInvite.fromJson(Map<String, dynamic>.from(rawInvite))
          : null,
      track: rawTrack is Map
          ? MusicItem.fromJson(Map<String, dynamic>.from(rawTrack))
          : null,
      reactions: _parseReactionsMap(json['reactions']),
      createdAtMs: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class ListenTogetherRoom {
  final String roomCode;
  final String name;
  final String hostToken;
  final String hostId;
  final String hostName;
  final String hostUsername;
  final bool isPublic;
  final bool allowAllControl;
  final bool allowRequests;
  final int memberCount;
  final List<String> members;
  final List<ListenTogetherMember> memberProfiles;
  final MusicItem? currentTrack;
  final List<MusicItem> queue;
  final int queueCount;
  final List<ListenTogetherRequestItem> requests;
  final List<ListenTogetherChatMessage> messages;
  final bool isPlaying;
  final int positionMs;
  final int updatedAtMs;

  const ListenTogetherRoom({
    required this.roomCode,
    this.name = '',
    this.hostToken = '',
    this.hostId = '',
    this.hostName = 'Host',
    this.hostUsername = '',
    this.isPublic = false,
    this.allowAllControl = false,
    this.allowRequests = true,
    this.memberCount = 1,
    this.members = const [],
    this.memberProfiles = const [],
    this.currentTrack,
    this.queue = const [],
    this.queueCount = 0,
    this.requests = const [],
    this.messages = const [],
    this.isPlaying = false,
    this.positionMs = 0,
    this.updatedAtMs = 0,
  });

  String get effectiveName =>
      name.trim().isNotEmpty ? name.trim() : 'Ruang $hostName';

  factory ListenTogetherRoom.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'];
    final members = <String>[];
    if (rawMembers is List) {
      for (final m in rawMembers) {
        if (m != null && m.toString().trim().isNotEmpty) {
          members.add(m.toString().trim());
        }
      }
    }
    final rawProfiles = json['memberProfiles'];
    final memberProfiles = <ListenTogetherMember>[];
    if (rawProfiles is List) {
      for (final p in rawProfiles) {
        if (p is Map) {
          memberProfiles.add(
            ListenTogetherMember.fromJson(Map<String, dynamic>.from(p)),
          );
        }
      }
    }
    final rawReqs = json['requests'];
    final requests = <ListenTogetherRequestItem>[];
    if (rawReqs is List) {
      for (final r in rawReqs) {
        if (r is Map) {
          requests.add(
            ListenTogetherRequestItem.fromJson(Map<String, dynamic>.from(r)),
          );
        }
      }
    }
    final rawMsgs = json['messages'];
    final messages = <ListenTogetherChatMessage>[];
    if (rawMsgs is List) {
      for (final msg in rawMsgs) {
        if (msg is Map) {
          messages.add(
            ListenTogetherChatMessage.fromJson(Map<String, dynamic>.from(msg)),
          );
        }
      }
    }
    MusicItem? track;
    if (json['track'] is Map) {
      track = MusicItem.fromJson(Map<String, dynamic>.from(json['track'] as Map));
    }
    final parsedQueue = _parseMusicItemList(json['queue']);
    return ListenTogetherRoom(
      roomCode: (json['roomCode'] ?? json['code'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      hostToken: (json['hostToken'] ?? '').toString(),
      hostId: (json['hostId'] ?? '').toString(),
      hostName: (json['hostName'] ?? 'Host').toString(),
      hostUsername: (json['hostUsername'] ?? '').toString(),
      isPublic: json['isPublic'] == true,
      allowAllControl: json['allowAllControl'] == true,
      allowRequests: json['allowRequests'] != false,
      memberCount: (json['memberCount'] as num?)?.toInt() ??
          (memberProfiles.isNotEmpty ? memberProfiles.length : members.length),
      members: members,
      memberProfiles: memberProfiles,
      currentTrack: track,
      queue: parsedQueue,
      queueCount: (json['queueCount'] as num?)?.toInt() ?? parsedQueue.length,
      requests: requests,
      messages: messages,
      isPlaying: json['isPlaying'] == true,
      positionMs: (json['positionMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (json['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class MusicApiException implements Exception {
  final String message;
  final int? statusCode;

  const MusicApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}
