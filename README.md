# DriverGuard (Flutter)

Real-time **driver fatigue / drowsiness detection**. The camera watches the
driver's face, measures how open the eyes are and how the head is tilted, and
raises escalating alerts — screen flash → vibration + alarm → emergency SMS →
automatic call to an SOS number.

This is the **Flutter port** of the original React Native (Expo) app that lives
in the sibling folder `DriverGuard React Native`. Same features, same screens,
same backend, same data format. All face analysis runs **on the phone**; no
image is ever recorded, stored or uploaded.

---

## Run it on your phone (Android)

1. **Phone:** enable *Developer options* → *USB debugging*, plug it in and accept
   the "Allow USB debugging?" prompt.
2. **PC**, in this folder:

   ```powershell
   flutter pub get
   flutter devices          # your phone must be listed
   flutter run              # debug build, hot reload
   flutter run --release    # recommended for real use: much smoother face detection
   ```

   (With several devices attached: `flutter run -d <device-id>`.)
3. Or build an APK to copy to the phone:

   ```powershell
   flutter build apk --release
   # -> build\app\outputs\flutter-apk\app-release.apk
   ```

First launch: allow **Camera** (and later **SMS** / **Phone** when you set
emergency contacts / an SOS number). Sign in with a phone number + password
(the same Supabase accounts as the React Native app).

> **⚠ The Supabase backend must be reachable to sign in.** The project URL in
> `lib/config/app_config.dart` (`wvjitlpmzgnfbufthabc.supabase.co`) did **not
> resolve in DNS** when this port was tested (Nov 2026), even from the PC — the
> free-tier project is most likely paused or deleted, which blocks login in the
> React Native app too. Restore it in the Supabase dashboard, or create a new
> project following `SUPABASE_SETUP.md` and put its URL / anon key in
> `app_config.dart`.
>
> Meanwhile you can try everything except cloud sync (camera, detection, alerts,
> stats, settings) by skipping the login — a developer flag that is **off by
> default**:
>
> ```powershell
> flutter run --release --dart-define=SKIP_AUTH=true
> ```

> **Android SDK prerequisites.** The build needs the Android **NDK** and
> **CMake** (some first-party Flutter plugins compile native code). If Gradle
> reports `Android sdkmanager did not install NDK ...`, install them once:
>
> ```powershell
> $a = "$env:LOCALAPPDATA\Android\sdk\cmdline-tools\latest\bin\android.exe"
> & $a sdk install "ndk/28.2.13676358"
> & $a sdk install "cmake/3.10.2.4988404"
> ```
>
> (Use the `ndk/…` form: Gradle's own auto-install passes `ndk;…`, and the
> `;` gets split by Windows batch parsing.)

The Android package is `com.driverguard.driverguard` — deliberately different
from the RN app's `com.driverguard.app`, so both can be installed side by side.

---

## How it works

```
Front camera  (package:camera, NV21 frames, ~10 analysed per second)
      │  on-device
      ▼
Google ML Kit face detection  →  Face { leftEyeOpenProbability,
      │                                 rightEyeOpenProbability,
      │  (numbers only)                 headEulerAngleX (pitch), headEulerAngleY (yaw) }
      ▼
frameFromFaces:  EAR proxy = (left + right) / 2      (1 = open, 0 = closed)
      ▼
FatigueEngine  →  PERCLOS (30 s window) · blink rate (60 s) · drowsy-frame streak
      ▼
Alert level  SAFE / WARNING / DANGER   →   AlertSystem + HUD + SessionLogger
```

| Level | Trigger | Reaction |
|---|---|---|
| 🟢 SAFE | normal | none |
| 🟡 WARNING | eyes below the EAR threshold for N consecutive frames | haptic + 300 ms vibration |
| 🔴 DANGER | PERCLOS above the threshold | looping alarm, vibration pattern, red flash, media volume → 80 % |

