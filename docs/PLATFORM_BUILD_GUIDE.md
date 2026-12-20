# Platform Build & Export Guide (Godot 4.8-stable)

This guide covers reproducible PC (Linux x86_64, Windows x86_64) and Android (`arm64-v8a`) export packaging for `TerrariaLike-GameStudio`.

**Current status (2026-12-20):** official Godot `4.8-stable` export templates are installed at `~/.local/share/godot/export_templates/4.8.stable/`. Local artifacts were built under gitignored `dist/` (Linux `.x86_64` + `.pck`, Windows `.exe` + `.pck`, signed Android `.apk`). They are **not published**, the Android APK has **not been installed/tested on a device**, and the release remains **BLOCKED** (462 placeholder assets; no real device/display/audio/Thai verification). See `docs/RELEASE_PREP_REPORT.md`.

## 1. Prerequisites

- **Engine:** Godot `4.8-stable` (non-mono), matching `game/project.godot`.
- **Export templates:** official `Godot_v4.8-stable_export_templates.tpz` extracted to:
  `~/.local/share/godot/export_templates/4.8.stable/` (or override with `GODOT_TEMPLATE_DIR`).
  The templates include `linux_release.x86_64`, `windows_release_x86_64.exe`, and `android_release.apk`.
- **Android packaging only:** Python 3, `apksigner`, and Java (`keytool` to create a keystore) on `PATH`.
  The manual packer does **not** require the Android SDK or the Godot editor. (`aapt2` is useful only for inspecting the result.)
  - Release keystore stored **outside** the repository (never commit `*.keystore`, `*.jks`, `*.p12`, or `keystore.properties`).
- **Editor not required:** `tools/gen_class_cache.py` regenerates the gitignored GDScript class cache on a fresh checkout, and `tools/pack_pck.gd` builds the PCK with a headless Godot engine, so the pipeline also works on hosts where Godot editor mode crashes (as on this Android/Termux device). Both export scripts run the generator before starting the engine.

## 2. Preset setup (local / CI)

`game/export_presets.cfg` is intentionally gitignored so secrets never enter the public repository. Copy the secret-free template:

```sh
cp docs/export_presets.template.cfg game/export_presets.cfg
```

Then run:

- **PC (Linux x86_64 / Windows x86_64):**
  ```sh
  tools/export_pc.sh linux     # -> dist/linux/TerrariaLikeGameStudio.x86_64 + TerrariaLikeGameStudio.pck
  tools/export_pc.sh windows   # -> dist/windows/TerrariaLikeGameStudio.exe + TerrariaLikeGameStudio.pck
  ```
  The script regenerates `game/.godot/global_script_class_cache.cfg` with `tools/gen_class_cache.py`, builds `dist/pck/TerrariaLikeGameStudio.pck` via `tools/pack_pck.gd`, copies the matching official template, and places the PCK next to the executable (Godot's adjacent-pack layout).
- **Android (`arm64-v8a` APK):**
  ```sh
  GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/secure/path/release.p12 \
  GODOT_ANDROID_KEYSTORE_RELEASE_USER=your_alias \
  GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='your_password' \
  tools/export_android.sh apk
  ```
  This builds the PCK, then calls `python3 tools/build_android_apk.py`. The packer patches `AndroidManifest.xml` (`package`, version, provider authorities) and `resources.arsc` (app label) in the official `android_release.apk`, keeps only `lib/arm64-v8a/`, adds `assets/assets.sparsepck` (a regular PCK; sparse mode is signalled by the PCK header flags) and `assets/_cl_` (preset command-line flags), aligns stored entries (16 KiB for `.so`, 4 bytes otherwise), signs with `apksigner` (v2+v3), and verifies the signature.

  *Notes:* `tools/export_android.sh aab` is **BLOCKED** because AAB export needs the Godot editor's Gradle exporter. The non-gradle template keeps `minSdkVersion=24` (the preset's Gradle `min_sdk="26"` is not applied). Replace the placeholder `package/unique_name="com.example.terrarialikegamestudio"` and configure launcher icons before any store distribution.

  The Android build is a local workaround because Godot editor mode crashes on this host (Godot 4.8-stable startup/exit crash, upstream issue #122158 / fix PR #126531 not in 4.8-stable). The regular-PCK-at-`assets.sparsepck` path has **not yet been proven on an Android device**.

## 3. Environment status verified on 2026-12-20

| Component | Status on this Android Termux host |
| --- | --- |
| Godot `4.8-stable` Linux arm64 binary | Installed (`~/tools/godot/Godot_v4.8-stable_linux.arm64`, headless via glibc loader with `env -u LD_PRELOAD`); editor mode crashes |
| Godot `4.8-stable` export templates | **Installed** in `~/.local/share/godot/export_templates/4.8.stable/` (full official set; `version.txt` = `4.8.stable`) |
| OpenJDK 21 / `keytool` / `aapt2` / `apksigner` / `gradle` / `adb` | Present in Termux `PATH` |
| Android SDK (`ANDROID_HOME=~/android-sdk`) | **Installed** (`build-tools/34.0.0`, `platforms/android-35`, `platform-tools`, `cmdline-tools`); build-tools binaries are x86_64 and cannot execute on arm64, so the Python packer is used instead |
| Release signing keystore | Generated locally outside git: `~/.keys/terrarialike-release.p12` (PKCS12, RSA 4096, alias `terrarialike`); password file `~/.keys/terrarialike-release.pass` (mode 600) — back up or replace with the production key |
| PC artifacts | Built in gitignored `dist/linux` and `dist/windows`; Linux boots headless under QEMU x86_64/proot with 0 `SCRIPT ERROR`; Windows not executed here |
| Android APK | Built + signed in gitignored `dist/android` (`com.example.terrarialikegamestudio`, label `TerrariaLike`, version `0.3.0`, arm64-v8a, v2+v3 signature verified); **not installed/launched** (Android Automation accessibility service down; no Shizuku permission/ADB device) |
| Real-device smoke tests | **Not executed / blocked** |

## 4. Security checklist before distributing any build

- Confirm `permissions/internet=false` and `permissions/access_network_state=false` for 1.0 offline builds.
- Confirm `game/export_presets.cfg`, `*.keystore`, `*.jks`, `*.p12`, `keystore.properties`, `~/.keys/`, and `dist/` are untracked (`git status`).
- Record exact Godot version, commit SHA, artifact filename, byte size, and SHA-256 checksum in the release report (`docs/RELEASE_PREP_REPORT.md` §2.2).
- Verify real-device install/launch, safe-area cutouts, multi-touch, back button, background/resume save integrity, audio pause, and thermal/battery behavior on actual target hardware.
- Replace the placeholder package ID and default Godot launcher icon; decide on the production signing key.
