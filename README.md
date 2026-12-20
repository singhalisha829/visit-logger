# Visit Logger

Visit Logger is a small Flutter phone app for field agents. Log a shop name, visit outcome, and note; see visits from the phone's local calendar day; and see the sync status for each visit. Visits are saved to SQLite on the phone before sync starts, so they remain available offline and after the app restarts.

## Run on Android

Install Flutter and Android Studio, then connect an Android phone with USB debugging enabled or start an Android emulator. From the project root, run:

```sh
flutter pub get
flutter devices
flutter run -d <android-device-id>
```

The app starts on the today's visits screen. Use **Log visit** to add a shop visit. Turn on **Simulate offline** to make sync requests fail, then turn it off to retry them.

## Run tests

```sh
flutter test
```

The tests use SQLite's FFI implementation so the database and sync behavior can run under `flutter test` without a phone.

## Sync design

- A visit gets a UUID and is inserted into local SQLite with `pending` status before a sync attempt.
- The sync manager loads every unsynced visit, including visits from earlier days. The list screen filters only the displayed visits to today in the phone's local timezone.
- Each visit moves through `pending`, `syncing`, and `synced`, or to `failed` if the request fails. Failed requests retry on a timer with increasing delays, and the user can request a retry from the screen.
- Only one sync run is active at a time. A save made during a run requests another queue scan when that run finishes.
- At launch, visits left as `syncing` are reset to `pending`. The app also tries to sync on launch and when it resumes.
- The fake server uses visit IDs to ignore duplicate submissions during the current app process. It forgets received IDs when the app restarts. The **Simulate offline** switch is also in memory and resets to off when the app restarts.

## Limitations

Sync uses an in-process fake server, not a real endpoint. Its received-ID set is not persistent across restarts, so an interrupted request that the server accepted could be accepted again after a restart. The offline switch is for demonstration and does not detect actual network connectivity. There is no background sync after the app is closed.

## What I'd do next

Connect the sync service to a real API with persistent idempotency keys, add connectivity-aware retries and background sync, and test the flow on a physical Android device with airplane mode and process termination.

## Tested on

The `flutter test` suite was run on a macOS development host. The Android app has not yet been run on a device or emulator.
