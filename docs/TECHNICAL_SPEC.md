# Technical Specification — v1.0 Phase 1

**Status:** Phase 1 technical baseline approved at the Phase 1 gate (2026-12-16). All numeric budgets are **targets to validate** in Phases 2–8, not measured results. Phase 2 added only the headless core-foundation subset; see `docs/PHASE_2_REPORT.md` for the limited logic baseline.

## 1. Verified environment baseline (2026-12-16)

- Android 16 userspace, aarch64 (`arm64-v8a`), Linux 6.1 kernel, 8 CPU cores, ~11 GiB RAM, ~165 GiB free disk.
- Tooling available: `git 2.56.1`, `gh 2.106.1`, `opencode 2.5.1`, `node 26.14.0`, `npm 12.2.3`, `pnpm 12.29.0`, `python3 3.14.10`, OpenJDK 21.0.13.1, `proot-distro` (no rootfs installed), curl/wget/unzip.
- GitHub: authenticated as `perpeppeper2-ctrl`, repository `TerrariaLike-GameStudio` public, MIT, `main` branch verified.
- **Engines installed: none.** Godot `4.8-stable` release (2026-12-10) publishes `Godot_v4.8-stable_linux.arm64.zip` and Android export templates/editor APK; none downloaded/installed/verified yet.
- **Unverified until Phase 2:** whether the official Linux arm64 editor runs in this Android-based userspace natively, via a proot Ubuntu rootfs, or via the Android editor APK; whether Android export templates/SDK/JDK build a working APK. These are Phase 2/8 gates, not assumptions.

## 2. Platform and runtime targets (1.0)

| Target | Commitment | Verification |
| --- | --- | --- |
| Engine | Godot `4.8-stable`, non-mono, typed GDScript 2.0 | Phase 2 smoke test; version recorded in build docs |
| PC | Windows 10+ x86_64 and Linux x86_64 builds; 60 FPS target on typical hardware | Phase 8 export/install/smoke; Phase 7 profiling |
| Android | arm64-v8a, Android 8.0+ (API 26+) target; 60 FPS high/mid tier, 30 FPS low-tier target | Phase 8 install/run/thermal checks; exact API/min SDK from verified Godot template |
| Input | Touch, keyboard/mouse, game controller via `InputIntent` abstraction | Phase 6/8 flow tests |
| Saves | Local-only, 4 slots, autosave/manual, backups/recovery, migrations | Phase 3 tests + Phase 8 device pause/resume test |
| Network | None in 1.0 (no online/account/cloud dependency) | ADR-0006 |
| Languages | English + Thai (all UI strings via translation keys) | Phase 6 UI checks; font glyph coverage |

Do not claim FPS/hardware performance on untested devices. Every profiling report records device model/SoC/RAM/OS, build commit, scene, settings, sample size, avg/FPS percentiles, and known thermal state.

## 3. Core technical parameters (confirmed for 1.0)

| Parameter | Value | Notes |
| --- | --- | --- |
| Tile size | 16×16 px | Nearest-neighbor filtering |
| Chunk size | 32×32 tiles (512×512 px) | Row-major, 1024 tiles |
| Worlds | Standard 2048×512 tiles (64×16 chunks); Large 4096×768 (128×24 chunks) | Finite; Standard default |
| Logical resolution | 640×360, `canvas_items` stretch, aspect `expand` | Validate scaling/readability in Phase 2/8 |
| Physics tick | 60 Hz | Simulation uses fixed tick/interval logic |
| Chunk streaming | Load radius 3 chunks; unload beyond radius 5; nearest-first | Active ≤ 49 chunks, retained data ≤ 121 |
| Worker tasks | Desktop min(4, CPU−1); mobile max 2 | `WorkerThreadPool`; worker-safe pure code only |
| Chunk apply budget | ≤ 2 chunk mesh/data applies per frame | Avoid hitches; priority nearest-first |
| Day/night | 20 min cycle: day 12, dusk 1, night 6, dawn 1 | Starts 08:00 day 1 |
| Autosave | Every 300 s unpaused + exit/background/manual | Single writer, queued latest-wins |
| Save slots | 4 | Mode (`survival`/`creative`) stored per slot |
| Backups | 2 rotated backups per slot | Atomic staging commit |
| Content format | Typed Godot `.tres` resources with stable namespaced IDs | ADR-0003, `docs/DATA_SCHEMAS.md` |
| Save format | Manifest JSON + state JSON + zstd binary dirty chunks | ADR-0004, `docs/SAVE_FORMAT.md` |
| Test runner | Engine-native headless GDScript runner | ADR-0007, `docs/TEST_PLAN.md` |
| SFX voices | 16 desktop / 12 high-mobile / 8 low-mobile (pooled) | No per-shot allocation after warmup |

