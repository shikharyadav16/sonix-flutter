# Sonix — Modern Music Player App

Sonix (`v3.0.3+7`, Android ID `com.shikhar.sonix`) is a feature-rich music player built with Flutter. It blends fluid animations, dynamic ambient gradient lighting extracted from album artwork, real-time synchronized lyrics, 19 selectable player themes/editions, custom playlists, background downloads, and an offline wake-word voice assistant (`Jarvis`).

---

## Key Features

### 1. High-Fidelity Audio Streaming & Quality Settings

- **Selectable Bitrates**:
  - **Very High (320 kbps)** — Highest audio fidelity and rich bass.
  - **High (160 kbps)** — Balanced quality and data usage.
  - **Medium (96 kbps)** — Efficient streaming and data saver.
  - **Low (48 kbps)** — Minimal bandwidth usage for slow connections.
- **Smart Fallback**: When a requested bitrate is unavailable, Sonix prefers the nearest lower bitrate before exceeding a data-saving limit. Local/downloaded files always play directly from disk.
- **Persistent Preference**: Stored locally on device and applied automatically during playback.

### 2. Seamless Crossfade Playback

- **Equal-Power Crossfade**: Outgoing track fades out on a cosine curve while the incoming track fades in on a sine curve over a configurable window (default 8 seconds).
- **Silent Pre-Buffering**: The next track is fetched and pre-buffered up to 13 seconds before the current track ends (8 s crossfade + 5 s prefetch lead).
- **Dual Audio Pipeline**: Two independent `just_audio` players run in parallel for gapless transitions.
- **Graceful Manual Transitions**: Manual track switches apply a 350 ms fade-out to avoid clicks and pops.

### 3. Jarvis Offline Wake-Word & Voice Search (Android)

- **On-Device Wake Word**: Uses openWakeWord ONNX models (`embedding_model.onnx`, `melspectrogram.onnx`) running locally via `onnxruntime-android` inside `JarvisWakeWordService`.
- **Selectable Wake Phrases**: Choose between `Alexa`, `Hey Mycroft`, and `Hey Jarvis`, with configurable detection sensitivity.
- **Voice Command Flow**: Automatically listens after the wake word, plays bundled greeting/response audio prompts, parses natural queries (including Hindi/Hinglish suffixes like `bajao` / `चला दो`), and starts playback immediately.
- **Interactive Voice Sheet**: Also accessible from the UI microphone button with live waveform/pulse animation and quick command chips.

### 4. Themes & Player Editions (19 Styles)

- **19 Selectable Styles**: `Mono`, `Violet`, `Grove`, `Linen`, `Pulse`, `Orbit`, `Prism`, `Bloom`, `Encore`, `Vault`, `Backstage`, `Mulberry`, `Press`, `Catalog`, `Stereo`, `Flux`, `Live`, `Noir`, and `Sunset`.
- **Custom Visual Editions**: Distinct layouts, typography, corner radii, and accent palettes per style, with Dark, Light, and System theme modes.
- **Bundled Fonts**: `DMSans`, `Inter`, `Manrope`, `Montserrat`, `Outfit`, `PlusJakartaSans`, `Poppins` (default), `RobotoSlab`, and `SourceSans3` are bundled under `assets/fonts/`.

### 5. Personal Playlists & Library Management

- **Custom Playlists**: Create, rename, delete, and manage personal playlists with local persistence (`shared_preferences`).
- **Liked Songs**: Instant heart toggle with a dedicated Liked Songs view featuring Play All and Shuffle.
- **Playback History**: Automatically retains recently played tracks (default limit: 10).
- **Offline Songs Library**: Indexes local audio on Android via MediaStore with a recursive fallback scan and manual file picker import; excludes WhatsApp voice notes and `.opus` files.

### 6. Native Downloads

- **Android DownloadManager**: Enqueues high-quality audio downloads natively via a method channel so transfers continue in the background with system notifications even when Sonix is closed.
- **Cross-Platform Save**: Uses `file_picker` save dialogs on desktop/non-Android platforms.
- **Offline Integration**: Completed downloads are automatically registered in the offline library.

### 7. Synchronized Real-Time Lyrics

- **Dual-Source Resolution**: Queries LRCLIB first for timestamped synced lyrics, falling back to JioSaavn's `lyrics.getLyrics` endpoint.
- **Auto-Scroll & Seeking**: Smoothly tracks playback line by line; tap any lyric line to seek directly.
- **Scroll-Lock & Sync Pill**: Manual scrolling pauses auto-scroll with a one-tap pill to re-sync.

### 8. Dynamic Ambient Artwork & Fullscreen Player

- **Adaptive Ambient Glow**: Real-time palette extraction (`palette_generator`) drives animated radial gradient lighting around the player.
- **Fullscreen & Mini-Player**: Fullscreen player with artwork, scrubber, lyrics, and controls paired with a persistent mini-player bar.

