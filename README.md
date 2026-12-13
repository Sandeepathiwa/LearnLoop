# LearnLoop

LearnLoop is a Flutter and Dart Android app for the Education and Learning coursework area. Students turn mistakes into revision cards by recording a subject, the question or mistake, and the correction.

## Run the Android app

Open this folder in Android Studio, run `flutter pub get`, and select an Android emulator or USB-connected Android phone. Use the **Run** action to launch `lib/main.dart`.

For a build from source, Android Studio must have the Android SDK and the side-by-side NDK version requested by Flutter. This project used NDK 28.2.13676358 during Gradle configuration.

You can log, edit, delete, search, and review mistakes without starting the server. Android stores the records in the app's private files directory.

## Connect the backend

1. From the project folder, run `powershell -File .\Start-Sync.ps1` or `python backend/server.py`.
2. In LearnLoop, open **Sync settings** from the top bar.
3. Select **Emulator** if the app runs in the Android emulator. For a USB phone, enable USB debugging, run `adb reverse tcp:8765 tcp:8765` on the laptop, and select **USB phone**.
4. Tap **Sync now**. The waiting count clears after the server accepts the changes.

The backend database is `backend/learnloop.sqlite` and the table definition is in `backend/schema.sql`. The installed database contains five sample study records. To generate the same sample dataset in another copy, run `python backend/setup_database.py --demo`. Omit `--demo` to initialize an empty database. The app keeps a separate offline snapshot in Android private storage.

The server binds to the laptop's loopback interface. The emulator uses `10.0.2.2:8765`, and a USB phone uses its reversed loopback port. The app uses a single shared study collection and a local demo token. A public deployment would require HTTPS and per-user authentication.

## Screens

| Screen | Function |
| --- | --- |
| Today | Shows records due for review and pending sync changes. The custom ReviewMeter visualizes review readiness. |
| Library | Searches by subject, mistake or correction and opens records for editing and confirmed deletion. |
| Log or edit a mistake | Validates and saves the subject, mistake and correction. |
| Review | Reveals corrections and schedules a repeat review after ten minutes or three days. |
| Progress | Summarizes reviews and mistake counts by subject. |
| Sync records | Displays the local and pending counts, selects the device connection, and retries sync. |

## Architecture

```mermaid
flowchart TD
    Views[Flutter views and ReviewMeter] --> Store[ChangeNotifier MistakeStore]
    Store --> Model[Mistake model]
    Store --> Repository[MistakeRepository]
    Repository --> Snapshot[(Android private JSON snapshot)]
    Repository --> API[Python POST /sync]
    API --> DB[(SQLite mistakes table)]
```

The views observe the store with `ListenableBuilder`. The store validates operations, schedules review dates, and tracks pending changes. The repository handles device storage and HTTP. The Android activity exposes the private directory over a Flutter method channel. Material UI provides Material 3 widgets, and Flutter Test runs the automated checks.

## Offline data and sync

The local snapshot stores both the current records and the queued changes. A record contains a generated ID, subject, prompt, correction, review count, and next due date. A deletion queues a tombstone with the ID and a deletion flag. Editing the same item repeatedly replaces its earlier queued update.

```mermaid
flowchart LR
    Edit[Create, edit, review or delete] --> Local[Save records and pending change together]
    Local --> Sync[Send pending changes]
    Sync --> DB[Apply batch in a SQLite transaction]
    DB --> Snapshot[Return current records]
    Snapshot --> Done[Save result and clear queue]
    Sync --> Fail[Retain local records and queue on failure]
```

`GET /health` reports readiness. `POST /sync` validates a batch, creates or updates rows using their record IDs, deletes rows marked for removal, and returns the current collection. Replaying the same batch converges to the same stored state. When clients submit conflicting edits, the server applies the last received update.

## Tests

Run `flutter analyze`, `flutter test`, and `python -m unittest discover -s backend`. The suite checks dashboard navigation, offline CRUD and review persistence, and sync retry after server rejection. For an Android smoke test, save a new mistake, restart the app, verify it appears in the library, then sync it while the backend is running.

## Build a signed release

The editable project root is the folder containing `pubspec.yaml`. For the local copy on this laptop, release signing is configured through the ignored `android/key.properties` file. Keep the signing key and this file private. The source ZIP excludes both.

From the project root, run:

```powershell
flutter pub get
flutter build apk --release --target-platform android-arm64,android-x64
```

The signed APK is written to `build/app/outputs/flutter-apk/app-release.apk`. The build targets 64-bit Android phones and x86-64 Android emulators. On a different computer, create your own signing key and an `android/key.properties` file with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword` before building a signed release.

The application covers the coursework implementation and has automated tests. The formal report, presentation, and submission URLs are separate coursework deliverables.

