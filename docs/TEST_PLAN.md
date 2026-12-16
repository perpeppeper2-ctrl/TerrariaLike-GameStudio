# Test Strategy and CI Plan — 1.0

**Status:** Phase 1 plan approved. Phase 2 established the working headless runner (`tests/run_tests.gd`, 34 tests passing) and content validator; Phase 3 expanded unit/integration coverage to **62 tests (511,451 assertions across 13 files)** covering deterministic generation, chunk streaming, mining/placing interaction, and save/recovery/migration. Remaining Phase 4–8 test levels and CI remain planned; no CI workflow is active.

## 1. Principles

- Tests must be **actually executed**; results record command, environment, and pass/fail. Skips are explicit and approved, never silent.
- Deterministic and headless-first: pure logic tests run without a display/audio device; fixed seeds and fixed tick counts; no wall-clock sleeps.
- Test behavior and contracts, not implementation details. Every bug fix adds a regression test where practical.
- No fake tests, no mocked-out core rule presented as verified, no coverage percentages invented without measurement.
- Tests mirror `game/` modules under `tests/` (e.g., `game/inventory/` ↔ `tests/unit/inventory/`), with shared fixtures in `tests/fixtures/`.
- Content validation and asset/manifest validation are part of the test gate so missing IDs/keys/assets fail before runtime.

## 2. Test tooling

- **Runner:** engine-native headless GDScript test runner under `tests/` (ADR-0007), no third-party test addon initially.
- **Invocation (verified in Phase 2):** `godot --headless --path game --script ../tests/run_tests.gd` from the repository root (works on a normal desktop after one `godot --headless --path game --import` or editor open; this Android device uses the glibc-loader invocation and local class-cache note in `docs/PHASE_2_REPORT.md`). Optional `--dir=tests/selfcheck --filter=<substring>`. If a launcher is needed, `docs/PHASE_2_REPORT.md` records the exact working command; tests remain owned by the repository's `tests/` tree.
- Every test runner run prints a summary (passed, failed, assertions, files) and exits non-zero on any assertion or compile failure. Skipped tests and durations are not supported/output by the Phase 2 runner (there are no skipped tests). GDScript runtime errors cannot be intercepted by the runner; tests assert state so failures surface as assertion failures. Tests run sequentially by default for deterministic output; parallelism only for isolated pure tests once proven safe.
- Assertions are built into the runner (failure messages include expected/actual values; no stack traces); no external assertion library required.

## 3. Test levels and required coverage

### 3.1 Unit tests (pure, headless, fast)

