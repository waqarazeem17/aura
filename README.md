<p align="center">
  <img src="assets/icon/aura_icon.png" alt="Aura icon" width="112" />
</p>

<h1 align="center">Aura</h1>

<p align="center">
  A modern offline music player with <strong>FetchTube</strong> built in -
  search, download and play, all on your phone.
</p>

<p align="center">
  <a href="https://github.com/waqarazeem17/aura/releases/latest"><strong>Download the latest APK</strong></a>
  &nbsp;·&nbsp; No account &nbsp;·&nbsp; No ads &nbsp;·&nbsp; No analytics &nbsp;·&nbsp; Open source
</p>

---

## What is Aura?

Aura is two apps in one:

1. **A complete offline music player.** Aura scans the music already on your
   phone and gives you a fast, good-looking library with playlists, smart
   playlists, per-song repeat counts, liked songs, search, sidecar lyrics
   (`.lrc` synced or plain), a sleep timer, listening insights, queue editing
   and a lock-screen / notification player.
2. **FetchTube, built in.** Search YouTube or paste a link, inspect the real
   video and audio formats the source actually offers, and download them as
   video or audio (original codec or MP3). Downloads run in a foreground
   service with pause / resume / retry, Wi-Fi-only mode, a configurable
   parallel queue, and live progress notifications. Everything is extracted
   on-device by yt-dlp + ffmpeg.

The two halves share one experience: downloaded music lands in Aura's
library and plays through Aura's global queue, mini-player and lock-screen
controls, while videos open in a built-in full-screen player.

```
YouTube / link  ->  Phone (yt-dlp + ffmpeg)  ->  Download/FetchTube/{Video,Audio}
                                                       |
                                         MediaStore index + Aura library
                                                       |
                            Aura player (audio)  /  in-app video player (video)
```