### 9. Global Search & Queue Management

- **Instant Search**: Search songs, albums, artists, and playlists via JioSaavn's public API.
- **Smart Suggestions Queue**: Automatically fetches 15 related tracks when playing a single song.
- **Reorderable Up Next**: Drag to reorder upcoming tracks inside the Up Next sheet.
- **Song Options Menu**: Like/unlike, play with queue, download, add to playlist, open equalizer, or remove from playlist.

### 10. Five-Band Equalizer with Bass Boost

- **System-Level Effects**: Powered by `AndroidEqualizer` and `AndroidLoudnessEnhancer` on both audio pipelines.
- **Eleven Presets**: Flat, Bass Boost, Rock, Pop, Electronic, Hip Hop, Jazz, Classical, Vocal Boost, Acoustic, and Deep Bass (plus automatic Custom detection).
- **Persistent Settings**: Enabled state, preset, per-band gains, and bass boost level persist across launches.

### 11. Sleep Timer, Onboarding & Background Audio

- **Sleep Timer**: Custom hours/minutes input, quick presets (`15 min`, `30 min`, `1 hr`), live countdown, and auto-pause.
- **Onboarding & Profile**: First-time setup for name, age, and preferred music language (English/Hindi), editable later in Settings.
- **Background Audio & MediaSession**: Full notification and lock-screen controls via `audio_service`, with Windows desktop support via `just_audio_windows` and `audio_service_win`.

---

## Technology Stack

