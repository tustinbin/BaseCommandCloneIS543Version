# Flutter app (`base_command`)

Product client for the Base Command clone.

## Run (Windows)

Requires **Developer Mode** (Flutter plugins use symlinks) and Firebase Android config:

- Place `google-services.json` at `android/app/google-services.json` (gitignored)
- Copy `lib/firebase_secrets.example.dart` → `lib/firebase_secrets.dart` and paste your Android API key (gitignored — never commit). This is what IDE Run / hot restart use.
- Email/Password Auth + Firestore enabled on project `base-command-clone-is543`

```bash
cd app
flutter pub get
# Android emulator (recommended for Firebase Auth):
flutter run
```

Chrome/web is not configured for this Firebase app yet.

Prefer landscape. Mac: `flutter run` on iOS Simulator when Flutter + Xcode are installed there.

## Layout

- `lib/screens/` — Access, Hub (Shop ← Home → Decks), Sieges, Briefing, Battlefield, Results, Leaderboard, Deck editor
- `lib/assets/asset_paths.dart` — bundled asset path constants
- Seams later: **SiegeEngine**, **ProgressionService**

## Assets

Local junctions (gitignored; recreate after clone):

```powershell
powershell -ExecutionPolicy Bypass -File tool/link_assets.ps1
```

- `assets/art` → `../design/current/assets`
- `assets/content` → `../content`

Rebuild content JSON: `python content/build_from_bible.py` from repo root.
