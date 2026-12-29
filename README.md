# MAFIX Animation Studio

Offline-first Android 2D animation editor foundation.

## Current phases
- Phase 1: project storage, starter library, canvas and local image import.
- Phase 2: procedural starter character rig and basic motions/expressions.
- Phase 3: per-object keyframes and timeline interpolation.
- Phase 4: audio import and playback with basic playback-driven mouth flap.
- Phase 5: portrait MP4 export from captured canvas frames using FFmpegKit.

## Build
Requires Flutter 3.41 or later, Android SDK and a compatible JDK.

```bash
./build_android.sh
```

The build script creates an Android Flutter scaffold, copies this source into it, resolves dependencies, runs `flutter analyze`, then attempts a release APK build.

## Important
Phase 5 export is currently portrait 9:16, 10 seconds, 24 FPS, with 720p or 1080p presets. It muxes the first active audio clip. Landscape export, full multitrack audio mixing, public Gallery publishing, and true phoneme-level lip-sync are not implemented yet.

See `PHASE5_STATUS.md` for validation status and known limitations.

## FFmpeg licensing
The selected FFmpegKit package bundles GPL codecs. Review its GPL obligations before distributing MAFIX as a proprietary/closed-source app.
