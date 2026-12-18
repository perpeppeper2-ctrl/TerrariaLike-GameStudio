# game/ — Godot 4.8 Project (Phase 6 headless UI/presentation)

This directory is the real Godot project (`project.godot`, main scene `res://world/test_map.tscn`).
Phases 2–5 added the headless movement test map, world/save systems, gameplay systems, and the
complete 1.0 `.tres` content dataset with pure simulation modules. Phase 6 adds the headless-testable
UI/session/settings/App/localization/input/touch/audio/presentation layer, original placeholder
assets/audio and OFL fonts.

**Not yet integrated:** no live `WorldRuntime` scene wires gameplay to the UI/session, no display/GPU
rendering or physical input/audio output has been verified (headless only), no Android/PC export
exists, and 462 of 464 manifest assets are labeled **PLACEHOLDER** (not final art/audio).

## Layout (Phase 6 additions)

```text
game/
├── project.godot               # 640×360 canvas_items/expand, nearest filter, 60 Hz physics, 5 autoloads, 24 input actions
├── core/
│   ├── settings_store.gd       # SettingsStore autoload: 30 defaults, sanitize/range/enums, atomic save+bak
│   ├── content_db.gd           # ContentDB autoload: .tres validation + asset/manifest/localization validation
│   ├── game_events.gd          # GameEvents autoload: typed signal bus
│   ├── app.gd                  # App autoload: quality tiers, settings→audio/display/accessibility/locale/device, background pause
│   ├── localization_service.gd  # EN/TH JSON catalogs, fallback, placeholders
│   └── stable_hash.gd
├── audio/audio_director.gd     # Buses, pooled 16-voice SFX, music/ambience, captions, pause (headless state)
├── presentation/presentation_director.gd  # Quality budgets, tint/weather, VFX eviction, shake/damage/flash policy
├── player/input/
│   ├── input_intent.gd
│   ├── input_bindings.gd       # Physical baseline, keyboard/mouse/controller rebind, conflicts, reset/persist
│   ├── input_router.gd         # Modes, device merge, touch handling, glyphs/prompts
│   └── touch_layout.gd         # Safe-area logical rects, 48 px targets, handedness, custom positions
├── ui/
│   ├── ui_layout.gd            # Logical viewport/safe rect, HUD non-overlap layout
│   ├── game_ui.gd              # Screens: menus/slots/world setup/recovery/settings/HUD/pause/inventory/crafting/chest/equipment/trade/NPC/quest-map/death/help/hint/touch
│   └── game_session.gd         # Session state/flow, saves, craft/trade/quest/hints/settings, audio/presentation wiring
├── world/…                     # Phase 2–5 test map, terrain/chunks/interaction, content simulations (unchanged scope)
├── data/…                      # Complete 1.0 .tres content (42 tiles, 4 walls, 141 items, 99 recipes, 15 statuses, 18 skills, 5 biomes, 10 weather, 20 enemies, 5 bosses, 25 loot, 6 NPCs, 17 quests, 4 crops, 4 fish tables, 30 telegraphs)
└── assets/
    ├── art_manifest.json       # 464 entries (462 placeholders + 2 final OFL fonts)
    ├── README.md               # manifest counts/localization/regeneration notes
    ├── localization/strings.{en,th}.json  # 1116 keys each
    ├── fonts/                  # Silkscreen + Sarabun TTFs with OFL texts
    ├── icons/{items,statuses,ui}/, ui/, vfx/, backgrounds/, sprites/, audio/{sfx,music,ambience}/  # generated placeholder assets
    └── tilesets/PLACEHOLDER_tileset.png
```

## Run

From the repository root (desktop with Godot `4.8-stable` in `PATH`):

```sh
godot --headless --path game --script ../tests/run_tests.gd
godot --headless --path game --script ../tools/validate_content.gd
godot --headless --path game --script ../tools/benchmark_phase6.gd
godot --headless --path game --fixed-fps 60 --quit-after 600          # boot smoke (no display)
```

On this Android device use the glibc-loader invocation documented in `docs/PHASE_2_REPORT.md`; the
editor import step crashes here, so tests rely on the gitignored local `.godot/global_script_class_cache.cfg`
and runtime raw-image/font loading. No per-tile nodes are used for rendering.

## Scope limits (not implemented / unverified)

- No live `WorldRuntime` scene integration: `test_map.gd` mounts the UI layer and calls
  `GameSession.tick`, but terrain streaming, player movement loop, combat/enemies/bosses, NPC
  schedules, crops/fishing, placeables, chest loot seeding, and rendering are not wired to it.
- No display/GPU rendering verification, physical keyboard/mouse/controller/touch tests, real audio
  output/loudness checks, Android background lifecycle checks on a device, or Thai glyph/typography
  visual review. All Phase 6 evidence is headless logic/state/layout tests and timings.
- No exported PC/Android build or active CI workflow. Export templates/Android SDK are not configured.
- 462 of 464 manifest assets are generated placeholders; `docs/ASSET_LICENSES.md` and
  `game/assets/README.md` record provenance and status.
