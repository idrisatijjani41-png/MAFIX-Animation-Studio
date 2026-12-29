#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$ROOT/android_build}"
PROJECT="$OUT/mafix_animation_studio"

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter SDK not found. Install Flutter and Android SDK, then run this script again." >&2
  exit 1
fi
mkdir -p "$OUT"
if [ ! -d "$PROJECT/android" ]; then
  (cd "$OUT" && flutter create --platforms=android --org com.mafix.studio mafix_animation_studio)
fi
cp "$ROOT/pubspec.yaml" "$PROJECT/pubspec.yaml"
cp "$ROOT/analysis_options.yaml" "$PROJECT/analysis_options.yaml"
rm -rf "$PROJECT/lib"
cp -R "$ROOT/lib" "$PROJECT/lib"
mkdir -p "$PROJECT/assets"
cp -R "$ROOT/assets/." "$PROJECT/assets/"
if [ -f "$PROJECT/android/app/src/main/AndroidManifest.xml" ]; then
  sed -i 's/android:label="[^"]*"/android:label="MAFIX Animation Studio"/' "$PROJECT/android/app/src/main/AndroidManifest.xml"
fi
cd "$PROJECT"
flutter pub get
flutter analyze
flutter build apk --release
printf '\nAPK created: %s\n' "$PROJECT/build/app/outputs/flutter-apk/app-release.apk"
