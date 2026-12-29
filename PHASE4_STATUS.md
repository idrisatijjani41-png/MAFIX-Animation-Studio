# MAFIX Animation Studio — Phase 4

## Included
- Audio file import via Android file picker.
- Copy audio into app-private storage.
- Persist audio clip metadata in `.mafix` project files.
- Play, pause, seek and remove imported audio.
- Basic playback-position-driven mouth flap for built-in characters while audio is playing.
- Backward-compatible loading of projects created in Phases 1–3.

## Not included / limitations
- No waveform amplitude analysis or speech-to-text.
- No phoneme/viseme-level lip synchronization.
- No multiple simultaneous audio tracks, clip offset editor, recording or audio mixing/export.
- Imported flat images do not gain an automatic character rig.

## Validation
Source package prepared. Flutter SDK availability is required to run `flutter pub get`, `flutter analyze`, Android build and device playback tests. No APK build is claimed here.