DANGER for **more than 10 s** → SMS to every emergency contact (silent on
Android once the SMS permission is granted, otherwise the composer opens).
DANGER for **more than 20 s** → the SOS number is called (direct on Android once
the call permission is granted, otherwise the dialer opens). Mute (the Monitor
button, or *Mute all alerts* in Settings) silences the alarm sound and vibration
only; the emergency SMS and call still go out on time. The Monitor screen
only has Mute and End buttons; the old Snooze button was removed on request.

| Sensitivity | EAR threshold | PERCLOS threshold | Drowsy frames |
|---|---|---|---|
| Low | 0.21 | 20 % | 60 |
| Medium | 0.25 | 15 % | 48 |
| High | 0.28 | 10 % | 36 |

---

## Design

A minimal look inspired by Xiaomi's HyperOS / website and Samsung One UI:

- **Palette** (`lib/theme/app_colors.dart`): monochrome canvas (true black for
  OLED in dark mode, soft grey with white cards in light mode) and a single
  orange accent. Red / amber / green appear only to communicate driver state.
- **Type**: Inter for text and Inter Display for headlines and big numbers
  (bundled in `assets/fonts`, SIL Open Font License).
- **Structure**: One UI–style large titles that collapse as you scroll,
  grouped rounded cards with small section labels, pill buttons, dialogs
  anchored near the bottom (thumb reach), and a floating frosted-glass tab bar.
- **App icon**: black shield and road with an orange arrow, on white. The
  original artwork is `assets/logo/icon/DriverGuard_Icon_Master.jpg`; the other
  files in that folder (adaptive-icon foreground, themed-icon monochrome layer,
  splash images) are derived from it, and `assets/logo/DriverGuard_Icon.png` is
  the rounded version used inside the app. After changing them, run
  `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`
  (settings are at the bottom of `pubspec.yaml`).
- **Monitor**: the camera fills the screen; timer, status, readouts and
  controls sit on frosted glass. DANGER / WARNING pulse as a glow around the
  screen edges so the centre stays readable.

---

## Project layout

```
lib/
├─ main.dart                  wiring: prefs → Supabase → sync → stores → UI
├─ app.dart                   MaterialApp: theme + language + routes
├─ config/app_config.dart     Supabase URL / anon key, constants
├─ models/                    enums, AppSettings, DriveSession, DrowsinessEvent, FatigueMetrics
├─ theme/                     palettes (dark/light), spacing, typography, ThemeData
├─ i18n/                      EN + FR dictionaries, context.t() / context.tr()
├─ utils/                     EAR + head pose maths, PERCLOS / blink / risk score,
│                             formatters, HTML report export, phone helpers
├─ store/                     SessionStore (persisted), AuthStore
├─ engine/                    FatigueEngine, camera-frame → ML Kit conversion
├─ services/                  AlertSystem (+ AlertPlatform), SessionLogger, SyncService,
│                             AccountService, NotificationService, AutoStartService, NativeBridge
├─ widgets/                   CameraView, HUDOverlay, GaugeBar, AlertBanner, DangerFlash,
│                             PulseButton, EventTimelineChart, RiskRing, Panel, StatusBadge,
│                             LargeTitleScrollView, FloatingNavBar, Glass, PillButton, …
└─ screens/                   Onboarding, Auth, Home, Monitor, Stats, Settings (+ shell, root gate)

android/app/src/main/kotlin/…/MainActivity.kt   direct SMS · direct call · media volume
supabase/functions/reset-password/              edge function used by "Forgot password?"
SUPABASE_SETUP.md                                backend setup (unchanged from the RN project)
test/                                            unit + widget tests
```

### React Native → Flutter mapping

