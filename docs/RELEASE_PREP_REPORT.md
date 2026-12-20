# Release Preparation Audit Report — 2026-12-20

**Release status: BLOCKED — not released.** No git tag, GitHub release, or store listing was created.
**Project version:** `0.3.0` (pre-1.0, unchanged).
**Scope:** follow-up to Phase 9 focused on the release blockers that can be advanced on this host: export pipeline, real PC/Android artifacts, signing, packaging, and verification. All work is local/headless; nothing was published.

## 1. Outcome summary

| Blocker from Phase 9 | This pass | Status |
| --- | --- | --- |
| 462/464 manifest assets are placeholders | Not changed; placeholder generator not upgraded | **Open (blocker)** |
| No PC/Android artifacts | Built local Linux, Windows, and signed Android APK under gitignored `dist/` | Partially cleared — artifacts exist but see below |
| Export templates / SDK / keystore missing | Templates and SDK were already installed on this host (Phase 9 report was stale); release keystore generated outside git | Environment facts corrected |
| No device/display/GPU/touch/audio/Thai/thermal verification | Still not executed — APK install bridge is unavailable | **Open (blocker)** |
| Live gameplay wiring gaps | Not changed | **Open (major)** |
| No CI | Not changed | Open (minor) |

Godot editor mode still crashes on this host (Godot `4.8-stable` editor crash on startup/exit, consistent with upstream issue #122158 / fix PR #126531 which is not in `4.8-stable`). The build pipeline therefore avoids the editor: a headless engine builds the PCK, and the official release templates are packaged/patched directly.

## 2. What was built and verified

### 2.1 Build pipeline (committed tooling)

- **`tools/gen_class_cache.py` + `tools/pack_pck.gd`** — clean-checkout class cache generator and headless PCK builder. Because Godot loads autoloads before running a script, a checkout without `game/.godot/global_script_class_cache.cfg` (gitignored) fails to parse class-typed autoloads before `pack_pck.gd` can run; both export scripts now call `gen_class_cache.py` first. `pack_pck.gd` then saves `project.binary` via `ProjectSettings.save_custom`, regenerates the cache from all `class_name` scripts (the pre-existing editor-generated cache was stale and missing `GameUI`; 70 classes), and packs `game/` (998 files in this working tree including gitignored `game/export_presets.cfg`, hidden `.godot` metadata, excluding `.godot/editor`).
- **`tools/build_android_apk.py`** — assembles the official `android_release.apk` template with the PCK without launching the editor. It ports the relevant parts of Godot's non-gradle exporter: binary `AndroidManifest.xml`/`resources.arsc` string-pool patching (package, version, label, provider authorities), arm64-v8a-only libraries, `assets/assets.sparsepck` (regular PCK; sparse mode is header-flag driven), `assets/_cl_` command-line flags, alignment (16 KiB for `.so`, 4 bytes for other stored entries), and `apksigner` signing/verification.
- **`tools/export_pc.sh`** — now assembles official Linux/Windows templates plus the adjacent PCK built by `pack_pck.gd` (no editor process). **`tools/export_android.sh`** — now builds the PCK and calls `build_android_apk.py`; the `aab` target is explicitly blocked (needs the editor Gradle exporter). Both build scripts run `gen_class_cache.py` before invoking the headless engine.
- **`tools/validate_release.py`** — dependency allowlist extended for the new tool's stdlib imports (`argparse`, `configparser`, `zipfile`).

### 2.2 Artifacts (local, gitignored `dist/`, NOT published)

| Artifact | Size (bytes) | SHA-256 |
| --- | --- | --- |
| `dist/pck/TerrariaLikeGameStudio.pck` (998 files) | 4,061,904 | `fa8bcb816a0ffefe2872878d75d4a80af95147b737e6d25280884686e9c325d0` |
| `dist/linux/TerrariaLikeGameStudio.x86_64` (official template) | 75,827,976 | `b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535` |
| `dist/windows/TerrariaLikeGameStudio.exe` (official template) | 104,544,768 | `582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb` |
| `dist/android/TerrariaLikeGameStudio-arm64-v8a.apk` | 72,593,120 | `f777ce28e5a86867407536308a793829c8c90d909c99febeb2ce8264b2d2c01e` |

- Linux and Windows directories also contain `TerrariaLikeGameStudio.pck` (same hash as the PCK above). The Linux `.x86_64`/`.pck` and Windows `.exe`/`.pck` pairs follow Godot's adjacent-pack layout.
- Android APK metadata (verified with `aapt2 dump badging` / `xmltree`): package `com.example.terrarialikegamestudio`, label `TerrariaLike`, versionName `0.3.0`, versionCode `1`, minSdk `24`, targetSdk `36`, only `lib/arm64-v8a/` libraries, no `META-INF` entries, no internet/network-state permissions. Signed with APK Signature Scheme v2 + v3 (`apksigner verify` passes; signer certificate SHA-256 `0cc00621b01d2a49522756406f57f27f2bd871f6e3212c5c4d356c7f9432c6cb`, RSA 4096).
- **Signing keystore (outside git, never commit):** `~/.keys/terrarialike-release.p12` (PKCS12, alias `terrarialike`, RSA 4096, validity 10,000 days); password stored `0600` at `~/.keys/terrarialike-release.pass`. This is a newly generated local release key. Back it up; replace it with an owner-managed/store key if desired. Only env vars/paths are read by the scripts; no secret is in the repo.
- **Linux build runtime smoke:** executed the x86_64 artifact under QEMU x86_64 + proot from its adjacent PCK (`--headless --verbose --quit-after 300`): exit `0`, `0` `SCRIPT ERROR`, verbose log loads autoloads, `res://world/test_map.tscn` and data resources. This is a headless boot check only — no display, GPU, audio, or performance measurement.
- **Windows build:** not executed (no Windows/Wine on this host).
- **Android build:** **not installed or launched**. Device automation is currently unavailable:
  - Android Automation MCP: `Android Automation's accessibility service is turned on but not running` (needs the user to toggle **AntiGem Android Automation** off/on in Android Settings → Accessibility); retried several times.
  - `rish`: `AntiGem has no Shizuku permission yet` (needs AntiGem → Settings → ADB Connect → Shizuku → Grant).
  - `adb devices` lists no device; no root `su`.
  - Consequently the Android runtime's acceptance of a regular PCK stored at `assets/assets.sparsepck`, real GPU/display rendering, FPS, touch, audio, Thai glyph shaping, lifecycle/save-on-background, thermal, and battery are **unverified**.

### 2.3 Corrected environment facts (Phase 9 report was stale)

- **Export templates ARE installed:** `~/.local/share/godot/export_templates/4.8.stable/` contains the full official 4.8-stable set (`version.txt` = `4.8.stable`), including Android, Linux, Windows, macOS, iOS, visionOS, web templates.
- **Android SDK IS installed:** `~/android-sdk` (`build-tools/34.0.0`, `platforms/android-35`, `platform-tools`, `cmdline-tools/latest/bin/sdkmanager`). Its build-tools binaries are x86_64 and fail with `exec format error` on this arm64 host, but the pipeline does not need them.
- **Termux toolchain:** arm64 `aapt2` 2.20, `apksigner`, `d8`, OpenJDK 21, `keytool`, `gradle`, `adb` are present on `PATH`.
- No `zipalign` binary was needed; alignment is performed by the Python packer and asserted before/after signing.

### 2.4 Verification rerun on 2026-12-20 (headless)

| Check | Result |
| --- | --- |
| Full headless suite (`tests/run_tests.gd`, regenerated 70-class cache) | Exit `0` — 140 passed, 0 failed, 548,593 assertions, 29 files, 0 `SCRIPT ERROR` |
| `tools/validate_content.gd` | Exit `0` — `errors=0 min_errors=0 asset_loc_errors=0`, 1.0 content minimums PASSED |
| `python3 tools/validate_traceability.py` | Exit `0` — `rows=29 expected=29 refs_checked=181 errors=0`; `planned=0 in progress=24 passed=5 failed=0 deferred=0` |
| `python3 tools/validate_release.py` | Exit `0` — `version=0.3.0 manifest=464 placeholder=462 final=2 errors=0`; `release_status: BLOCKED (462 placeholders; manual device/display/audio/Thai sign-off and user approval required)` |
| Linux x86_64 artifact boot | Exit `0`, 0 `SCRIPT ERROR`, main scene/data loaded (QEMU x86_64/proot headless) |
| Clean source-only PCK build + arm64 template boot | From a source-only copy with no `.godot` cache and no `export_presets.cfg`: `gen_class_cache.py` wrote 70 classes, `pack_pck.gd` packed 997 files; official arm64 template booted that PCK under proot with exit `0`, 0 `SCRIPT ERROR`, loaded `res://world/test_map.tscn` |

## 3. Remaining blockers (release NOT ready)

1. **Assets (critical):** 462 of 464 manifest entries are still `status: "placeholder"` (icons, tilesets, parallax, sprites, VFX, SFX, music, ambience). No production art/audio exists or was generated in this pass.
2. **Real-device verification (critical, blocked on user/bridge):** APK cannot be installed until the accessibility service is re-enabled or Shizuku/ADB access is granted. All runtime/display/GPU/FPS/touch/audio/Thai/thermal/battery/lifecycle checks are therefore unexecuted.
3. **Android packaging gaps:** app ID is still the placeholder `com.example.terrarialikegamestudio`; the APK launcher icon is the Godot template default (no custom launcher icons configured in project/preset); the APK uses a local hand-generated release key; minimum SDK is the template's 24 (preset Gradle value 26 is not applied by the non-gradle path); AAB is not built; the regular-PCK-at-`assets/assets.sparsepck` path is unproven on a device.
4. **Windows artifact** is an unexecuted official template + PCK pair.
5. **Live gameplay wiring (major, unchanged):** combat/projectiles/enemies/bosses/hazards, NPC schedules, crops/fishing, chest loot seeding, creative palette UI, and worker-thread chunk generation are not wired into the live world loop.
6. **Thai localization** remains project-drafted without native-speaker review; no CI workflow exists.
7. **Editor workflow:** Godot `4.8-stable` editor mode crashes on this host; the headless PCK path works around it, but normal `--import`/editor export is still unavailable here.
8. **Version:** still `0.3.0`; no tag/release per policy and instructions.

## 4. Gate — what is needed next

- **To run device tests:** user must re-enable AntiGem Android Automation (toggle off/on in Accessibility) and/or grant Shizuku access, then the signed APK in `dist/android/` can be installed and tested. Installation requires user awareness/approval for a new package on the phone.
- **To clear the asset blocker:** choose a production asset strategy (commission artist(s), generate/buy licensed assets with documented provenance, etc.) and a realistic scope/budget; the 462 placeholders cannot be honestly promoted to `final` without replacement art/audio.
- **Before any public release:** replace the placeholder package ID and default icon, decide the production signing key, verify on Android hardware, review Thai, and explicitly approve a version/tag/release. Nothing has been published.