| Area | Required checks |
| --- | --- |
| Math/hash/RNG | Seed streams derive deterministically; independent streams do not interfere; stable hash fixtures |
| Damage/status | Defense formula incl. 80% cap, minimum 1 damage, level-up refill, status tick timing/i-frames, Weakened, Chilled, Scorched, fall damage, lava, drowning; cooldown groups; one Well-Fed buff replace rule |
| Inventory/equipment | Add/remove/counts, max stack 200/1, partial add remainder, split/merge/swap/quick-move/drop preserve totals, full inventory returns remainder, 10+30 slot hotbar view single source of truth, 5 equipment slots, accessory/armor stat aggregation, chest 20-slot transfers, invalid moves rejected |
| Gathering/tool tiers | Matching `required_tool` and tool tier ≥ `required_tier` required for mining/chopping/hammering; wrong tool/tier yields no break progress or drop; unbreakable tiles/walls cannot be broken or placed over; background wall placeables require exactly one of `tile_id`/`wall_id`; broken tiles/walls return defined drops |
| Crafting | Recipe validation, missing ingredient/station/flag errors, atomic consume/produce, output-will-not-fit failure leaves inputs unchanged, no partial craft, multi-craft, station proximity range check |
| Progression/skills | XP formula, level cap 30, 29 skill points, 3×3×2 skill tree shape, rank limits, prerequisites/tier order, acyclic validation, respec requires a lit Campfire within 4 tiles, deducts fixed 100 Lumen atomically, and refunds all spent skill points; failure leaves state unchanged |
| Housing | Valid room accepted; missing wall/door/light/table/chair/size/reachability each rejected with reason; flood fill cap 300; revalidation throttled on edits |
| NPC/trade/schedule | Role/shop/quest data validation, fixed prices, 25% sell floor, unsellable quest items, stock refresh at dawn, schedule state transitions at 6/18/22, bounded waypoint/teleport fallback |
| Quests/loot/crops/fish | Objective progress/complete/turn-in, prerequisites acyclic, notice daily rotation deterministic, loot table bounds/determinism, crop dawn increment/`days_to_mature` 2–4/derived 3-stage formula and harvest yields, fishing table filters by biome/time/weather with Cinder Peaks exempt (no fish table) |
| Time/weather | 20-minute cycle segments, day count at dawn, deterministic weather transitions every 240–480 s of gameplay, biome-valid weather only, cold exposure condition |
| Save codec | Manifest/state schema parse/encode, chunk encode/decode round-trip equality, palette order independence, palette-count >255 rejection and writer `PALETTE_OVERFLOW`, payload size checksum, bounds checks, unknown ID rejection, invalid ranges, no object deserialization |
| Migrations | Fixture-based older→current migration; failed migration leaves original untouched; newer save rejected |
| Content schemas | Data schema validator tests (bad IDs/ranges/refs fail with actionable messages) |
| Content validator | Duplicate IDs, missing localization keys (`en`/`th`), missing asset refs, missing item/station/enemy/boss references, invalid recipes, invalid loot/status ranges, fish-table coverage for biomes with tables only, minimum content counts → actionable error and non-zero exit |
| Assets/audio/VFX manifest | Every referenced art/audio/VFX asset exists; every file has a license registry row; `PLACEHOLDER` blocks release check; naming/path layout; every data-referenced SFX/VFX manifest entry resolves; all critical audio cues have captions |

### 3.2 Integration tests (headless scenes, fixed tick steps)

1. **World + save round-trip:** generate a fixture world (seed `phase1-alpha`/`bravo`/`charlie` at Standard/Large), edit tiles/walls/liquids/container, save, reload, verify edits persist and unmodified chunks regenerate identically to fresh generation.
2. **Streaming and ordering:** generate/load chunks in different orders yields identical hashes; chunk boundary edits near ±31/32 coordinates do not corrupt neighbors; load radius 3/unload radius 5 hysteresis; unload only marks dirty chunks pending and never writes disk; next staged save persists dirty chunks atomically.
3. **Gather → craft → equip → damage → loot:** mine/craft/equip a tiered weapon/armor/accessory against a dummy enemy, including wrong-tool/tier rejection and wall place/break drop checks; verify damage/defense/status and loot/XP flow; verify a full loop through `GameEvents` and systems.
4. **Combat/boss state machine:** scripted fixed-tick boss fight exercises phases, telegraph→attack timing, add cap ≤6, arena seal/unseal, defeat flag persistence, no soft-lock on player death/victory.
5. **Hazards/housing/schedules:** world hazard ticks at fixed ticks; NPC recruited → invalid house → waits; valid house → schedule cycle and trade restock; blocked movement teleports after 5 s.
6. **Crafting/inventory/chest UI service calls:** atomic operations through services with inventory/chest/station contexts.
7. **Save safety:** staged commit rotation, corrupt `main` → recovery candidates; crash points between rotations leave a valid backup; concurrent save trigger queues once; load blocked during save; save failure leaves previous save intact.
8. **Android lifecycle simulation (as far as headless permits):** pause/background save trigger and resume flow; full device verification in Phase 8.
9. **Menu flow / settings:** content validation failure blocks world start; settings load/save/invalid fallback; language switch updates labels (Phase 6 UI tests).
10. **Input intent:** simulated keyboard/controller/touch events map to expected `InputIntent` fields and UI controls (Phase 6).