| React Native / Expo | Flutter |
|---|---|
| `react-native-vision-camera` + `…-face-detector` (ML Kit) | `camera` + `google_mlkit_face_detection` |
| `zustand` + `AsyncStorage` | `provider` (`ChangeNotifier`) + `shared_preferences` |
| `@supabase/supabase-js` | `supabase_flutter` |
| `@react-navigation` (stack + tabs) | `Navigator` + a state-driven `RootGate` + bottom tab shell |
| `react-native-reanimated` | `AnimationController` / implicit animations |
| `react-native-svg` (timeline chart) | `CustomPainter` |
| `expo-audio` | `audioplayers` |
| `expo-haptics`, RN `Vibration` | `HapticFeedback`, `vibration` |
| `expo-sms` (composer), `Linking` | `url_launcher` (`sms:` / `tel:`) |
| `modules/direct-sms`, `phone-call`, `system-volume` (Kotlin) | one `MethodChannel` in `MainActivity.kt` |
| `expo-notifications` | `flutter_local_notifications` |
| `expo-battery` | `battery_plus` |
| `expo-keep-awake` | `wakelock_plus` |
| `expo-file-system` + `expo-sharing` | `path_provider` + `share_plus` |
| `@expo/vector-icons` (Ionicons) | `ionicons` (same glyph set) |
| `PermissionsAndroid` | `permission_handler` |

### Intentional differences from the RN app

* **"Mute all alerts" (Settings) now works.** In the RN app that switch was
  stored but never read by the alert system; here it drives the same mute flag
  as the Monitor screen's button.
* **Frame throttling happens before ML Kit**, not after: frames are dropped to
  ~10 fps before analysis (cheaper on battery than analysing every frame).
* **Auto-start on charging** triggers only on the *unplugged → charging*
  transition (what the RN code's comment described), not on every battery event.
* **No microphone permission** is requested or declared (the RN manifest listed
  `RECORD_AUDIO` although audio is never recorded).
* Contact / SOS numbers are stripped of spaces, dashes and parentheses before
  being texted / dialled.
* Camera / detector failures show up in the HUD's "Detection error" card
  (the RN app had that card but never populated it), as a short one-line message.
* An unreachable server shows a friendly "Can't reach the server…" message on the
  login form instead of the raw exception text.
* The opt-in `SKIP_AUTH` developer flag (see above) has no RN equivalent.

The alarm gains (`SIREN 0.02`, `BEEP 0.2`, `CHIME 3→1`) are copied verbatim: the
siren WAV is mastered very loud, which is why its playback gain is tiny.

---

## Tests

```powershell
flutter analyze
flutter test
```

Covers the detection maths and trackers, the fatigue engine (alert levels,
event logging), the alert escalation timing (10 s SMS / 20 s call, mute,
snooze, fallbacks), store persistence + migration, JSON/Supabase row mapping,
i18n key parity, the camera-frame converters and the main screens/widgets.

## Notes

* **Release builds need `android/app/proguard-rules.pro`.** R8 strips the
  constructors ML Kit instantiates reflectively; without the rule in that file,
  face detection works in debug but fails in release (`InputImageConverterError`).
  Keep the file if you ever customise the Android build.
* A smaller APK for a single phone: `flutter build apk --release --split-per-abi`
  (use `app-arm64-v8a-release.apk` on almost every modern phone).
* **iOS** is configured (permissions, orientation) but untested — it needs a Mac.
  ML Kit's iOS packaging needs extra Xcode steps; see the
  [`google_mlkit_face_detection` README](https://pub.dev/packages/google_mlkit_face_detection).
  Silent SMS / calls / volume changes are Android-only (iOS falls back to the
  system composer / dialer).
* Keep this project **outside OneDrive** (it lives in `C:\dev\DriverGuard Flutter`).
  Inside a synced folder, OneDrive turns freshly built files into cloud
  placeholders, and Android builds then fail with "Cannot snapshot … not a
  regular file" or "Unable to delete directory". Don't work around it with a
  junction or symlink for `build/` either: Flutter then records the same file
  under two paths, deletes `libapp.so` as "stale", and the APK crashes on launch.
* DriverGuard is a research / personal-use tool and is **not certified** to
  replace responsible driving. Always pull over when fatigued.
