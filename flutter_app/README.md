# Archys Music — 100% Open-Source Flutter Client (GNU GPL v3.0)

Archys Music is a transparent, tracker-free, open-source YouTube Music & local audiophile player built in Flutter by **wtf.w4n_** (Telegram `@Iwanlapar`), inspired by [Metrolist](https://github.com/metrolistgroup/metrolist).

- **100% Open-Source & Auditable**: Licensed under **GNU GPL v3.0**, with zero hidden trackers or closed telemetry.
- **Lossless & Hi-Res Local + Streaming Audio**: Plays device-local **FLAC**, **ALAC**, **WAV**, and **MP3** via Android `MediaStore` / `MediaExtractor` alongside maximum-bitrate YouTube Music Opus/AAC streams.
- **Bit-Perfect USB DAC**: Detects external USB Audio DACs and bypasses Android mixer resampling / DSP (`AudioMixerAttributes` on Android 14+).
- **Automix, Crossfade & Gapless Playback**: Configurable **0–12s crossfade**, automatic next-track gapless preloading, and BPM-matched DJ **Automix** transitions.
- **Syllable-Synced Lyrics & Translation**: Apple Music-style per-syllable luminous lyric sweep with AI translation and romanization support.
- **Real Hardware Equalizer & DSP**: 5-band Equalizer with custom presets, Preamp (0–12 dB), Bass Boost, and 3D Spatial Virtualizer bound to the active Android `AudioSession`.
- **Integrations**: Supports **Discord Rich Presence**, **Last.fm Scrobbling**, and **ListenBrainz** with credentials stored strictly locally on device.
- **Offline Downloads**: Download tracks for offline playback anywhere.

## Build Android APK

```bash
cd flutter_app
flutter pub get
flutter build apk --release
```

Output APK location: `build/app/outputs/flutter-apk/app-release.apk`
