# WordSpark ESL — Play Store & App Store Export Guide

## 1. Prerequisites
1. Open the repository in **Godot 4.7.2+** (tested locally on `4.8-stable` and remotely on `barichello/godot-ci:4.7.2`).
2. Install matching export templates via **Editor > Manage Export Templates > Download and Install**.
3. For Online Relay multiplayer beyond localhost/LAN, `MatchSession.DEFAULT_RELAY_URL` defaults to `wss://vocab-game-relay-server.onrender.com` (normalizing `https://` URLs automatically and auto-waking sleeping Render instances for up to ~35s). Custom relay servers can be configured under **⚙ Advanced** in the multiplayer lobby.

---

## 2. Android (Google Play Store — `.aab`)
1. In **Editor > Editor Settings > Export > Android**, configure your Android SDK & OpenJDK paths (minimum SDK `24`, target SDK `36` for Play Store).
2. In **Project > Export > Android** (`export_presets.cfg`):
   - **Export Format**: `Export AAB` (`*.aab` required by Play Store; Gradle + R8 minification enabled automatically in CI for release builds).
   - **Architectures**: enable `arm64-v8a` and `armeabi-v7a`.
   - **Package / Unique Name**: locked to `com.teddyorkie.wordsparkesl`.
   - **Permissions**: tick **`INTERNET`** (Online Relay / ENet / GPGS) and **`VIBRATE`** (`MobileAdapter` haptics).
   - **Adaptive Icon / Launcher Icon**: `res://assets/app_icon.png`.
   - **Keystore**: generate a release `.keystore` outside the repo (`*.keystore` is ignored by `.gitignore`; passwords stay outside git).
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
- **Local-first storage**: All stats, word mastery, and settings save strictly locally to `user://player_stats.json` (zero third-party ad networks or analytics/tracking SDKs).
- **Optional Google Play Games Services (Android)**: Achievements and Leaderboards work when signed in, while single-player lessons and local progress continue to work cleanly without sign-in (supporting supervised / Family Link accounts).
- **Safe Multiplayer**: Online Relay uses anonymous 6-character room codes shared directly by friends/parents—no public chat, no unmoderated open matchmaking, and no personal data persisted on the relay server.
- **Audio & Accessibility**: Includes independent Music/SFX/Voice sliders, **Reduce Motion**, and **Large Text Mode**.

---

## 5. Cloud Phone & Desktop Testing via GitHub Actions (`barichello/godot-ci`)
To build an Android test `.apk` and standalone Windows `.exe` online without installing Android SDK, OpenJDK, or Godot export templates locally:
1. Push your branch to GitHub (`origin` -> `teddyorkie/vocab_game`).
2. Open the repository **Actions** tab → select **Cloud Build & Export (Godot CI)** → click **Run workflow** (default image tag `4.7.2`, or change to `4.8` when available).
3. Wait for `test`, `export-android`, and `export-windows` to pass, then download:
   - **`WordSparkESL-android-debug`** (`WordSparkESL-debug.apk`): Transfer or download straight onto your Android phone and install (`Allow from this source` if prompted). Connects by default to `wss://vocab-game-relay-server.onrender.com` (Render cold starts may take ~30s) or switches under **⚙ Advanced** to `LAN / Local (ENet)`.
   - **`WordSparkESL-windows`** (`WordSparkESL.exe`): Standalone Windows executable for desktop testing.

---

## 6. Google Play Store `.aab` Release Guide (GitHub CI)

