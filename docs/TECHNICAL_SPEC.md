# Technical Specification — Draft

**Status:** Phase 0 baseline. Targets and proposed defaults must be validated with real builds/profiling in later phases. No code exists yet.

## 1. Environment baseline (verified 2026-12-16)

- OS/device: Android 16 environment (aarch64, arm64-v8a), Linux 6.1 kernel, 8 CPU cores, ~11 GiB RAM, ~165 GiB free disk.
- Shell environment: AntiGem built-in Linux environment with `pkg`, `proot-distro` (available, no rootfs installed yet).
- Tools found: `git 2.56.1`, `gh 2.106.1`, `opencode 2.5.1`, `node 26.14.0`, `npm 12.2.3`, `pnpm 12.29.0`, `python3 3.14.10`, `java 21`.
- GitHub: authenticated as `perpeppeper2-ctrl` with `repo` and `workflow` scopes. Target repository status is recorded in `DEVELOPMENT_STATUS.md`.
- Engines installed: **none**. Godot and Unity are both absent.
- Godot official release checked: `4.8-stable` (published 2026-12-10) provides Linux arm64 editor and Android export templates; these are not installed yet.
- No game engine runtime has been verified in this environment. Phase 2 must install and smoke-test before game coding.

## 2. Platform targets

| Target | Goal | Notes |
| --- | --- | --- |
| PC (Windows/Linux, x86_64) | 60 FPS at 1080p on typical hardware | Export templates and packaging configured in Phase 8 |
| Android high/mid tier (arm64) | 60 FPS where hardware supports it | Touch controls, thermal-aware quality tiers |
| Android low tier (arm64) | 30 FPS target | Lower particles/lighting/audio concurrency, not reduced gameplay fairness |

Do not promise FPS on hardware that has not been tested. Record device model, SoC, RAM, OS, settings, scene, and measurements in profiling reports.

## 3. Core technical parameters (proposed until validated)

| Parameter | Initial proposal | Validation phase |
| --- | --- | --- |
| Engine | Godot `4.8-stable` | Phase 2 smoke test |
| Language | Typed GDScript | Phase 2 |
| Tile size | 16×16 px | Phase 2/3 |
| Chunk size | 32×32 tiles (512×512 px) | Phase 3 benchmark |
| Logical resolution | 640×360, aspect-aware scaling, nearest-neighbor pixel filtering | Phase 2/8 device tests |
| Simulation tick | 60 Hz physics; fixed-step gameplay logic where practical | Phase 2/7 |
| Default load radius | 3–5 chunks around camera, configurable | Phase 3 profiling |
| Input | Abstracted intents: touch, keyboard/mouse, controller | Phase 6/8 |
| Content data | Typed Godot `Resource` `.tres` with stable string IDs | Phase 1/4 |
| Save format | Versioned metadata + compressed binary chunk payloads, checksum, backup rotation | Phase 3 |
| Multiplayer | Not implemented; server-authoritative design boundaries only | Phase 1 scope decision |

## 4. World engine requirements

- Deterministic world generation from a seed. Subsystems use independent RNG streams so content additions do not unpredictably rewrite unrelated areas.
- Tile layers: foreground blocks, background walls, liquids where supported, plus metadata. Tile IDs resolved via registry; save files store stable IDs, not array positions.
- Chunk manager: load/generate near player/camera, unload far chunks, flush dirty chunks before unload, keep loaded collision coherent.
- Mining/placing validated for reach, tool capability, protected areas, and collision rules; all edits go through World API.
- Rendering: batched chunk tilemap/mesh drawing, atlases, off-screen culling; no one-node-per-tile architecture.
- Persistence: only dirty chunks and changed world/entity state are saved. Unmodified chunks regenerate deterministically from seed + generator version.
- Generator versioning: changing generation logic must be recorded so existing saves can continue using their stored modified chunks consistently.

## 5. Save system requirements