## 4. World, simulation, and rendering requirements

- World state is plain chunk data independent of scene nodes. `TerrainGenerator` is deterministic and worker-safe (`docs/WORLD_DESIGN.md`).
- Only dirty chunks are serialized. Unmodified chunks regenerate from seed + generator version; loading with a mismatched unsupported generator version is refused unless a migration exists.
- Tiles render per chunk using batched 2D drawing; never one node per tile; off-screen chunks/entities/particles are culled. Texture atlases and nearest filtering; no runtime image scaling blurring pixel art.
- Streaming ensures collision data for the player's neighborhood exists before the player can enter it; unloaded regions outside the loaded radius behave as solid; world boundary tiles are unbreakable.
- Liquids: finite levels 1–8, bounded flow updates (4 Hz in active chunks near edits, max 64 cell updates per tick), water+lava → basalt, no infinite sources.
- AI/spawning/quests/weather advance on ticks/events; no unbounded per-frame world scans. Pathfinding bounded (A* node/time cap); far enemies sleep/despawn per rules. Boss/add caps in data + `docs/WORLD_DESIGN.md`.
- Save snapshot preparation on main thread; encoding/checksum/write on at most one save worker; load/save concurrency rules per `docs/SAVE_FORMAT.md`.

## 5. Performance budgets (targets to measure)

Budgets use representative benchmark scenes defined in `docs/TEST_PLAN.md`. They are pass/fail targets for Phase 7/8, not claims.

| Metric | PC target | Android high/mid target | Android low target |
| --- | --- | --- | --- |
| Steady gameplay frame rate | 60 FPS (avg frame ≤ 16.7 ms; p95 ≤ 20 ms) | 60 FPS (avg ≤ 16.7 ms; p95 ≤ 20 ms) where hardware supports | 30 FPS (avg ≤ 33.3 ms; p95 ≤ 40 ms) |
| Process memory (steady, surface+chunk load) | ≤ 512 MiB | ≤ 350 MiB | ≤ 250 MiB |
| Cold boot to interactive menu | ≤ 5 s | ≤ 8 s | ≤ 12 s |
| Load Standard save to playable (500 dirty chunks) | ≤ 3 s | ≤ 5 s | ≤ 8 s |
| Autosave main-thread stall | ≤ 100 ms | ≤ 150 ms | ≤ 200 ms |
| Chunk apply/frame | ≤ 2 | ≤ 2 | ≤ 1–2 (validate) |
| Worker concurrent tasks | ≤ 4 (min(CPU−1,4)) | ≤ 2 | ≤ 2 |
| Active particles (cap) | 400 | 250 | 80 |
| Active 2D lights (cap) | 48 | 24 | 12 |
| SFX voices | 16 | 12 | 8 |

- Quality tiers (High/Medium/Low, default auto-selected with manual override in Settings) adjust particles, lights, parallax layers, SFX voices, worker tasks, render scale (low tier may use 75% if visually acceptable), and weather particles only. Gameplay collision, damage, spawn caps, ranges, and save behavior are identical across tiers.
- Android thermal/battery guardrails: pause/limit heavy effects when OS reports thermal pressure (if Godot exposes it) or sustained frame budget misses; never silently reduce gameplay fairness. Pause/background must save safely and resume cleanly.
- Optimization rules: no game logic optimized away by reducing quality; measure before/after with recorded data; no per-frame allocations/pathfinding/global scans in hot loops; pool repeated objects; interval simulation for NPC/environment systems.