### Step A: Generate Your Private Upload Keystore (Once on Windows)
Keep this file outside the git repo (`$env:USERPROFILE`) and never lose or commit it:
```powershell
keytool -genkeypair -v -keystore "$env:USERPROFILE\wordspark-upload.keystore" `
  -alias wordspark_upload -keyalg RSA -keysize 2048 -validity 10000 `
  -dname "CN=WordSpark ESL, OU=Mobile, O=TeddyOrkie, C=VN"
```
Copy its Base64 string to your clipboard:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\wordspark-upload.keystore")) | Set-Clipboard
```

### Step B: Configure GitHub Repository Secrets
On GitHub → **Settings > Secrets and variables > Actions > New repository secret**, add:
1. **`ANDROID_KEYSTORE_BASE64`**: Paste clipboard output from Step A.
2. **`ANDROID_KEYSTORE_ALIAS`**: `wordspark_upload`
3. **`ANDROID_KEYSTORE_PASSWORD`**: Your keystore password from Step A.
4. **`PGS_APP_ID`** *(for Google Play Games Services)*: Numeric Project ID from Play Console (e.g. `123456789012`).
5. **`PGS_IDS_JSON`** *(optional override — live IDs are already committed in [config/gpgs_ids.json](../config/gpgs_ids.json))*: JSON map with your `CgkI...` Achievement and Leaderboard IDs.
6. **`SERVICE_ACCOUNT_JSON`** *(for automated Google Play upload)*: Full JSON key for your Google Play Console Service Account with Release Manager permissions (`r0adkll/upload-google-play@v1` reads this secret).

### Step C: Build & Auto-Upload Signed `.aab` via Release Tags (or Manual Workflow Dispatch)
**Option 1 — Recommended: Push a release Git Tag (`<track>-<status>-v<version>`)**
- Supported `track`: `internal` | `alpha` | `beta` | `production`
- Supported `status`: `completed` | `draft` | `inProgress` | `halted`
- Pushing **only the tag** (without `git push origin dev`) triggers **only** the `play_store_aab` release build + automatic Play Console upload (no `debug_apk` build is triggered):
  ```powershell
  # Example: immediate internal testing rollout with versionName 1.0.1
  git tag internal-completed-v1.0.1
  git push origin internal-completed-v1.0.1
  ```
- The workflow parses the tag into `PLAY_TRACK`, `PLAY_STATUS`, and `ANDROID_VERSION_NAME` (`1.0.1`), increments `versionCode` via `github.run_number`, bundles `GodotPlayGameServices`, signs & `jarsigner`-verifies `WordSparkESL-v1.0.1-c<code_>.aab`, generates R8 `mapping-v1.0.1-c<code_>.txt`, and uploads both to Google Play via `r0adkll/upload-google-play@v1`.
- Upload diagnostics are recorded in `Report Google Play Upload Status` (`$GITHUB_STEP_SUMMARY` and `build/android/play_upload_status.log` inside `ci-android-failure-logs`), and `WordSparkESL-playstore-aab` is still attached as a workflow artifact whenever the `.aab` export succeeds.

**Option 2 — Manual Workflow Dispatch**
1. Push your commits to `teddyorkie/vocab_game`.
2. Open **Actions > Cloud Build & Export (Godot CI) > Run workflow**:
   - `godot_ci_tag`: `4.7.2` (or `4.8`)
   - `build_mode`: **`play_store_aab`**
   - `version_code`: integer higher than your previous Play Console upload (or blank to use `github.run_number`)
   - `version_name`: **`1.0.1`**
   - `target_sdk`: **`36`** *(required by Google Play for new releases)*
   - `enable_gpgs`: **`true`** *(downloads `GodotPlayGameServices`, enables Gradle & injects `PGS_APP_ID` + `PGS_IDS_JSON`)*
3. Wait for the workflow to pass (auto-uploads to `internal` / `completed` using `SERVICE_ACCOUNT_JSON` and saves the **`WordSparkESL-playstore-aab`** artifact).

### Step D: Google Play Console Checklist (`com.teddyorkie.wordsparkesl`)
1. **Create App**: Package ID **`com.teddyorkie.wordsparkesl`**, App / Game = **Game**, Free, English (US).
2. **Privacy Policy**: Publish [docs/privacy.html](privacy.html) (generated from [docs/PRIVACY_POLICY.md](PRIVACY_POLICY.md)) via GitHub Pages (**Settings > Pages > Deploy from branch `/docs`** -> `https://teddyorkie.github.io/vocab_game/privacy.html`) and paste that public URL into **App content > Privacy policy** (and into Play Games Services / Ad Console prompts). The policy explicitly discloses local storage (`user://player_stats.json`), transient private relay multiplayer, and optional **Google Play Games Services** (sign-in, achievements, leaderboards, and Play Games data deletion).
3. **App Content Declarations**:
   - **Data safety (Important — updated for GPGS)**: Because the **Google Play Games Services SDK (`games-v2`)** is included in Android builds, follow Google's official [Prepare for Google Play's data disclosure requirements (Play Games Services)](https://developer.android.com/games/pgs/datastats) when answering the Data safety form:
     - Answer **Yes** to *"Does your app collect or share any of the required user data types?"* and **Yes** to *"Is all of the user data collected by your app encrypted in transit?"* (HTTPS).
     - Disclose Google Play Games Services data collection/handling for **Personal info** (Play Games gamer ID / display name when signed in) and **App activity** (Achievements & Leaderboard gameplay scores/events), and review Google's current PGS disclosure matrix for any automatic SDK data categories (such as **Device or other IDs** / diagnostics).
     - **Account / Data Deletion**: State that the app has no custom developer account; users manage or delete their Google Play Games profile and associated achievements/leaderboard data via the Android **Google Play Games** app (**Settings > Delete Play Games account & data**).
     - Our own app storage (`user://player_stats.json`) remains strictly local, and multiplayer room codes + typed display names remain in volatile server RAM only for the active match.
   - **Ads**: **No**, contains no ads.
   - **Target audience & Families Policy**: Ages 6–12 & older learners (**Designed for Families** compatible — zero open matchmaking, zero unmoderated chat, optional GPGS sign-in never blocks child/signed-out play). Ensure Play Console audience settings align with Google Play Families guidance for Play Games Services.
4. **Store Listing Graphics** (from `store_assets/`):
   - **App Icon**: `store_assets/icon_512.png` (`512×512`)
   - **Feature Graphic**: `store_assets/feature_graphic_1024x500.png` (`1024×500`)
   - **Phone Screenshots**: Upload 2–4 screenshots (see `store_assets/README.md`).
5. **Testing & Rollout**:
   - With `SERVICE_ACCOUNT_JSON` configured, tag pushes (`internal-completed-v*`, `alpha-draft-v*`, etc.) automatically deliver `.aab` + R8 `mapping-*.txt` to the requested track. (First release upload in a brand-new Play Console app must still have Play App Signing & initial draft setup completed manually in Play Console before the API can publish releases automatically.)
   - **Testing GPGS Sign-In**: Install from Google Play via your **Internal testing** opt-in link so the app is signed with your **Play App Signing** certificate; sideloaded APKs signed with another key will fail OAuth unless that key's SHA-1 is also registered in PGS Credentials.
   - **Deobfuscation file (`mapping.txt`)**: R8 minification (`gradle_build/minification=true`) runs automatically for `play_store_aab` builds, outputs `mapping-v<version>-c<code>.txt`, and passes it automatically to `r0adkll/upload-google-play@v1` (`mappingFile`) as well as `WordSparkESL-playstore-aab`.
   - **Native debug symbols warning (optional, non-blocking)**: Because `barichello/godot-ci` uses official stripped prebuilt Godot Android `.so` libraries, Play Console shows an informational warning recommending native debug symbols. This does not block Internal Testing or Production rollout.

### Step E: Google Play Games Services Setup (Achievements & Leaderboards)
1. In Google Play Console, go to **Grow > Play Games Services > Setup and management > Configuration** and create/link a Cloud Project.
2. Copy the numeric **Project ID** into GitHub Secret **`PGS_APP_ID`** (`prepare_android_export.gd` injects it into `android/build/res/values/strings.xml`, Android manifest metadata, `export_presets.cfg`, and `config/gpgs_ids.json`).
3. Under **Credentials > Add credential (Android)** for package `com.teddyorkie.wordsparkesl`, register **BOTH**:
   - The **Play App Signing key SHA-1** (from **Test and release > Setup > App integrity**, required for Play Store installs).
   - Your **Upload keystore SHA-1** (`keytool -list -v -keystore "$env:USERPROFILE\wordspark-upload.keystore"`, helpful for local signed testing).
4. Ensure your **8 Achievements** (`first_win`, `perfect_run`, `streak_5`, `boss_slayer`, `a1_a2_starter`, `advanced_scholar`, `word_collector_15`, `word_collector_50`) and **2 Leaderboards** (`high_score`, `best_streak`) in Play Console match [config/gpgs_ids.json](../config/gpgs_ids.json) (or override via GitHub Secret **`PGS_IDS_JSON`**), publish your Play Games Services configuration (or add tester Gmail accounts under **Testers** for unpublished PGS testing).
5. In-app behavior (`GodotPlayGameServices` v3.4.0 autoload + `GpgsBridge` in [platform/gpgs_service.gd](../platform/gpgs_service.gd)): auto-signs in silently on Android startup, enforces a `12s` sign-in timeout guard, and triggers manual sign-in automatically when tapping **Achievements** or **Leaderboard** while signed out (opening the requested Play Games overlay once authenticated).

---

## 7. Automated Branch / Tag Builds & Feeding CI Errors Back to `agy`

`.github/workflows/godot-ci.yml` triggers automatically on `push` for:
- **`dev` branch:** runs headless tests + builds **Android Debug APK** (`WordSparkESL-android-debug`, with GPGS) + **Windows Standalone EXE** (`WordSparkESL-windows`). Include `[skip dev]` in your commit message (or `git commit --allow-empty -m "chore: sync dev [skip dev]"`) to push to `dev` without running a debug build while still allowing release tags on that commit.
- **`release` branch:** runs headless tests + builds & uploads signed/minified **Play Store AAB + `mapping-*.txt`** (`internal` / `completed`) + **Windows Standalone EXE** (`WordSparkESL-windows`), using `github.run_number` as `versionCode`.
- **Release Tags (`internal-*-v*`, `alpha-*-v*`, `beta-*-v*`, `production-*-v*`):** runs headless tests + builds `.aab` with `versionName` parsed from the tag + auto-uploads to the requested Play track and rollout status (plus `WordSparkESL-windows`). Pushing **only a release tag** skips `dev`'s debug APK build.

To watch a CI run from your local terminal and automatically feed any build/upload failure log back into `agy` (without installing `gh`):

```powershell
# Watch HEAD on current branch and print failure excerpt if CI fails
uv run python scripts/watch_ci.py

# Watch a pushed release tag (recommended when pushing release-only tags)
git tag internal-completed-v1.0.1
git push origin internal-completed-v1.0.1
uv run python scripts/watch_ci.py --tag internal-completed-v1.0.1 --feed-agy

# Or watch dev debug push with interactive `agy -c -i`
git push origin dev; uv run python scripts/watch_ci.py --feed-agy

# Or run headless non-interactive `agy -p --dangerously-skip-permissions`
uv run python scripts/watch_ci.py --tag internal-completed-v1.0.1 --feed-agy --auto-approve
```

Ensure a read-only GitHub Fine-grained PAT (`Actions: Read-only` on `teddyorkie/vocab_game`) is set in `$env:GITHUB_TOKEN` so `watch_ci.py` can download workflow failure log archives (including `Upload AAB to Google Play` and `Report Google Play Upload Status` logs).
