# LingyMix

**LingyMix** is a cross-platform language learning and vocabulary training app built with Flutter.

The app helps you create and manage learning databases, practice words and sentences, track training results, and unlock custom achievements.

## Features

- Word, sentence, and missing-word training
- Normal and memory training modes
- Topic-based training
- Endless random training
- Configurable question count and timers
- Flexible selection of displayed and requested fields
- Learning language management
- Training history with detailed results
- Achievement system
- Custom achievement constructor
- Database import and export in JSON format
- Achievement import and export
- Ukrainian and English interface support
- Import of additional interface languages from JSON files
- Light, dark, and system theme modes
- Custom accent colors
- Adjustable interface text size
- Android and Windows support

## Screenshots

<p align="center">
  <img src="docs/screenshots/home.png" width="220" alt="Home screen">
  <img src="docs/screenshots/training_setup.png" width="220" alt="Training setup screen">
  <img src="docs/screenshots/training.png" width="220" alt="Training screen">
</p>

<p align="center">
  <img src="docs/screenshots/achievements.png" width="220" alt="Achievements screen">
  <img src="docs/screenshots/database.png" width="220" alt="Database screen">
  <img src="docs/screenshots/settings.png" width="220" alt="Settings screen">
</p>

## Installation

You can download the latest Android and Windows builds from the **Releases** section:

> GitHub → Releases → Latest release → Download `.apk` for Android or `.zip` for Windows

For Windows, extract the downloaded archive and run `lingymix.exe`.

## Build from source

Make sure Flutter is installed.

```bash
flutter pub get
flutter build apk --release
flutter build windows --release
```

Android build:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Windows build:

```text
build/windows/x64/runner/Release/
```