### 3.3 Content validation suite

- `tools/validate_content.gd` run as a test suite entry and as a standalone command: loads all `.tres`, validates schemas/IDs/references/ranges/localization keys/asset manifest links, asserts minimum content counts from GDD section 11 (fail if below), and verifies boss/arena/NPC mappings match `docs/GDD.md` and `docs/WORLD_DESIGN.md`.
- Tests must not require every content count before content phases; during Phases 2–4 the validator reports a clear "content minimum not yet met" list without pretending 1.0 content is complete. The final counts are a Phase 5/7 gate.

### 3.4 Gameplay acceptance flows (manual/scripted, Phases 6–8)

- **New player flow:** new Survival Standard world → move/jump/mine/chop/place → craft Workbench and Driftwood tools/weapon → survive first night → save/quit/reload.
- **World progression:** reach each surface biome; craft Sunbrass/Frostforged/Cindersteel/Hollowforged gear with required stations/protection; defeat all 5 bosses in order; complete main chain, 6 side quests, notice tasks; recruit/house all 6 NPCs; farm/fish/cook/alchemy; reach skyreach islet; discover all structure types.
- **Creative flow:** create Creative world, fly/invulnerable/instant build/full palette; confirm no Survival progression/quest credit; separate save mode badge.
- **Accessibility/localization:** complete all settings toggles; keyboard-only, controller-only, touch-only flows; 80–150% UI scale; high contrast, captions, reduced flashing/shake, Thai layout check.
- **Failure flows:** full inventory, missing station, corrupted save/recovery, invalid house messaging, low storage/save failure, app background/resume on Android.

Every acceptance flow produces a dated evidence record (screenshots/logs/checklist) in Phase 7/8 reports; manual passes are not labeled automated tests.

### 3.5 Performance and soak tests (Phase 7/8)

Benchmark scenes defined here; targets in `docs/TECHNICAL_SPEC.md`:

| Benchmark | Setup | Metrics |
| --- | --- | --- |
| B1 Steady surface exploration | Standard world, Verdant/Sunscar/Frostpeak/Cinder traversal, weather active, normal HUD | avg/p95 frame time, FPS, memory, active chunks, particles/lights, streaming hitches |
| B2 Underground/Hollow Deep | Cave/Hollow Deep traversal with lava/crystal lights, enemies | same plus chunk load time and liquid update cost |
| B3 Stress combat (synthetic) | Synthetic stress mode bypassing normal spawner caps: 100 active enemies/projectiles/drops/particles within render/VFX tier budgets; not a legal world spawn state | frame time percentiles, logic tick cost, GC/allocation indicators available in profiler |
| B4 Mass tile edits/liquid | rapid mining/placing and bounded liquid flow near chunk boundaries | edit latency, dirty chunk tracking and staged-save cost, visual correctness, no hitch spike beyond budget |
| B5 Save/load | 500 dirty chunks Standard save; autosave during gameplay | main-thread stall, total save/load time, memory peak, failure handling |
| B6 Boss fights | each of 5 bosses, all phases/adds/telegraphs | frame time, pooled VFX/SFX caps, readability checklist |
| B7 Long session/soak | 60+ minutes automated/scripted gameplay with periodic save, chunk streaming, combat | memory growth, open handles/nodes, save health, no drift/leak |
| B8 Cold boot/load | launch to menu and menu to playable save | boot/load times per platform tier |

- Each measurement record: device model/SoC/RAM/OS, build commit, quality tier, scene/settings, sample duration, avg/p95/min FPS or ms, memory, thermal/battery notes for Android. No unmeasured FPS/memory claims.

### 3.6 Platform tests (Phase 8)

- PC (Linux x86_64, Windows x86_64): launch, input, save path, resolution/window mode, controller, performance smoke.
- Android (arm64-v8a device/emulator as available): install/launch, touch layout/safe areas, background/resume save integrity, storage permission-free usage, audio pause, thermal/performance tier check, no signing secrets in artifacts. Emulators do not substitute for at least one real-device pass where hardware is available; unavailable hardware is reported honestly as unverified.

