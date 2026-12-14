# WordSpark ESL — Play Store & App Store Export Guide

## 1. Prerequisites
1. Open `E:\proj\vocab_game` in **Godot 4.8-stable**.
2. Install matching export templates via **Editor > Manage Export Templates > Download and Install**.
3. For Online Relay multiplayer beyond localhost/LAN, `MatchSession.DEFAULT_RELAY_URL` defaults to `wss://vocab-game-relay-server.onrender.com` (normalizing `https://` URLs automatically and auto-waking sleeping Render instances for up to ~30s). Custom relay servers can be configured under **⚙ Advanced** in the multiplayer lobby.

---

## 2. Android (Google Play Store — `.aab`)
1. In **Editor > Editor Settings > Export > Android**, configure your Android SDK & OpenJDK paths.
2. Open **Project > Export > Add... > Android**:
   - **Export Format**: `Export AAB` (`*.aab` required by Play Store).
   - **Architectures**: enable `arm64-v8a` (and `armeabi-v7a` if supporting older 32-bit devices).
   - **Package / Unique Name**: e.g. `com.yourstudio.wordsparkesl`.
   - **Permissions**: tick **`INTERNET`** (for Online Relay / ENet) and **`VIBRATE`** (for `MobileAdapter` haptics).
   - **Adaptive Icon / Launcher Icon**: point to `res://assets/app_icon.png`.
   - **Keystore**: generate a release `.keystore` outside the repo (`*.keystore` is ignored by `.gitignore`; passwords live in `.godot/export_credentials.cfg`).
3. Optional Deep Links (`vocabgame://join?code=XXXXXX`):
   - Install Android Build Template (**Project > Install Android Build Template**), then add an `<intent-filter>` in `android/build/AndroidManifest.xml` for scheme `vocabgame` host `join`.
4. CLI release export check:
   ```powershell
   New-Item -ItemType Directory -Force build\android
   & "E:\Setups\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe" --headless --path . --export-release "Android" build/android/wordspark.aab
   ```

---

## 3. iOS (Apple App Store — Xcode `.ipa`)
1. On macOS with Xcode installed, open **Project > Export > Add... > iOS**:
   - **App Store Team ID** & **Bundle Identifier** (e.g. `com.yourstudio.wordsparkesl`).
   - **Orientation**: `Sensor` (auto-rotates cleanly; verified at `1280x720`, `720x1280`, and `540x960` with Safe Area insets).
   - **App Icon / Launch Image**: `res://assets/app_icon.png` & `res://assets/splash.png`.
   - **URL Schemes** (for `vocabgame://join?code=XXXXXX`): register `vocabgame` under `CFBundleURLTypes` in the exported Xcode `Info.plist`.
2. Export the Xcode project (`build/ios/wordspark.xcodeproj`), test on a physical iPhone with notch/Dynamic Island to verify `DisplayServer.get_display_safe_area()` margins, then Archive & upload via Xcode Organizer.

---

## 4. Kid-Safe Store Compliance Checklist (Google Play Families / Apple Kids)
- **Local-first storage**: All stats, word mastery, and settings save strictly to `user://player_stats.json` (no external tracking SDKs).
- **Safe Multiplayer**: Online Relay uses anonymous 6-character room codes shared directly by friends/parents—no public chat, no unmoderated open matchmaking, and no personal data stored on the relay server.
- **Audio & Accessibility**: Includes independent Music/SFX/Voice sliders, **Reduce Motion**, and **Large Text Mode**.

---

## 5. Cloud Phone & Desktop Testing via GitHub Actions (`barichello/godot-ci`)
To build an Android test `.apk` and standalone Windows `.exe` online without installing Android SDK, OpenJDK, or Godot export templates locally:
1. Push your branch to GitHub (`origin` -> `teddyorkie/vocab_game`).
2. Open the repository **Actions** tab → select **Cloud Build & Export (Godot CI)** → click **Run workflow** (default image tag `4.7.2`, or change to `4.8` when available).
3. Wait for `test`, `export-android`, and `export-windows` to pass, then download:
   - **`WordSparkESL-android-debug`** (`WordSparkESL-debug.apk`): Transfer or download straight onto your Android phone and install (`Allow from this source` if prompted). Tested cleanly with Render `wss://...` relay or `LAN / Local (ENet)` on Wi-Fi.
   - **`WordSparkESL-windows`** (`WordSparkESL.exe`): Standalone Windows executable for desktop testing.
