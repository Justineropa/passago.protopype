# PassaGo driver app (Flutter)

Android app for tricycle drivers. Six main screens, built from the Stitch
designs, plus a few secondary screens and pop-ups:

1. Welcome
2. Driver Login
3. Schedule Selection (AM / PM shift and daily quota)
4. Driver Dashboard
5. Passenger Distribution (the terminal line)
6. Trip Records

Secondary screens: Trip mode, QR check-in, Shift summary, Settings,
permission explanations. Pop-ups: raise quota, end shift, leave queue,
Bluetooth pairing.

This is a school prototype. It uses six predefined demonstration accounts;
there is no phone number, SMS, password, or registration flow. Firebase
Anonymous Authentication operates behind the Demo Account Selector. Firestore
synchronizes the shared queue, profiles, shifts, trips, and passenger events
across devices. BLE button communication and terminal QR scanning remain handled
by the existing app services.

## Firebase setup

1. Create or select a Firebase project.
2. Enable **Authentication > Sign-in method > Anonymous**.
3. Create a Firestore database.
4. Register the Android app with package name `com.passago.passago_app`.
5. Download `google-services.json` and place it at
   `passago_app/android/app/google-services.json`.
6. Add the Google Services Gradle plugin to the Android project:
   - settings/build plugin configuration for `com.google.gms.google-services`
   - apply `com.google.gms.google-services` in `passago_app/android/app/build.gradle.kts`
   If using FlutterFire CLI, run `dart pub global activate flutterfire_cli`,
   `flutterfire configure`, and commit the generated `firebase_options.dart`.
7. Deploy `firestore.rules` with Firebase CLI or Firebase Console.
8. Run `flutter pub get` and `flutter run`.

## Firestore structure

- `drivers/{driverId}`: profile, body number, quota, passenger count, shift and queue status.
- `terminals/demo_terminal_01/queue/{driverId}`: terminal arrival order and queue status.
- `shifts/{shiftId}`: active/ended shift records.
- `trips/{tripId}`: individual trip records.
- `passenger_events/{eventId}`: stable app/BLE event IDs for duplicate protection.

Queue priority considers only the first three eligible arrivals. It prioritizes
lowest quota completion, then fewer passengers, then earliest arrival. A
maximum-skips rule prioritizes a driver who has been skipped twice.

## How the app behaves

- The driver starts an AM or PM shift and sets a **daily quota**. The quota
  can be raised during the shift, never lowered.
- To join the **queue** the driver scans the terminal QR code (simulated for
  now). New drivers go to the end of the line.
- The line is shared through Firestore by all connected demo phones. The
  **Next** driver is chosen from the first 3 eligible arrivals: lowest quota
  completion, fewer passengers, earliest arrival, and the existing two-skip
  fairness rule. The app only shows this; it cannot control who receives a
  passenger.
- Passengers are counted with the **+1 button** in the app or the physical
  button. The app works with no device at all.
- The **first registered passenger starts a trip**, from the queue or from
  the street. The app switches to **Trip mode** (big count, big +1,
  press-and-hold **End trip**).
- The shift ends when the **quota is reached** (after the current trip), when
  the driver ends it, or when the **scheduled hours** run out. A summary is
  shown.
- A driver on break is out of the queue and rejoins at the end.

## First-time setup

The repo has the Dart code but not the generated Android project files.
Generate them once, inside this folder:

```
cd passago_app
flutter create --platforms=android --org com.passago .
flutter pub get
flutter test
flutter run
```

`flutter create .` only adds the missing Android files. It does not replace
the code in `lib/`. Commit the new `android/` folder to GitHub afterwards.

If you already have a working project folder from earlier, you can instead
copy these four things from this folder into it and choose Replace:
`lib/`, `test/`, `assets/` and `pubspec.yaml`.

`flutter run` works on a USB-connected phone (USB debugging on) or an
emulator. The first run takes a long time. Later runs are much faster.

## Try it

1. Tap **Choose Demo Driver** and select any of the six demonstration accounts.
   Selection signs in immediately and is restored when the app is reopened.
2. Pick a shift, set a quota (try 3), and start the shift.
3. Dashboard: tap **Join queue**, then **Simulate scan success**.
   Distribution shows your place in the shared line. Switch accounts in
   Settings to add more demo drivers to that same queue.
4. Tap **+1 passenger**. Trip mode opens. Tap +1 again for more passengers.
5. Press and hold **End trip** for 2 seconds. Repeat until you reach the
   quota. The shift summary appears after the trip that reaches it.
6. Settings also has demo tools: simulate a Bluetooth connection loss, and
   reset all demo data.

## Folder guide

```
lib/
  main.dart                  app start, text-size setting, forced light mode
  theme.dart                 ALL colors and shapes (flat style)
  models.dart                shared data types
  data/mock_data.dart        terminal QR/name constants
  data/demo_data_store.dart  local cache for per-driver data
  logic/queue_logic.dart     the queue rules (pure code, tested)
  state/app_state.dart       shift, quota, queue, trips, counting rules
  services/
    passenger_button_service.dart  Bluetooth button interface + simulator
  widgets/                   shared widgets, pairing sheet, quota sheet
  screens/                   all screens
test/                        logic tests and a smoke test
assets/
  branding/                  logo files (see its README)
  app_icon/                  app icon source images (see its README)
  design_reference/          optional Stitch/Figma exports, not used by the app
```

## Logo and app icon

Put the logo PNGs in `assets/branding/` with the file names listed in its
README. Until they are there, the app shows a plain text placeholder.

The Android launcher icon is generated from the source PNGs in
`assets/app_icon/` using the `flutter_launcher_icons` configuration in
`pubspec.yaml`. After replacing the artwork, regenerate the launcher assets
with `dart run flutter_launcher_icons`, then rebuild the app.

## What is simulated / still to build

- Firebase project configuration and `google-services.json` must be supplied
  before cross-phone synchronization is available.
- **Fares, GPS-based trip lock, and in-app admin tools:** not in this prototype.
- Trip mode does not detect movement. The warning and the hold-to-end button
  only reduce accidental taps. It is not a full safety lock.
- Shifts started outside their scheduled hours do not end by themselves at
  the scheduled time (so a demo does not end instantly).