No server, no account, no API keys, no telemetry. See
[Privacy](#privacy--security).

## Features

### Music player
- **Library** - scan on-device audio, search, sort, hide folders, and pick
  songs straight into the queue or a playlist.
- **Playlists** - create, rename, reorder, delete, and give each song its own
  repeat count. Smart playlists are generated from your listening history.
- **Favorites** - heart songs from anywhere; they collect in a Liked Songs
  list.
- **Playback** - shuffle, repeat all / one, queue editing (reorder, play
  next, remove), sleep timer, and seamless transitions between tracks.
- **Background audio** - keeps playing with the screen off, with artwork,
  transport controls and a scrubber on the lock screen and in the
  notification shade.
- **Lyrics** - read a sidecar `.lrc` (synced) or `.txt` file sitting next to
  the audio file, with auto-scroll while the song plays.
- **Insights** - top songs, artists and listening stats based only on plays
  stored on this device.
- **Backup & restore** - export playlists, likes, history, theme and
  downloader settings to a JSON file and restore them later.

### FetchTube downloader
- **Search or paste** - type a query (no API key, no quota) or paste any
  supported link.
- **Real formats only** - the format sheet shows exactly what yt-dlp found
  for that video (resolution, codec, bitrate, size). Nothing is invented.
- **Video or audio** - pick any listed quality; save audio in its original
  codec (fastest, no quality loss) or transcode to MP3. Audio-only links
  (SoundCloud, podcasts, ...) open straight on the audio tab with quick
  download.
- **Direct links too** - pasting a direct media URL works even when the
  source reports no codec details.
- **Background queue** - downloads survive leaving the app; a notification
  shows live progress. Pause, resume, cancel, manual retry and automatic
  retry are all supported.
- **Queue controls** - Wi-Fi only, completion notifications, and 1-3
  simultaneous downloads.
- **Saved where you can find them** - files are published through MediaStore
  to `Download/FetchTube/Video` and `Download/FetchTube/Audio`, so any file
  manager, gallery or music app sees them.
- **Downloads library** - separate Videos and Music tabs, with play, share,
  rename, open with, file info and delete.
- **Self-updating engine** - the extractor refreshes itself in the background
  every few days and after stale-extractor errors, so it keeps working as
  sites change. There is also a manual *Update download engine* button.

### Aura UI
- Light and dark themes with six accent colors, all applied live.
- Floating pill navigation with always-visible labels and a live badge for
  active downloads.
- Persistent mini-player that follows you across sub-screens.
- A full-screen now-playing view with accent glow, draggable seek bar, and
  a polished queue, lyrics and details sheet.
- Friendly, specific error messages for every common failure (private
  video, region-blocked, stale link, rate limiting, no space left, Wi-Fi
  only, ...).

## Screenshots

| Library | Now playing | FetchTube | Download options |
|---|---|---|---|
| <img src="docs/screenshots/library.png" width="230" alt="Aura library with downloaded audio in it" /> | <img src="docs/screenshots/now-playing.png" width="230" alt="Now playing screen with artwork and accent glow" /> | <img src="docs/screenshots/fetchtube.png" width="230" alt="FetchTube tab with quick access and recent downloads" /> | <img src="docs/screenshots/download-options.png" width="230" alt="Audio-only link opened on the audio tab with original and MP3 options" /> |

| Downloads | Video player | Insights | |
|---|---|---|---|
| <img src="docs/screenshots/downloads.png" width="230" alt="Downloads library with saved music" /> | <img src="docs/screenshots/video-player.png" width="230" alt="Built-in player for downloaded videos" /> | <img src="docs/screenshots/insights.png" width="230" alt="Listening insights with weekly chart and most played" /> | |

> Captured from a release build on an Android emulator. Downloaded audio
> shows up in the regular library too (see *Flickermood* in the first shot).

## Install

Grab the APK from [Releases](https://github.com/waqarazeem17/aura/releases/latest).

- Requires **Android 10 (API 29) or newer**.
- Release artifacts are **split per ABI** to keep size down:
  - `FetchTube-arm64-v8a.apk` - almost every modern phone
  - `FetchTube-armeabi-v7a.apk` - older 32-bit phones
  - `FetchTube-x86_64.apk` - emulators / x86 devices

Because the downloader bundles cross-compiled Python + ffmpeg, each split
APK carries about 60-80 MB of native payload, even though the UI itself is
tiny.

The release APK is built from this repository's `main` branch; see
[Building from source](#building-from-source).

## Privacy & security

- **No account, no sign-in, no cloud sync.** Everything is stored locally:
  Hive boxes for playlists/favorites/settings, a JSON file for download
  history, a thumbnail cache, and MediaStore for finished media.
- **No analytics, no crash reporting, no ads.**
- **Downloads happen on-device.** The app connects directly to the source
  to resolve and download media, and contacts GitHub only to refresh the
  yt-dlp extractor. Nothing you search or download is sent anywhere else.
- **Network permissions** are used for search, metadata, media downloads and
  extractor updates. Storage permissions are used to scan your library and
  publish downloads. Notification permission is requested only when you
  start a download.

## Building from source

### Prerequisites
- Flutter **3.41+** (Dart 3.11+)
- Android SDK + NDK via Android Studio
- A device or emulator running Android 10 (API 29) or newer

> Note: the first Gradle build downloads Android Gradle Plugin, Kotlin, and
> the youtubedl-android artifacts, and can take several minutes.

```bash
flutter pub get
flutter run                     # debug on a connected device
```

### Release APK

```bash
flutter build apk --release --split-per-abi
```

Always use `--split-per-abi`: a universal APK bundles Python + ffmpeg for
every architecture and grows to roughly 150 MB. Split APKs land in
`build/app/outputs/flutter-apk/`:

| ABI | Output |
|---|---|
| arm64-v8a | `app-arm64-v8a-release.apk` |
| armeabi-v7a | `app-armeabi-v7a-release.apk` |
| x86_64 | `app-x86_64-release.apk` |

`release` signs with the debug key out of the box (fine for sideloading);
configure your own keystore before distributing widely.

### Project layout

```
lib/
  main.dart                     app boot + providers
  home_shell.dart               five main tabs
  app_shell_chrome.dart         persistent mini-player + bottom nav
  core/                         theme, navigation, permissions, storage, art
  features/
    library/                    on-device song scanning + library UI
    search/                     library search
    playlists/                  playlists, repeat counts, smart playlists
    favorites/                  liked songs
    playback/                   just_audio engine, queue, now playing, lyrics
    insights/                   listening stats
    backup/                     export / import all user data
    settings/                   theme, accent, sleep timer, backup, downloader prefs
    downloader/
      data/                     native channel API, history, thumbnail cache
      state/                    download store + history actions
      screens/                  FetchTube home, search, details, library, video player
      widgets/                  shared cards, thumbs, section labels
  features/shell/               floating navigation bar

android/app/src/main/kotlin/com/aura/aura/
  MainActivity.kt               aura/fetch + aura/downloads channels
  Ytdlp.kt                      owns yt-dlp: init, self-update, search/info/download
  DownloadService.kt            foreground queue, retry, Wi-Fi gate, MediaStore publish

test/                           unit tests (parsing, queue builder, stats, lyrics)
test/fixtures/                  real captured yt-dlp JSON output
integration_test/               on-device download + playback tests
```

### How the downloader works

1. Dart calls `MethodChannel('aura/fetch')` for search / metadata / queue
   actions.
2. `MainActivity` forwards heavy calls to a small IO thread pool;
   `Ytdlp` runs yt-dlp through `youtubedl-android` (bundled Python + ffmpeg).
3. Queue actions go to `DownloadService`, a foreground service that runs up
   to three downloads at once, reports progress over
   `EventChannel('aura/downloads')`, and publishes finished files through
   MediaStore.
4. `DownloadStore` mirrors those events for the UI and records finished
   downloads in `download_history.json`.
5. Finished audio is routed through Aura's global `PlaybackProvider`; finished
   video opens in a `video_player`-based full-screen player.

### Tips and gotchas

- **R8/minification must stay off.** `isMinifyEnabled = false` and
  `isShrinkResources = false` are set explicitly in
  `android/app/build.gradle.kts`. Flutter enables R8 for release builds by
  default, and R8 re-obfuscates the already-obfuscated Python bridge inside
  `youtubedl-android`, causing a crash at `YoutubeDL.init()`.
- **First launch** unpacks Python/ffmpeg and may refresh the yt-dlp
  extractor once; the first search can therefore take a little longer.
- **Interrupted downloads** are resumed with `--continue`; pausing or
  cancelling kills the yt-dlp process but keeps the `.part` file on disk
  (cancel removes it).
- **`--js-runtimes quickjs:libqjs.so`** and **`--ffmpeg-location
  libffmpeg.so`** are passed explicitly so YouTube's player challenges and
  muxing / MP3 conversion work.

## Testing

```bash
flutter test                # unit tests - no device needed
flutter analyze             # static analysis
```

On-device integration tests (need network + a connected emulator/device):

```bash
flutter test integration_test/download_test.dart
flutter test integration_test/playback_test.dart
```

Unit coverage includes real captured yt-dlp output (format de-duplication,
storyboard filtering, fractional bitrates, merged file sizes), error-message
mapping, history persistence, download progress math, the default-quality
picker, pagination merge, plus Aura's queue builder, sorting, stats and
lyrics logic.

Integration tests exercise the real native pipeline end to end: metadata,
video download + merge, pause/resume, search + MP3 extraction + history
reload, and both audio and video playback with seeking.

> Network-dependent tests can fail transiently when YouTube rate-limits or
> flags automated requests; the app maps those cases to readable errors with
> retry paths.

## Known limitations

- **Sideloading only.** Google Play's Device and Network Abuse policy
  prohibits apps that download from streaming services, so distribution is
  via GitHub Releases (or F-Droid-style sideloading).
- **R8 must remain disabled** (see above), which means the APK is not shrunk
  by R8; the bundled native libraries dominate size anyway.
- **Extractor health depends on upstream.** When a site changes its player,
  downloads can fail until the background extractor refresh lands; the
  manual *Update download engine* button forces it immediately.
- **No account sync.** Backups are manual JSON files; nothing leaves the
  device unless you share it.
- **Video playback** uses the platform decoders exposed by `video_player`;
  unusual codecs may not play and fall back to *Open with another app*.
- **Physical-device checks** (battery draw, 16 KB page-size alignment,
  upgrade installs across every OEM) still need real hardware testing.

## Credits

Built by **Waqar Azeem** - [github.com/waqarazeem17](https://github.com/waqarazeem17).

- [yt-dlp](https://github.com/yt-dlp/yt-dlp) (Unlicense) - the extraction
  engine.
- [youtubedl-android](https://github.com/JunkFood02/youtubedl-android)
  (GPLv3) - Python + yt-dlp + ffmpeg packaged for Android.
- [FFmpeg](https://ffmpeg.org/) (GPL build bundled by youtubedl-android).
- Flutter packages: `just_audio`, `just_audio_background`, `video_player`,
  `on_audio_query`, `provider`, `hive`, `permission_handler`,
  `path_provider`, `file_picker`.

## License

**GNU General Public License v3.0** - see [LICENSE](LICENSE).

Aura's own code was originally MIT-licensed. Because the unified app bundles
the extraction engine (`youtubedl-android`) and its ffmpeg build, which are
GPLv3, the combined application is distributed under GPLv3 with full source
available in this repository.
