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
5. **`PGS_IDS_JSON`** *(optional, after creating Achievements & Leaderboards in Play Console)*: Full JSON matching `config/gpgs_ids.json` with your live `CgkI...` Achievement and Leaderboard IDs.

### Step C: Build the Signed `.aab` Remotely
1. Push your latest commits to `teddyorkie/vocab_game`.
2. Open **Actions > Cloud Build & Export (Godot CI) > Run workflow**:
   - `godot_ci_tag`: `4.7.2` (or `4.8`)
   - `build_mode`: **`play_store_aab`**
   - `version_code`: **`1`** for first upload *(must increment `2`, `3`, ... for every subsequent upload — e.g. use **`2`** for your next API 36 + R8 upload)*
   - `version_name`: **`1.0.0`**
   - `target_sdk`: **`36`** *(required by Google Play for new releases)*
   - `enable_gpgs`: **`true`** *(downloads `GodotPlayGameServices`, enables Gradle & injects `PGS_APP_ID` + `PGS_IDS_JSON`)*
3. Wait for the workflow to pass and download the **`WordSparkESL-playstore-aab`** artifact (contains `WordSparkESL-v1.0.0-c<code_>.aab`, signed & `jarsigner`-verified, plus `mapping-v1.0.0-c<code_>.txt` from R8 minification).

### Step D: Google Play Console Checklist (`com.teddyorkie.wordsparkesl`)
1. **Create App**: Package ID **`com.teddyorkie.wordsparkesl`**, App / Game = **Game**, Free, English (US).
2. **Privacy Policy**: Publish [docs/PRIVACY_POLICY.md](PRIVACY_POLICY.md) via GitHub Pages (or link to your public GitHub Pages HTML URL) and paste that public URL into **App content > Privacy policy**.
3. **App Content Declarations**:
   - **Data safety**: Data collected = **No** (gameplay stats stored strictly locally; temporary 6-char MP room codes live only in volatile server RAM during active rounds).
   - **Ads**: **No**, contains no ads.
   - **Target audience**: Ages 6–12 & older learners (**Designed for Families** compatible — zero open matchmaking, zero unmoderated chat).
4. **Store Listing Graphics** (from `store_assets/`):
   - **App Icon**: `store_assets/icon_512.png` (`512×512`)
   - **Feature Graphic**: `store_assets/feature_graphic_1024x500.png` (`1024×500`)
   - **Phone Screenshots**: Upload 2–4 screenshots (see `store_assets/README.md`).
5. **Upload & Test First**: Go to **Testing > Internal testing > Create new release**, upload `WordSparkESL-v1.0.0-c<code_>.aab` (enable **Play App Signing** when prompted), verify on a real Android phone via the Play Store opt-in link, then promote to **Closed testing / Production**.
   - **Deobfuscation file (`mapping.txt`)**: R8 minification (`gradle_build/minification=true`) runs automatically for `play_store_aab` builds and outputs `mapping-v<version>-c<code>.txt` in the workflow artifact. Upload that `mapping-*.txt` alongside your `.aab` (or via **App bundle explorer > Downloads > ReTrace mapping file**) so Play Console clears the deobfuscation warning and deobfuscates Java/Kotlin stack traces.
   - **Native debug symbols warning (optional, non-blocking)**: Because `barichello/godot-ci` uses official stripped prebuilt Godot Android `.so` libraries, Play Console shows an informational warning recommending native debug symbols. This warning does not block Internal Testing or Production rollout and can be safely ignored unless you build custom unstripped Godot Android export templates from C++ source.

### Step E: Google Play Games Services Setup (Achievements & Leaderboards)
1. In Google Play Console, go to **Grow > Play Games Services > Setup and management > Configuration** and create/link a Cloud Project.
2. Copy the **Project ID** (12-digit number) into GitHub Secret **`PGS_APP_ID`**.
3. Under **Credentials > Add credential (Android)**, register **BOTH**:
   - The **Play App Signing key SHA-1** (from **Release > Setup > App integrity**, needed for Play Store installs).
   - Your **Upload keystore SHA-1** (`keytool -list -v -keystore "$env:USERPROFILE\wordspark-upload.keystore"`, helpful if sideloading signed builds).
4. Create **8 Achievements** matching [config/gpgs_ids.json](file:///E:/proj/vocab_game/config/gpgs_ids.json) (`first_win`, `perfect_run`, `streak_5`, `boss_slayer`, `a1_a2_starter`, `advanced_scholar`, `word_collector_15`, `word_collector_50`) and **2 Leaderboards** (`high_score`, `best_streak`), add your test Google account under **Testers**, and store the resulting ID map in GitHub Secret **`PGS_IDS_JSON`** (or update `config/gpgs_ids.json` in the repo).

---

## 7. Automated Branch Builds & Feeding CI Errors Back to `agy`

Pushing to **`dev`** or **`release`** automatically triggers `.github/workflows/godot-ci.yml`:
- **`dev` branch:** runs headless tests + builds **Android Debug APK** (`WordSparkESL-android-debug`, with GPGS) + **Windows Standalone EXE** (`WordSparkESL-windows`).
- **`release` branch:** runs headless tests + builds signed/minified **Play Store AAB + `mapping-*.txt`** (`WordSparkESL-playstore-aab`) + **Windows Standalone EXE** (`WordSparkESL-windows`), using `github.run_number` as `versionCode`.

To watch a pushed commit's CI run from your local terminal and automatically feed any failure log back into `agy` (without installing `gh`):

```powershell
# Watch HEAD and print failure excerpt if CI fails
uv run python scripts/watch_ci.py

# Or launch interactive `agy -c -i` automatically on CI failure
git push; uv run python scripts/watch_ci.py --feed-agy

# Or run headless non-interactive `agy -p --dangerously-skip-permissions`
git push; uv run python scripts/watch_ci.py --feed-agy --auto-approve
```

Ensure a read-only GitHub Fine-grained PAT (`Actions: Read-only` on `teddyorkie/vocab_game`) is set in `$env:GITHUB_TOKEN` so `watch_ci.py` can download workflow failure log archives.