- **Framework**: [Flutter](https://flutter.dev/) (Dart SDK `^3.12.0`)
- **Audio Engine**: [`just_audio`](https://pub.dev/packages/just_audio), [`just_audio_windows`](https://pub.dev/packages/just_audio_windows)
- **Background Audio**: [`audio_service`](https://pub.dev/packages/audio_service), [`audio_service_win`](https://pub.dev/packages/audio_service_win)
- **Offline Wake Word**: [`onnxruntime-android`](https://onnxruntime.ai/) (`1.18.0`) + [openWakeWord](https://github.com/dscripka/openWakeWord) v0.5.1 ONNX models
- **Media URL Decryption**: [`dart_des`](https://pub.dev/packages/dart_des)
- **Palette Extraction**: [`palette_generator`](https://pub.dev/packages/palette_generator)
- **Icons**: [`phosphor_icons`](https://pub.dev/packages/phosphor_icons)
- **Local Persistence**: [`shared_preferences`](https://pub.dev/packages/shared_preferences)
- **Typography**: Bundled local fonts + [`google_fonts`](https://pub.dev/packages/google_fonts)
- **File Picking & Networking**: [`file_picker`](https://pub.dev/packages/file_picker), [`http`](https://pub.dev/packages/http)

---

## Architecture Overview

### API & Media URL Decryption

Sonix communicates directly with JioSaavn's public API with no backend server:

- **Base endpoint**: `https://www.jiosaavn.com/api.php`
- **Context string**: `ctx=web6dot0&api_version=4&_format=json&_marker=0`

Encrypted media URLs are decrypted client-side using Triple-DES (ECB, key `38346591`, PKCS7 padding). Bitrate variants are selected by replacing the `_NN.mp4` suffix:

| Quality | Suffix |
| --- | --- |
| 320 kbps | `_320.mp4` |
| 160 kbps | `_160.mp4` |
| 96 kbps | `_96.mp4` |
| 48 kbps | `_48.mp4` |

### Crossfade Engine

`CrossfadePlayer` runs two parallel `AudioPlayer` instances:

- Preload begins 13 seconds before the current track ends (`crossfadeDurationSeconds` 8 s + `prefetchLeadSeconds` 5 s).
- At 8 seconds before end of file, an equal-power fade runs every 40 ms (25 updates/sec).
- On completion, active playback transfers seamlessly to the incoming player.

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart `^3.12.0` or newer)
- Android Studio / Android SDK (or Windows/iOS toolchain for target platform)
- Release signing config (`android/key.properties` and keystore — ignored by git) if building Android release APKs/AABs

### Installation & Running

1. **Clone the repository:**
   ```bash
   git clone https://github.com/shikharyadav16/sonix-flutter.git
   cd sonix-flutter
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run on a connected device:**
   ```bash
   flutter run
   ```

### Android Permissions & Services

Key permissions declared in `android/app/src/main/AndroidManifest.xml`:

- `INTERNET`, `WAKE_LOCK`
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `FOREGROUND_SERVICE_MICROPHONE`
- `RECORD_AUDIO` (for Jarvis wake-word & voice search)
- `POST_NOTIFICATIONS`
- `READ_MEDIA_AUDIO`, `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `MANAGE_EXTERNAL_STORAGE`

Registered services/receivers:

- `com.ryanheise.audioservice.AudioService` (`mediaPlayback`)
- `com.ryanheise.audioservice.MediaButtonReceiver`
- `.JarvisWakeWordService` (`microphone` / `RecognitionService`)

---

## Project Structure

```text
sonix-flutter/
├── android/app/src/main/kotlin/com/example/song_player_mobile/
│   ├── MainActivity.kt          # MediaStore scan, downloads & Jarvis channels
│   ├── JarvisWakeWordService.kt # Foreground wake-word & recognition service
│   └── OpenWakeWordEngine.kt    # ONNX Runtime openWakeWord inference engine
├── assets/fonts/                # Bundled font families & licenses
├── lib/
│   ├── main.dart                # App entrypoint, state, playback & home UI
│   ├── onboarding_screen.dart   # First-time user setup screen
│   ├── audio_handler.dart       # audio_service background handler
│   ├── audio_quality.dart       # Bitrate selection & local audio helpers
│   ├── crossfade_player.dart    # Dual AudioPlayer equal-power crossfade engine
│   ├── constants.dart           # Centralized config, colors & typography
│   ├── downloads.dart           # Android DownloadManager & file save logic
│   ├── jarvis_service.dart      # Wake-word lifecycle & speech command parsing
│   ├── jarvis_listening_overlay.dart # Fullscreen voice listening overlay
│   ├── jarvis_voice_sheet.dart  # Interactive voice assistant modal sheet
│   ├── playlists.dart           # Personal playlists management
│   ├── search.dart              # Global search UI
│   ├── settings.dart            # Profile, quality, wake word & sleep timer
│   ├── song_options.dart        # Per-track actions sheet
│   ├── user_storage.dart        # SharedPreferences persistence layer
│   ├── themes/                  # Player styles, editions, library & transitions
│   ├── models/                  # Pretrained openWakeWord ONNX models & NOTICE.txt
│   ├── greetings/               # Bundled Jarvis greeting audio clips
│   ├── request/                 # Bundled Jarvis search-acknowledgement clips
│   └── incorrect_response/      # Bundled Jarvis fallback response clips
├── pubspec.yaml                 # Dependencies, fonts & bundled assets
└── README.md                    # Documentation
```

---

## Configuration

Key tunable values in `lib/constants.dart`:

| Constant | Default | Purpose |
| --- | --- | --- |
| `fontPrimaryFamily` | `Poppins` | Default UI font family |
| `crossfadeDurationSeconds` | `8` | Length of the equal-power crossfade |
| `prefetchLeadSeconds` | `5` | Lead time before crossfade begins |
| `minCrossfadeSongDurationSeconds` | `13` | Minimum track length to crossfade |
| `crossfadeTickIntervalMs` | `40` | Volume curve update interval |
| `manualSwitchFadeOutMs` | `350` | Fade-out on manual track switch |
| `suggestionsBatchSize` | `15` | Auto-generated suggestion batch size |
| `historyLimit` | `10` | Recently played entries retained |
| `minPlayDurationForHistorySeconds` | `10` | Threshold before logging history |
| `defaultSongQuality` | `320kbps` | Initial stream quality |
| `defaultTheme` | `dark` | Startup theme mode |
| `jarvisMaxSpeechDurationSeconds` | `11` | Max voice listening duration |
| `jarvisRequestTimeoutSeconds` | `10` | Catalog lookup timeout for voice search |

---

## Troubleshooting

| Issue | Resolution |
| --- | --- |
| Notification does not appear | Verify `FOREGROUND_SERVICE_MEDIA_PLAYBACK` and `POST_NOTIFICATIONS` permissions and confirm `AudioService` is registered. |
| No audio in release builds | Verify `INTERNET` permission and cleartext traffic allowances for legacy CDN hosts. |
| Offline scan returns no results | Grant `READ_MEDIA_AUDIO` (Android 13+) or storage permission on older versions, then re-scan. |
| Crossfade feels choppy | Increase `prefetchLeadSeconds` in `lib/constants.dart`. |
| Lyrics are not synced | Ensure the device can reach `lrclib.net`. |
| Jarvis wake word does not trigger | Grant `RECORD_AUDIO`, verify the foreground microphone service is allowed, and adjust sensitivity in Settings. |

---

## Legal & Licenses

- **App disclaimer**: Sonix is an educational demonstration project and is not affiliated with JioSaavn. Users are responsible for complying with local copyright laws.
- **Pretrained wake-word models**: The bundled `alexa.onnx`, `hey_mycroft.onnx`, and `jarvis.onnx` classifiers from [openWakeWord v0.5.1](https://github.com/dscripka/openWakeWord/releases/tag/v0.5.1) are licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). See `lib/models/NOTICE.txt`.
- **Code license**: MIT License.

---

## Acknowledgements

Built with `just_audio`, `audio_service`, `palette_generator`, `dart_des`, `phosphor_icons`, `google_fonts`, `file_picker`, `http`, `onnxruntime-android`, openWakeWord, LRCLIB, and JioSaavn.
