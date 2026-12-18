# Platform Build & Export Guide (Godot 4.8-stable)

This guide covers reproducible PC (Linux x86_64, Windows x86_64) and Android (`arm64-v8a`) export setup for `TerrariaLike-GameStudio`. **No release binaries have been exported in this repository environment yet** because Godot `4.8-stable` export templates, the Android SDK, and a signing keystore are not installed.

## 1. Prerequisites

- **Engine:** Godot `4.8-stable` (non-mono), matching `game/project.godot`.
- **Export templates:** official `Godot_v4.8-stable_export_templates.tpz` extracted to:
  `~/.local/share/godot/export_templates/4.8.stable/` (or override with `GODOT_TEMPLATE_DIR`).
- **Android only:**
  - Android SDK (`ANDROID_HOME` or `ANDROID_SDK_ROOT`) with platform/build-tools matching Godot `4.8-stable` (`min_sdk=26`, Android 8.0+).
  - OpenJDK 17/21 (`JAVA_HOME`).
  - Release keystore stored **outside** the repository (never commit `*.keystore`, `*.jks`, or `keystore.properties`).

## 2. Preset setup (local / CI)

`game/export_presets.cfg` is intentionally gitignored so secrets never enter the public repository. Copy the secret-free template:

```sh
cp docs/export_presets.template.cfg game/export_presets.cfg
```

Then run:

- **PC (Linux x86_64 / Windows x86_64):**
  ```sh
  tools/export_pc.sh linux
  tools/export_pc.sh windows
  ```
- **Android (`arm64-v8a` APK / AAB):**
  ```sh
  GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/secure/path/release.keystore \
  GODOT_ANDROID_KEYSTORE_RELEASE_USER=your_alias \
  GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='your_password' \
  tools/export_android.sh apk
  ```
  Both scripts validate prerequisites up front, print SHA-256 + file size on success, and exit non-zero (`BLOCKED: ...`) when templates, SDK, or signing variables are missing.

  *Note:* `tools/export_android.sh apk` uses preset `"Android arm64-v8a APK"` (`gradle_build/export_format=0`). `tools/export_android.sh aab` uses the distinct preset `"Android arm64-v8a AAB"` (`gradle_build/use_gradle_build=true`, `gradle_build/export_format=1`) and requires `android_source.zip` in the template directory. Replace the placeholder `package/unique_name="com.example.terrarialikegamestudio"` before store distribution.

## 3. Environment status verified on 2026-12-19

| Component | Status on this Android Termux host |
| --- | --- |
| Godot `4.8-stable` Linux arm64 binary | Installed (`~/tools/godot/Godot_v4.8-stable_linux.arm64`, headless via glibc loader with `env -u LD_PRELOAD`) |
| Godot `4.8-stable` export templates | **Missing** (`~/.local/share/godot/export_templates/` is empty) |
| OpenJDK 21 / `keytool` / `gradle` / `apksigner` / `adb` | Present in Termux `PATH` |
| Android SDK (`ANDROID_HOME`, `sdkmanager`, `zipalign`) | **Missing** |
| Release signing keystore | **Not configured** |
| PC/Android artifact smoke tests | **Not executed / blocked** |

## 4. Security checklist before distributing any build

- Confirm `permissions/internet=false` and `permissions/access_network_state=false` for 1.0 offline builds.
- Confirm `game/export_presets.cfg`, `*.keystore`, `*.jks`, `keystore.properties`, and `dist/` are untracked (`git status`).
- Record exact Godot version, commit SHA, artifact filename, byte size, and SHA-256 checksum in the Phase 8/9 release notes.
- Verify real-device install/launch, safe-area cutouts, multi-touch, back button, background/resume save integrity, audio pause, and thermal/battery behavior on actual target hardware.