- Local save works offline with no account or network.
- Format includes `save_version`, generator version, seed, timestamps, checksum, and module sections.
- Atomic write protocol: write temp file → flush/close → verify → replace main → keep prior valid file as backup (at least 2 rotating slots).
- Corruption/truncation detection via checksum; load falls back to prompt offering newest valid backup; never silently overwrite the only good copy.
- Migration pipeline for older save versions with tests using fixture saves. Newer unknown format fails safely with a clear message.
- Autosave and manual save must not overlap; pause/backgrounding on Android triggers safe save behavior and restore state without data loss.
- Cloud save (if added) keeps local-first behavior and explicit conflict resolution/version history.

## 6. Gameplay data and validation

- Content definitions use stable IDs; runtime errors for duplicates/missing references are caught by tool validation and tests.
- Recipe matching, inventory stack rules, equipment slots, damage/status math, and loot tables are pure/testable logic.
- Bosses use phase/attack definitions with telegraph timings that can be tested headlessly.
- RNG for gameplay can be seeded for tests; separate cosmetic RNG where determinism is not needed.

## 7. Performance engineering

- Targets: 60 FPS on supported PC and capable Android hardware; 30 FPS target on low-tier Android. Actual results require measurement.
- Frame budget rules: no per-frame allocation in hot loops; pool frequent objects; avoid per-frame full-world scans; interval/event-driven automation and AI; bounded pathfinding and spawn checks.
- Texture memory: atlas small sprites; avoid duplicate textures; import compression settings chosen per asset type and validated on device.
- Rendering: cull off-screen; limit lights/particles on mobile tiers; cap visible damage numbers/projectiles; avoid full-screen overdraw.
- Android: adaptive quality settings (particles, lighting, background parallax, audio voices, resolution scale), thermal/battery-aware defaults, pause/resume safety, safe areas and varied aspect ratios.
- Profiling tests: benchmark scenes for chunk streaming, tile edits, many enemies, many projectiles/particles, large inventory, save/load, long-session memory (no-leak check), and network load if/when multiplayer exists. Record before/after results.

## 8. Networking and security requirements (when online scope is approved)

- Server authoritative for important state: movement sanity checks, inventory, crafting results, loot, damage, currency, permissions. Client messages are requests, not trusted facts.
- Versioned protocol; authentication/session tokens never hardcoded; secrets stay server-side in environment/config outside git.
- Interest management: sync only nearby players/chunks/entities; delta/compressed updates where appropriate; throttled tick rates by entity type; client interpolation; optional prediction for local movement only if reconciliation is tested.
- Rate limiting and validation against malformed packets; moderation tools (report/block/kick/ban), permissions, minimal personal data.
- Offline play never depends on backend availability.

## 9. Testing strategy

- **Unit tests:** pure logic (inventory, recipes, damage, world queries, generators with fixed seeds, save serialization/migration).
- **Integration tests:** world edit + save/load round-trip, mining/crafting/combat flows, chunk streaming boundaries, UI-to-system wiring.
- **Headless runs:** Godot headless execution in CI/dev environment where feasible; tests live in `tests/` and return non-zero exit on failure.
- **Performance tests:** timed benchmark scripts with recorded baselines, not CI-fragile absolute FPS assertions on shared runners.
- **Manual checks:** controls on device/emulator/PC, touch layout, rotation/safe areas, background/resume, audio, readability, accessibility settings.
- Test framework choice (engine headless scripts vs addon) is a Phase 1/2 decision; do not add a dependency without need.

## 10. Build and release requirements

- Pin Godot version and export templates; record exact version in build docs.
- Android SDK/JDK/export templates verified in Phase 8; package/signing credentials supplied through environment/secret storage, never committed. `export_presets.cfg` is ignored by default because it can contain signing secrets; use a secret-free template when tracked.
- CI added once a deterministic test command and build exist: lint/validation, tests, export smoke builds. Do not add a fake CI workflow that cannot run.
- Versioning: semantic versioning for releases, save-format version independent from game version. MIT license for original code; third-party dependencies/assets recorded with licenses.
- Changelog and known-issues list maintained each release.

## 11. Accessibility and localization

- UI scale, readable contrast, subtitles/captions for important audio cues, screen-shake toggle, vibration toggle, rebindable controls, touch layout customization, colorblind-safe feedback.
- All UI strings externalized into translation keys; initial languages English and Thai with a structure that supports more (verify font glyph coverage).
