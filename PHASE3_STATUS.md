# Phase 3 — Timeline & Keyframe System

Implemented in this source package:
- Per-object keyframe storage, serialized with project JSON and backward-compatible when older projects have no keyframes.
- 10-second timeline playhead and scrubbing.
- Add/replace keyframe at the current playhead position.
- Per-object keyframe markers that can be tapped to seek.
- Linear interpolation for position, scale, and rotation; motion/expression switch at the midpoint.
- Canvas reads the interpolated pose at the current playhead.

Limitations:
- This is a starter timeline, fixed at 10 seconds, not yet a multi-scene or multi-track professional editor.
- Playback transport, easing curves, keyframe drag/edit/delete, audio tracks, and robust undo/redo are future work.
- Flutter SDK was not available in the build environment, so `flutter analyze`, tests, and APK build were not run. Do not treat this ZIP as APK-verified.
