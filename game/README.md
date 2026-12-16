# game/ — Godot 4.8 Project (Phase 2 headless foundation)

This directory is the real Godot project (`project.godot`, main scene `res://world/test_map.tscn`).
Phase 2 scope is deliberately small: movement/collision test slice, tile/chunk foundation,
settings/content skeleton, and placeholder art. Save/load, world generation, inventory,
crafting, combat, UI, audio, localization, and 1.0 content do **not** exist yet.

## Layout

```text
game/
├── project.godot            # 640×360 canvas_items/expand, nearest filter, 60 Hz physics, 3 autoloads, input map
├── core/
│   ├── settings_store.gd    # SettingsStore autoload: defaults, validated load/save, safe fallback
│   ├── content_db.gd        # ContentDB autoload: .tres tile/item loading + partial schema validation
│   └── game_events.gd       # GameEvents autoload: typed signal bus only
├── world/
│   ├── tile_def.gd          # Phase 2 TileDef subset (Resource)
│   ├── edit_result.gd       # EditResult {ok, error}
│   ├── world_state.gd       # WorldState: chunks, tile/wall/liquid storage, solidity/collision queries
│   ├── test_map.gd          # Builds the test map, chunk renderers, player + camera
│   └── test_map.tscn        # Main scene
├── chunks/
│   ├── chunk_data.gd        # ChunkData: 32×32 row-major tile/wall/liquid arrays + dirty flag
│   └── chunk_renderer.gd    # ChunkRenderer: per-chunk Node2D, one batched _draw()
├── items/item_def.gd        # Phase 2 ItemDef subset (Resource)
├── player/
│   ├── input/input_intent.gd    # Device-independent intent snapshot
│   ├── input/input_router.gd    # InputMap → InputIntent (keyboard/mouse defaults only in Phase 2)
│   ├── movement_config.gd       # Movement tuning Resource type
│   ├── player_motor.gd          # Pure movement + axis-separated tile collision
│   ├── player_controller.gd     # Node2D wrapper driving the motor each physics tick
│   └── camera_follow.gd         # Camera2D with built-in smoothing
├── data/
│   ├── tiles/*.tres         # 4 test tiles (grass, dirt, stone, wood)
│   ├── items/*.tres         # 2 test items (dirt_block, stone_block)
│   └── movement/movement_config.tres  # All Phase 2 movement tuning
└── assets/
    ├── README.md            # Placeholder notice
    └── tilesets/PLACEHOLDER_tileset.png  # 80×16 flat-colour 5-tile placeholder atlas
```

## Run

From the repository root (normal desktop checkout):

```sh
godot --headless --path game --import                                 # once per checkout
godot --headless --path game --script ../tests/run_tests.gd
godot --headless --path game --script ../tools/validate_content.gd
godot --headless --path game --script ../tools/benchmark_baseline.gd
godot --headless --path game --fixed-fps 60 --quit-after 600          # boot smoke
```

This Android device needs the glibc-loader invocation and a local `.godot/global_script_class_cache.cfg`
workaround because editor import crashes here; exact commands and limits are in
[`docs/PHASE_2_REPORT.md`](../docs/PHASE_2_REPORT.md). No per-tile nodes are used for rendering.

## Autoload deviation

Phase 2 registers only `SettingsStore`, `ContentDB`, and `GameEvents` (in that order). The final
five-autoload contract keeps `SaveService` and `App` for Phase 3+; see `docs/ARCHITECTURE.md` §5.

## Scope limits (not bugs to assume are implemented)

- No `SaveService`/`App`, save/load, persistence, chunk streaming, or generation.
- No mining/placing/interaction, inventory/hotbar, crafting, combat, enemies, NPCs, or farming.
- No one-way platforms, drop-through, swimming/liquid simulation, dash, controller/touch input,
  cursor/stick aiming, rebinding, or UI screens; Phase 2 input covers default keyboard/mouse actions only.
- `TileDef`/`ItemDef` are partial schema subsets (see `docs/PHASE_2_REPORT.md`); content is placeholder data.
- Placeholder tileset is not final art; see `game/assets/README.md` and `docs/ASSET_LICENSES.md`.
