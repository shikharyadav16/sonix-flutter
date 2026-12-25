# Sonix — Modern Music Player App

Sonix (`v2.0.0+8`, Android ID `com.shikhar.sonix`) is a feature-rich music player built with Flutter. It blends fluid animations, dynamic ambient gradient lighting extracted from album artwork, real-time synchronized lyrics, 19 selectable player themes/editions, Google Sign-In backed by [`sonix-backend`](https://github.com/shikharyadav16/sonix-backend), major-version force-update checks, offline mode protections, custom playlists, background downloads, and an offline wake-word voice assistant (`Jarvis`).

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

### 11. Google Sign-In & Onboarding

- **Cross-Dissolving Cover Showcase**: Onboarding features a curated looping hero slideshow (`assets/onboarding/`, 800 ms cross-dissolve) paired with an overlapping dark sheet.
- **Google Authentication**: Required **Continue with Google** login (via `google_sign_in`) verified server-side by [`sonix-backend`](https://github.com/shikharyadav16/sonix-backend), which issues a session JWT and stores user profiles in MongoDB.
- **Music Language Preference**: Choose `English` or `Hindi` during onboarding and sync changes later from Settings.
- **Account Management**: Displays the user's Google avatar and email in Settings, supports signing out cleanly, and keeps Age optional in Edit Profile.

### 12. Major-Version Force Update

- **Static Cloudflare Pages Check**: Fetches a static `version.js` (or `version.json`) file hosted on Cloudflare Pages (`VERSION_CHECK_URL`) on launch, reconnect, and resume to read `latestVersion`, `updateUrl`, and `message` without hitting the auth server.
- **Major Updates Only**: Triggers only when the server's major version exceeds the installed major version (e.g. `1.1.3 → 2.0.0`, `2.0.0 → 3.0.0`). Minor and patch updates open normally.
- **Adaptive Fullscreen Gate**: Renders a Light/Dark adaptive `UpdateRequiredScreen` matching the signup layout, redirects **Update Now** to the official website URL from the server, blocks back navigation, and caches confirmed mismatches so toggling offline cannot bypass the update.

### 13. Offline Mode & Automatic Reconnect

- **Real Internet Detection**: Uses `connectivity_plus` plus `generate_204` reachability probes to verify actual internet access (not just Wi-Fi association).
- **Buttonless No Internet Screen**: Displays `NoInternetScreen` (matching Light/Dark themes with zero buttons) when offline and automatically re-checks the server version the moment connectivity returns.
- **Scoped Offline Access**: When offline, online-only features (Home, Search, Liked Songs, My Playlists, online albums/artists/playlists, Jarvis voice search, downloads, online streaming/lyrics, and Google Sign-In) are blocked, while **Offline Songs**, **Equalizer**, and **Settings** remain usable for signed-in users across all 19 themes (via an offline dock where needed).

### 14. Sleep Timer & Background Audio

- **Sleep Timer**: Custom hours/minutes input, quick presets (`15 min`, `30 min`, `1 hr`), live countdown, and auto-pause.
- **Background Audio & MediaSession**: Full notification and lock-screen controls via `audio_service`, with Windows desktop support via `just_audio_windows` and `audio_service_win`.

---

## Technology Stack

- **Framework**: [Flutter](https://flutter.dev/) (Dart SDK `^3.12.0`)
- **Authentication & Backend**: [`google_sign_in`](https://pub.dev/packages/google_sign_in) + [`sonix-backend`](https://github.com/shikharyadav16/sonix-backend) (Node.js, Express, MongoDB, JWT)
- **Connectivity & App Updates**: [`connectivity_plus`](https://pub.dev/packages/connectivity_plus), [`package_info_plus`](https://pub.dev/packages/package_info_plus), [`url_launcher`](https://pub.dev/packages/url_launcher)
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

### Auth & App Version Backend

Sonix pairs with [`sonix-backend`](https://github.com/shikharyadav16/sonix-backend) for:

- `POST /api/auth/google` — verifies Google ID tokens and issues a session JWT
- `PATCH /api/auth/preferences` — syncs music language (`English` / `Hindi`)

App version checks are served separately from a static `version.js` file hosted on Cloudflare Pages (see `version.js` in the repo root).

### Music Catalog & Media URL Decryption

Music metadata and streaming are fetched directly from JioSaavn's public API:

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
- Running instance of [`sonix-backend`](https://github.com/shikharyadav16/sonix-backend) for Google Sign-In and version checks
- Release signing config (`android/key.properties` and keystore — ignored by git) if building Android release APKs/AABs

### Installation & Running

1. **Clone the repository:**
   ```bash
   git clone https://github.com/shikharyadav16/sonix-app.git
   cd sonix-app
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run on a connected device or emulator:**
   ```bash
   flutter run
   ```
   To point to a custom backend URL, OAuth Web Client ID, or static `version.js` URL:
   ```bash
   flutter run \
     --dart-define=AUTH_API_BASE_URL=https://your-api.example.com \
     --dart-define=GOOGLE_WEB_CLIENT_ID=<your-web-client-id>.apps.googleusercontent.com \
     --dart-define=VERSION_CHECK_URL=https://your-site.pages.dev/version.js
   ```
   *(Defaults to `https://api-music-sonix.onrender.com`. For a local Android emulator backend, pass `--dart-define=AUTH_API_BASE_URL=http://10.0.2.2:4000`; for a physical device via `adb reverse tcp:4000 tcp:4000`, pass `--dart-define=AUTH_API_BASE_URL=http://127.0.0.1:4000`.)*

### Android Permissions & Services

Key permissions declared in `android/app/src/main/AndroidManifest.xml`:

- `INTERNET`, `ACCESS_NETWORK_STATE`, `WAKE_LOCK`
- `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `FOREGROUND_SERVICE_MICROPHONE`
- `RECORD_AUDIO` (for Jarvis wake-word & voice search)
- `POST_NOTIFICATIONS`
- `READ_MEDIA_AUDIO`, `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, `MANAGE_EXTERNAL_STORAGE`

Package visibility `<queries>` include `ACTION_VIEW` for `https`/`http` links (used by the force-update website redirect) and `RecognitionService`.

Registered services/receivers:

- `com.ryanheise.audioservice.AudioService` (`mediaPlayback`)
- `com.ryanheise.audioservice.MediaButtonReceiver`
- `.JarvisWakeWordService` (`microphone` / `RecognitionService`)

`android/app/src/main/res/xml/network_security_config.xml` enforces HTTPS by default while permitting cleartext HTTP only for `127.0.0.1` and `localhost` for local `adb reverse` testing.

---

## Project Structure

```text
sonix-app/
├── android/app/src/main/
│   ├── kotlin/com/example/song_player_mobile/
│   │   ├── MainActivity.kt          # MediaStore scan, downloads & Jarvis channels
│   │   ├── JarvisWakeWordService.kt # Foreground wake-word & recognition service
│   │   └── OpenWakeWordEngine.kt    # ONNX Runtime openWakeWord inference engine
│   └── res/xml/
│       └── network_security_config.xml # HTTPS default + localhost debug override
├── assets/
│   ├── fonts/                   # Bundled font families & licenses
│   └── onboarding/              # Cover images for onboarding, update & offline screens
├── lib/
│   ├── main.dart                # App entrypoint, state, startup gate & home UI
│   ├── onboarding_screen.dart   # Google Sign-In + language onboarding screen
│   ├── update_required_screen.dart # Major-version force update screen
│   ├── no_internet_screen.dart  # Buttonless offline gate screen
│   ├── app_update_service.dart  # Major-version check & cached mismatch handling
│   ├── auth_service.dart        # Google Sign-In & backend JWT session service
│   ├── connectivity_service.dart # Real internet probe & auto-reconnect monitor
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
│   ├── settings.dart            # Profile, quality, wake word, sleep timer & sign out
│   ├── song_options.dart        # Per-track actions sheet
│   ├── user_storage.dart        # SharedPreferences persistence layer
│   ├── themes/                  # Player styles, editions, library & transitions
│   ├── models/                  # Pretrained openWakeWord ONNX models & NOTICE.txt
│   ├── greetings/               # Bundled Jarvis greeting audio clips
│   ├── request/                 # Bundled Jarvis search-acknowledgement clips
│   └── incorrect_response/      # Bundled Jarvis fallback response clips
├── test/widget_test.dart        # Widget & unit tests
├── version.js                   # Static version config to upload to Cloudflare Pages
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
| `authApiBaseUrl` | `https://api-music-sonix.onrender.com` | Backend URL (`--dart-define=AUTH_API_BASE_URL`) |
| `googleWebClientId` | OAuth Web Client ID | Google Sign-In server client ID (`--dart-define=GOOGLE_WEB_CLIENT_ID`) |
| `versionCheckUrl` | `https://version-sonix-app.yadavshikhar49.workers.dev/` | Cloudflare version check URL (`--dart-define=VERSION_CHECK_URL`) |

---

## Troubleshooting

| Issue | Resolution |
| --- | --- |
| Notification does not appear | Verify `FOREGROUND_SERVICE_MEDIA_PLAYBACK` and `POST_NOTIFICATIONS` permissions and confirm `AudioService` is registered. |
| No audio in release builds | Verify `INTERNET` permission and confirm audio URLs use HTTPS (or update `network_security_config.xml` if needed). |
| Offline scan returns no results | Grant `READ_MEDIA_AUDIO` (Android 13+) or storage permission on older versions, then re-scan. |
| Crossfade feels choppy | Increase `prefetchLeadSeconds` in `lib/constants.dart`. |
| Lyrics are not synced | Ensure the device can reach `lrclib.net`. |
| Jarvis wake word does not trigger | Grant `RECORD_AUDIO`, verify the foreground microphone service is allowed, and adjust sensitivity in Settings. |
| Google Sign-In fails on release APK | Register your release keystore's SHA-1 fingerprint in Google Cloud Console for `com.shikhar.sonix` and verify `GOOGLE_WEB_CLIENT_ID` matches the backend. |
| Force update screen does not trigger | Only **major** version bumps (`latestMajor > installedMajor`) trigger force updates; verify `VERSION_CHECK_URL` points to your live `version.js` file on Cloudflare Pages. |

---

## Legal & Licenses

- **App disclaimer**: Sonix is an educational demonstration project and is not affiliated with JioSaavn. Users are responsible for complying with local copyright laws.
- **Pretrained wake-word models**: The bundled `alexa.onnx`, `hey_mycroft.onnx`, and `jarvis.onnx` classifiers from [openWakeWord v0.5.1](https://github.com/dscripka/openWakeWord/releases/tag/v0.5.1) are licensed under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). See `lib/models/NOTICE.txt`.
- **Code license**: MIT License.

---

## Acknowledgements

Built with `just_audio`, `audio_service`, `google_sign_in`, `connectivity_plus`, `package_info_plus`, `url_launcher`, `palette_generator`, `dart_des`, `phosphor_icons`, `google_fonts`, `file_picker`, `http`, `onnxruntime-android`, openWakeWord, LRCLIB, and JioSaavn.
