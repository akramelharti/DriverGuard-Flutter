# DriverGuard — Project Overview (Flutter)

**Real-time driver fatigue / drowsiness detection — Flutter app, fully on-device.**

DriverGuard watches the driver's face through the **front camera**, measures how open the eyes are and how the head is tilted, and raises escalating alerts (visual → vibration → emergency SMS → SOS call) when it detects drowsiness or fatigue. All face analysis runs **on the phone**; no camera image or video is recorded, saved, or uploaded.

---

## 1. What it does, end to end

```
Front camera (package:camera, NV21 frames)
      │  every frame, on-device — only ~10 per second are analysed
      ▼
Google ML Kit face detection ──►  Face { leftEyeOpenProbability,
      │                                  rightEyeOpenProbability,
      │  (numbers only — no image         headEulerAngleX / Y }
      │   leaves this layer)
      ▼
frameFromFaces ──►  ear = (leftEyeOpen + rightEyeOpen) / 2   (0 = closed, 1 = open)
      │              + head pitch / yaw
      ▼
FatigueEngine
   • PERCLOS tracker (30 s window)
   • Blink-rate counter (60 s window)
   • Drowsy-frame counter
   • Alert level = SAFE / WARNING / DANGER
      ▼
MonitorScreen (HUD + alarms + session logging)
```

1. **Capture** — `CameraView` opens the front camera with `package:camera` and listens to its image stream (NV21 on Android, BGRA on iOS).
2. **Per-frame result** — Google **ML Kit** returns, for the first face, `leftEyeOpenProbability`, `rightEyeOpenProbability` (0–1) and the head's pitch / yaw (`headEulerAngleX / Y`). Only these **numbers** are used; the pixels never leave the detector.
3. **EAR proxy** — `frameFromFaces` averages the two eye-open probabilities into a single **EAR** value (Eye Aspect Ratio proxy): `1.0` = wide open, `0.0` = fully closed.
4. **Fatigue logic** (`FatigueEngine`) — feeds EAR into the trackers and decides an **alert level**.
5. **Alerts** (`MonitorScreen` + `AlertSystem`) — shows live metrics, flashes the screen, vibrates, plays an alarm, and (optionally) texts / calls for help.
6. **Log** (`SessionLogger` + `SessionStore`) — records a session summary (numbers only) you can review and export later.

---

## 2. The metrics (HUD labels explained)

| Label | Meaning | How it's computed | "Bad" when |
|---|---|---|---|
| **EAR** (Eye Aspect Ratio) | How open the eyes are | Average of ML Kit left/right eye-open probability (0–1) | Below the sensitivity threshold (eyes closing) |
| **PERCLOS** | % of time eyes are closed over the last **30 s** — the standard drowsiness measure (Wierwille, 1994) | share of samples with `EAR < threshold` | Above threshold (e.g. >15% on Medium) → **DANGER** |
| **Blinks/min** | Blink rate over the last **60 s** | counts closed→open transitions | >35 or <8 (abnormal blinking) |
| **Head pitch** | Vertical head tilt (head-drop / nodding off) | ML Kit `headEulerAngleX`, in degrees | large tilt |
| **Risk score** (0–100) | Overall fatigue risk for the whole session | combines max PERCLOS + blink rate + number of drowsy/fatigue events ÷ minutes | shown at session end / in Stats |

**Alert levels:**

| Level | Badge / Banner | Trigger | Reaction |
|---|---|---|---|
| 🟢 **SAFE** | "Alert" · *Normal driving* | normal | none |
| 🟡 **WARNING** | "Drowsy" · *Eyes closing — stay focused* | eyes below threshold for N consecutive frames | haptic + short vibration |
| 🔴 **DANGER** | "Fatigue" · *Pull over immediately* | PERCLOS over threshold | looping alarm + sustained vibration + red screen flash; **SMS after >10 s, SOS call after >20 s** |

**Sensitivity** (Settings → LOW / MEDIUM / HIGH) shifts all thresholds at once — HIGH triggers earlier/more often:

| | EAR threshold | PERCLOS threshold | Drowsy frames |
|---|---|---|---|
| LOW | 0.21 | 20% | 60 |
| MEDIUM | 0.25 | 15% | 48 |
| HIGH | 0.28 | 10% | 36 |

The "frames" assume ~10 analysed frames per second (48 frames ≈ 4.8 s of closed eyes on Medium).

---

## 3. The alert system (`AlertSystem`)

