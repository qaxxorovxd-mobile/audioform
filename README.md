# Audioform

**Offline AI transcriber for iOS & Android.** Speech → text entirely on the device:
no servers, no API keys, no account. The internet is only used once, to download a model.

## Features

- First-launch flow: choose app language (O'zbekcha / English / Русский) → what the app does → pick & download a model
- Whisper models (int8, via [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)): Tiny · Base · Small · Medium · Large v3 Turbo
  - resumable downloads, cached on device, switch between downloaded models, delete any time
- Record (16 kHz WAV) with live waveform, pause/resume
- Import audio (mp3, m4a, wav, ogg, flac…) and video (mp4, mov…) — decoded natively (MediaCodec / AVFoundation)
- Silero VAD segmentation → accurate timestamps, no hallucinations on silence, unlimited length
- Automatic language detection or a fixed language (uz, en, ru, tr, kk, …)
- Offline translation to English (Whisper `translate` task)
- Player with waveform, ±15 s, 0.75–2× speed, tap a sentence to jump to it
- Export TXT / SRT / VTT, share audio, favorites, search, history (SQLite)
- iOS 18-style light UI: system blue & red on a warm cream canvas, spring animations, haptics

## Build

```bash
flutter pub get
flutter build apk --release --split-per-abi   # Android
flutter build ipa                              # iOS (on macOS)
```

The app icon is rendered from code for every size: `python tool/make_icons.py`.

## Architecture

```
lib/
  core/         theme (colors, type, motion) · l10n (uz/en/ru)
  services/     catalog · model_manager (downloads) · engine (isolate: VAD + Whisper)
                store (SQLite) · settings · app_state (queue, export)
  ui/           onboarding · home · recorder · detail · settings · widgets
android/…/MainActivity.kt   native audio/video → 16 kHz PCM decoder
ios/Runner/AppDelegate.swift  same decoder with AVAssetReader
```
