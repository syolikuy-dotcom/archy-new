import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/music_models.dart';
import 'device_permissions_service.dart';

class LocalMusicState {
  final List<MusicItem> tracks;
  final bool loading;
  final bool permissionDenied;
  final bool hasScanned;
  final String filterCodec;
  final String query;

  const LocalMusicState({
    this.tracks = const [],
    this.loading = false,
    this.permissionDenied = false,
    this.hasScanned = false,
    this.filterCodec = 'all',
    this.query = '',
  });

  List<MusicItem> get filteredTracks {
    final q = query.trim().toLowerCase();
    return tracks.where((t) {
      if (filterCodec == 'lossless' && !t.isLossless) return false;
      if (filterCodec == 'hires' && !t.isHiRes) return false;
      if (filterCodec == 'mp3' && !(t.audioCodec ?? '').toUpperCase().contains('MP3')) {
        return false;
      }
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.artistDisplay.toLowerCase().contains(q) ||
          (t.album?.name.toLowerCase().contains(q) ?? false) ||
          (t.audioCodec?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  int get losslessCount => tracks.where((t) => t.isLossless).length;
  int get hiResCount => tracks.where((t) => t.isHiRes).length;

  LocalMusicState copyWith({
    List<MusicItem>? tracks,
    bool? loading,
    bool? permissionDenied,
    bool? hasScanned,
    String? filterCodec,
    String? query,
  }) {
    return LocalMusicState(
      tracks: tracks ?? this.tracks,
      loading: loading ?? this.loading,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      hasScanned: hasScanned ?? this.hasScanned,
      filterCodec: filterCodec ?? this.filterCodec,
      query: query ?? this.query,
    );
  }
}

class LocalMusicNotifier extends StateNotifier<LocalMusicState> {
  final Ref _ref;

  LocalMusicNotifier(this._ref) : super(const LocalMusicState());

  Future<void> scan({bool requestPermissionIfNeeded = false}) async {
    if (state.loading) return;
    state = state.copyWith(loading: true, permissionDenied: false);

    try {
      final permNotifier = _ref.read(devicePermissionsProvider.notifier);
      await permNotifier.refresh();
      var granted = _ref.read(devicePermissionsProvider).mediaAudioGranted;
      if (!granted && requestPermissionIfNeeded) {
        granted = await permNotifier.requestMediaAudio();
      }
      if (!granted) {
        state = state.copyWith(
          loading: false,
          permissionDenied: true,
          hasScanned: true,
        );
        return;
      }

      final raw = await permNotifier.scanLocalAudio();
      final parsed = <MusicItem>[];
      for (final row in raw) {
        final path = (row['path'] ?? '').toString().trim();
        if (path.isEmpty) continue;
        final durationSec = (row['durationSeconds'] as num?)?.toInt() ?? 0;
        final mins = durationSec ~/ 60;
        final secs = (durationSec % 60).toString().padLeft(2, '0');
        final artistName = (row['artist'] ?? 'Artis Lokal').toString();
        final albumName = (row['album'] ?? 'File Perangkat').toString();
        parsed.add(
          MusicItem(
            id: (row['id'] ?? path.hashCode.toString()).toString(),
            title: (row['title'] ?? 'Track Lokal').toString(),
            type: 'song',
            artists: [MusicRef(name: artistName)],
            album: MusicRef(name: albumName),
            duration: durationSec > 0 ? '$mins:$secs' : null,
            durationSeconds: durationSec > 0 ? durationSec : null,
            subtitle: artistName,
            localAudioPath: path,
            audioCodec: (row['codec'] ?? 'MP3').toString(),
            sampleRateHz: (row['sampleRateHz'] as num?)?.toInt(),
            bitDepth: (row['bitDepth'] as num?)?.toInt(),
            bitrateKbps: (row['bitrateKbps'] as num?)?.toInt(),
          ),
        );
      }

      state = state.copyWith(
        tracks: parsed,
        loading: false,
        permissionDenied: false,
        hasScanned: true,
      );
    } catch (_) {
      state = state.copyWith(
        loading: false,
        hasScanned: true,
      );
    }
  }

  void setFilterCodec(String filter) {
    state = state.copyWith(filterCodec: filter);
  }

  void setQuery(String query) {
    state = state.copyWith(query: query);
  }
}

final localMusicProvider =
    StateNotifierProvider<LocalMusicNotifier, LocalMusicState>((ref) {
  return LocalMusicNotifier(ref);
});
