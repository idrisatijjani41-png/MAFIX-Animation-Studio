# MAFIX Animation Studio — Phase 2 status

## Implemented in source
- Procedural 2D starter character rig for built-in male and female characters.
- Separate articulated drawing for torso, arms, hands, legs, feet, head, eyes, brows and mouth.
- Motion presets: Idle, Walk, Run, Sit, Stand, Talk, Laugh and Cry.
- Expression presets: Neutral, Happy, Sad, Angry and Surprised.
- Live animation preview driven by a local Flutter AnimationController; no network, GPU service or API required.
- Motion and expression are saved in each item's project JSON.
- Backward-compatible loading: Phase 1 projects without motion/expression fields default to Idle/Neutral.
- Existing Phase 1 canvas, assets, import and project storage retained.

## Important limitations
- This is a procedural starter rig for the built-in sample characters, not a full bone editor with user-editable joints.
- Imported single-layer images remain flat images; they are not automatically separated into body parts or rigged.
- Motion presets preview continuously but are not yet placed on a timeline with keyframes.
- No MP4 export, audio editing, phoneme-level lip-sync, or scene timeline in this phase.

## Verification
The source was updated and packaged. This environment does not contain Flutter or Dart SDK, so `flutter analyze`, widget tests and Android APK compilation could not be run here. Build and verify on a machine with Flutter stable (Dart 3.3+) and Android SDK using:

```bash
./build_android.sh
```

Do not treat the APK as verified until the script completes successfully on Android tooling.