- **WARNING** → a haptic + a 300 ms vibration (rate-limited to once per 1.5 s).
- **DANGER** → starts a looping alarm sound (BEEP / SIREN / CHIME), a repeating vibration pattern and an error haptic, and raises the device **media volume to 80 %** (restored afterwards); the screen also flashes red (`DangerFlash`). Dropping from DANGER to WARNING keeps the alarm until the driver is fully back to SAFE.
- **Emergency SMS** → if DANGER lasts **more than 10 s continuously** and at least one **emergency contact** (up to 3) is set, every contact is texted *"DriverGuard ALERT: sustained fatigue detected. Please check on the driver."*
  - Android: sent **silently** through `SmsManager` once the SMS permission is granted (native `MethodChannel`). If the permission is missing or every send fails, the system SMS composer opens pre-filled instead.
  - iOS: silent SMS isn't allowed, so the composer is opened (needs a tap).
  - Fires **once** per danger episode.
- **SOS call** → if DANGER lasts **more than 20 s**, the SOS number (default `19`) is dialled — directly on Android with the call permission, otherwise the dialer opens pre-filled. Also once per episode.
- **Mute** (Monitor button, or *Mute all alerts* in Settings) → visual alerts only, no sound/vibration. (The Flutter app no longer has a Snooze button.)
- The SMS / call permissions are requested up front when the Monitor screen opens (you can't prompt an unresponsive driver at the moment they're needed).
- The alarm sounds are bundled in `assets/sounds/`; their playback gains are tuned per file (the siren WAV is mastered very loud).

---

## 4. Face detection — 100% on-device

Face detection runs entirely on the phone via `google_mlkit_face_detection` (Google **ML Kit**). There is **no cloud detection and no network call for analysis** — every frame is processed locally and immediately discarded. Only *numbers* (eye-openness + head angles) reach the app logic, so **no image ever leaves the device.**

---

## 5. Screens & features

- **Onboarding** — four intro slides (first launch only).
- **Auth** — phone number + password sign-in / sign-up / password reset (Supabase).
- **Home** — start a monitoring session; shows the last session at a glance.
- **Monitor** (the live screen) — full-screen front-camera preview with a HUD: session timer, status badge, live EAR / PERCLOS / Blinks, gauge bars (EAR, PERCLOS, head pitch), the alert banner, a "No face detected" prompt, and the **Mute / End** controls. Keeps the screen awake while active.
- **Stats** — session history, risk score, an event-timeline chart, and **Export report** (generates a self-contained **HTML** report of the session's numbers and opens the share sheet).
- **Settings** — Theme (system/light/dark), Language (EN/FR), Detection sensitivity, Alert sound, Auto-start when charging, Mute all alerts, Break reminders, up to 3 Emergency contacts, SOS number, Log out / Delete account.

---

## 6. Privacy & data — what is and isn't stored

**Camera / video: nothing is recorded or saved.**
- Frames are analysed on-device by ML Kit and **immediately discarded**. There is **no video recording, no photo capture, no frame written to disk, and no image upload** anywhere in the app.
- No microphone permission is requested.

**What is stored — locally on the device (never camera data):**
- **Session history & settings** — saved with `shared_preferences` in the app's private storage: numeric metrics (EAR/PERCLOS averages, blink rate, risk score) and event logs (timestamps, EAR/PERCLOS values, type). Last 50 sessions.
- **Exported report** — an **HTML** file of session numbers written to the temp directory, then shared through the OS share sheet (only when you tap Export).

**Cloud (Supabase), only when signed in:** the same numbers — session metrics/events and the settings JSON — are synced to the account's own rows (Row-Level Security). The data format is identical to the React Native app, so either app can read the other's data.

---

## 7. Tech stack

- **Flutter 3.47 / Dart 3.13**
- **camera** + **google_mlkit_face_detection** (ML Kit, on-device)
- **provider** (state) · **shared_preferences** (persistence) · **supabase_flutter** (auth + sync)
- **audioplayers**, **vibration**, `HapticFeedback`, **flutter_local_notifications**, **battery_plus**, **wakelock_plus**, **share_plus**, **url_launcher**, **permission_handler**
- Android-only native bits in Kotlin (`MainActivity.kt`): silent SMS, direct call, media volume
- Backend: Supabase phone auth + `sessions` / `user_settings` tables + `reset-password` / `delete-account` edge functions (see `SUPABASE_SETUP.md`)