## 4. Fixtures and test data

- World seeds: `phase1-alpha`, `phase1-bravo`, `phase1-charlie` for both Standard and Large sizes; checked for required biomes/structures/spawn safety.
- Save fixtures under `tests/fixtures/saves/`: valid current save, older-version save for each migration, corrupt variants (bad magic, bad version, wrong file/payload checksum, truncated file, oversized palette/strings, palette count >255, unknown IDs, invalid JSON, missing chunk/state/manifest, duplicate chunk entries, bad coordinates). Keep fixtures small/synthetic; no personal data/secrets.
- Content fixtures: minimal valid `.tres` set and intentionally invalid variants per validation rule; they live in test-only directories and never ship in `game/data/`.
- RNG tests use fixed seeds and expected hashes/counts; do not assert platform-dependent float formatting or timing order across threads.

## 5. CI plan (not active yet)

**No `.github/workflows` runnable workflow exists.** Phase 2 kept verification local-only (P2-09 deferred: no verified GitHub runner executes the device-specific Godot setup yet; no fake workflow was added). Local headless commands are recorded in `docs/PHASE_2_REPORT.md`. Planned jobs once a runner exists:

1. **docs-check:** Markdown relative links, required docs, frontmatter structure, no CRLF/trailing whitespace/secret patterns (cheap shell/Python; no heavy deps).
2. **content-validate:** `godot --headless --path game --script ../tools/validate_content.gd` (after tools exist).
3. **unit-integration:** `godot --headless --path game --script ../tests/run_tests.gd` on Ubuntu runner with pinned Godot `4.8-stable`; upload test log.
4. **export-smoke (later, Phase 8+):** PC export smoke; Android build only when SDK/templates/signing are configured via encrypted CI secrets outside git. No secrets in repo/logs; PRs from forks do not get signing secrets.
5. **license/manifest check:** every asset has registry/manifest entries; placeholder/release audit in release branch.

CI must fail honestly; flaky tests are fixed/quarantined with documented reason, not silently retried. Local runs are recorded even before CI exists.

## 6. Phase-by-phase verification expectations

| Phase | Tests/checks that must actually run before the gate |
| --- | --- |
| 1 | Documentation integrity (links, required docs, cross-doc consistency, frontmatter) + independent review; no runtime tests claimed |
| 2 | Godot install/version evidence; headless runner smoke; player movement/collision tests; deterministic tile foundation tests; baseline frame/time measurement recorded where environment permits |
| 3 | Generator determinism + structure validation tests; chunk streaming/boundary tests; save/load round-trip, corruption matrix, backup recovery, migration fixture tests |
| 4 | Inventory/crafting/combat/progression unit+integration tests; gather→craft→equip→fight→loot; content validator on Phase 4 data |
| 5 | All biome/enemy/boss/NPC/quest/crop/fish content validation; spawning/hazard/schedule/boss state tests; content minimum counts |
| 6 | UI flow tests, settings/accessibility toggles, localization key completeness (en/th), input-intent/touch layout tests, audio/VFX budget smoke |
| 7 | Full test suite green, acceptance traceability pass, benchmark B1–B8 measurements, soak results, bug closure evidence |
| 8 | PC/Android export builds, install/run smoke, lifecycle/save tests on devices, recorded artifact/performance data |
| 9 | Clean checkout build/test reproducibility, final content/asset/license audits, release checklist |

## 7. Reporting and honesty

- Every phase report lists exact commands and results (pass/fail/skip counts) and environment limitations (e.g., engine absent, no physical Android device).
- A test that cannot run is marked blocked, not passed. A feature without its required test/acceptance evidence is not marked complete.
- Requirement-to-test traceability is tracked in `docs/ACCEPTANCE_CRITERIA.md` and updated as tests are added in later phases.
