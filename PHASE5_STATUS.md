# MAFIX Animation Studio — Phase 5

## Implemented in source
- MP4 export action in the editor app bar.
- Portrait 9:16 export presets: 720x1280 and 1080x1920.
- 24 FPS frame capture from the editor canvas.
- PNG frames are written sequentially to a temporary directory to avoid holding the entire video in RAM.
- FFmpeg-based H.264 video encoding and AAC audio muxing for the first selected audio clip.
- Export progress indicator and cleanup of temporary frame files.
- Output saved under the app documents directory in `MAFIX_Exports`.

## Known limitations
- Export duration is currently fixed at 10 seconds (matching the current editor timeline).
- Export is portrait 9:16 only. Landscape 16:9 is not implemented in this phase.
- Only the selected/first audio clip is muxed; clip offsets, multiple-track mixing, fades and volume automation are not implemented.
- Audio playback-position-driven lip-sync is not sampled during offline frame capture; character motion follows the built-in procedural rig and current keyframes.
- Export uses PNG frame intermediates and can require substantial temporary storage, especially at 1080p.
- FFmpegKit Android package compatibility and licensing/build behavior must be verified against the chosen Flutter/Android toolchain before release.
- Saving is to app-private documents storage, not directly to the public Gallery in this phase.

## Validation status
- Source files and project archive were created.
- YAML structure and archive integrity can be checked locally.
- Dart/Flutter syntax analysis, dependency resolution, Android compilation and device playback have NOT been run because Flutter and Dart SDKs are not installed in the current environment.
- No APK build is claimed.

## Dependency / licensing note
- Uses `ffmpeg_kit_flutter_new: ^6.0.2`, which requires Flutter 3.41 or later and supports Android API 24+. Its full-GPL build includes GPL codecs such as x264; distributing an app with this package brings GPL compliance obligations. Review the package license before publishing a closed-source/proprietary app.