## 6. Threading and lifecycle

- Main thread: scene tree, input, physics, world edits, rendering submission, save snapshot capture, chunk apply.
- Worker threads (`WorkerThreadPool`): terrain generation, chunk decompression/checksum, optional save encode/write. Workers access only pure data/RNG inputs and immutable imported definitions; no autoloads, scene nodes, or shared mutable registries. Results applied on main thread after generation-epoch check.
- Chunk pipeline: load cache → dirty file decode (worker) or generate (worker) → main-thread validate/apply → renderer/mesh update budgeted 1–2/frame.
- Android lifecycle: on pause/background, stop simulation, request save if dirty/unsaved, flush cleanly; on resume, restore UI and continue without duplication/loss. Tests required in Phase 8.

## 7. Input, UI, localization, accessibility

- All gameplay input flows through `InputIntent` (ADR-0005); device bindings live in input mapping/settings. UI screens consume control input directly.
- Logical 640×360 world view scales across aspect ratios/safe areas; HUD/Controls respect Android cutouts (`DisplayServer.get_display_safe_area`), touch targets sized for fingers (≥ 48 dp-equivalent), movable/resizable touch controls, settings persistence.
- All UI text uses translation keys; English and Thai must be complete; layout supports text expansion/wrapping; font assets must include Thai/Latin glyphs (OFL/verified license).
- Accessibility features: UI scale 80–150%, high-contrast/readable theme, colorblind-safe cues (icon/shape/pattern + color), screen-shake toggle, damage-number toggle, subtitles/captions for key audio cues, vibration toggle, hold/toggle options for actions where applicable, keyboard/controller rebinding, touch layout customization. Accessibility must be testable via settings checks, not only visually assumed.

## 8. Data, saves, and security requirements

- Content validation at boot/CI via `ContentDB` + `tools/validate_content.gd` (duplicate IDs, missing refs/localization, invalid ranges).
- Save safety per `docs/SAVE_FORMAT.md`; no object deserialization; bounds-checked decoding; atomic staging/rotation; checksums; explicit recovery UI; migrations with fixtures.
- Never commit secrets/signing keys/passwords; `export_presets.cfg` ignored by default; signing credentials supplied only via secure environment/keystore outside git.
- Public repo; no personal data/telemetry. Offline features never require network. If post-1.0 networking is approved, server authority, input validation, rate limits, and anti-cheat design are required before any online feature ships (ADR-0006).
- File IO confined to `user://` save/settings paths; no arbitrary paths from save files; validate all external/file input as untrusted.

## 9. Testing and CI

Test levels, benchmark scenes, fixture seeds, and commands are specified in `docs/TEST_PLAN.md`. No CI workflow is added until a real headless test command exists (Phase 2); then CI runs content validation, unit/integration tests, and later export smoke builds. Test results must actually run; environment limitations are reported.

## 10. Build and release requirements

- Pin exact Godot version/export templates (4.8-stable) in build docs; record hashes/source. PC exports: Windows x86_64 and Linux x86_64; Android: arm64-v8a APK/AAB (AAB if store packaging chosen later). Exact export configs/commands in Phase 8.
- Versioning: game version follows SemVer starting `0.1.0` during development and `1.0.0` at release; `save_version` and `generator_version` are separate integers. Changelog + known issues maintained; release only after Phase 9 gate and approval.
- Dependency/license audit in Phase 9: MIT for original code/docs; Godot MIT; fonts/assets in `docs/ASSET_LICENSES.md`; no third-party game addons planned for 1.0.

## 11. Known technical risks

1. Godot 4.8-stable runtime/editor behavior in this aarch64 Android userspace is unverified; fallback options require setup/testing in Phase 2.
2. Android export SDK/JDK/templates and signing pipeline unverified until Phase 8.
3. Low-tier Android performance budgets unproven until real profiling; quality tiers may need tuning.
4. Content scope is large; Phase 4–6 must hold to the GDD minimums and not silently absorb post-1.0 backlog.
5. 1.0 save compatibility across pre-release builds is not guaranteed; migrations are mandatory from 1.0 onward.
