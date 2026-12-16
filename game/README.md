# game/ — Godot 4.8 Project (Phase 3 headless world systems)

This directory is the real Godot project (`project.godot`, main scene `res://world/test_map.tscn`).
Phase 3 adds pure world systems on top of the Phase 2 core foundation: deterministic terrain
generation, chunk streaming, mining/placement interaction, and the 4-slot save/recovery system.
`WorldRuntime` scene integration, inventory, crafting, combat, UI, audio, localization, and
full 1.0 content do **not** exist yet.

## Layout

```text
game/
├── project.godot               # 640×360 canvas_items/expand, nearest filter, 60 Hz physics, 4 autoloads, input map
├── core/
│   ├── settings_store.gd       # SettingsStore autoload: defaults, validated load/save, safe fallback
│   ├── content_db.gd           # ContentDB autoload: .tres tile/item loading + partial schema validation
│   ├── game_events.gd          # GameEvents autoload: typed signal bus only
│   └── stable_hash.gd          # StableHash: SHA-256 helpers, seed derivation, 31-bit mix, 1D/2D noise
├── world/
│   ├── tile_def.gd             # Partial TileDef (Resource, incl. drops/place_item_id)
│   ├── edit_result.gd          # EditResult {ok, error}
│   ├── world_state.gd          # WorldState: chunks, tile/wall/liquid storage, solidity/collision queries
│   ├── interaction_result.gd   # InteractionResult {ok, error, tile_id, drops}
│   ├── interaction_service.gd  # InteractionService: reach, tool/tier gating, mining/placing/drops
│   ├── test_map.gd             # Builds the test map, chunk renderers, player + camera
│   └── test_map.tscn           # Main scene
├── terrain/
│   └── terrain_generator.gd    # TerrainGenerator: pure deterministic biomes, strata, caves, liquids
├── chunks/
│   ├── chunk_data.gd           # ChunkData: 32×32 tile/wall/liquid arrays + levels 0..8 + dirty flag
│   ├── chunk_streamer.gd       # ChunkStreamer: load 3 / unload 5 hysteresis, pending dirty memory
│   └── chunk_renderer.gd       # ChunkRenderer: per-chunk Node2D, one batched _draw()
├── save_system/
│   ├── save_service.gd         # SaveService autoload: 4 slots, queue, recovery, v0→v1 migration
│   ├── save_repository.gd      # SaveRepository: staging validation, atomic rotation, 2 backups
│   ├── save_schema.gd          # SaveSchema: manifest/state JSON validation & limits
│   ├── chunk_codec.gd          # ChunkCodec: USAC zstd dirty-chunk binary codec (≤64 KiB, ≤255 palette)
│   └── save_error.gd / save_result.gd / load_result.gd / slot_info.gd
├── items/item_def.gd           # Phase 2/3 ItemDef subset (Resource)
├── player/
│   ├── input/input_intent.gd   # Device-independent intent snapshot
│   ├── input/input_router.gd   # InputMap → InputIntent (keyboard/mouse defaults only)
│   ├── movement_config.gd      # Movement tuning Resource type
│   ├── player_motor.gd         # Pure movement + axis-separated tile collision
│   ├── player_controller.gd    # Node2D wrapper driving the motor each physics tick
│   └── camera_follow.gd        # Camera2D with built-in smoothing
├── data/
│   ├── tiles/*.tres            # 11 test/phase-3 tiles
│   ├── items/*.tres            # 8 test/phase-3 block items
│   └── movement/movement_config.tres  # All movement tuning
└── assets/
    ├── README.md               # Placeholder notice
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
[`docs/PHASE_2_REPORT.md`](../docs/PHASE_2_REPORT.md) and [`docs/PHASE_3_REPORT.md`](../docs/PHASE_3_REPORT.md). No per-tile nodes are used for rendering.

## Autoload deviation

Phase 3 registers `SettingsStore`, `ContentDB`, `GameEvents`, and `SaveService` (in that order).
The final five-autoload contract keeps `App` for Phase 4+; see `docs/ARCHITECTURE.md` §5.

## Scope limits (not bugs to assume are implemented)

- No `App` autoload or `WorldRuntime` scene integration (`test_map.tscn` remains the main scene);
  `ChunkRenderer` maps only the 4 Phase 2 tiles (`grass`/`dirt`/`stone`/`wood`).
- No ores, structures, skyreach islets, trees/decor, or liquid flow simulation (Phase 5).
- No background worker-thread saves or autosave/pause hooks (`SaveService` runs synchronously).
- No inventory/hotbar container (`InteractionService.collected_items` is temporary), crafting,
  combat, enemies, NPCs, or farming.
- No one-way platforms, drop-through, swimming/liquid simulation, dash, controller/touch input,
  cursor/stick aiming, rebinding, or UI screens; input covers default keyboard/mouse actions only.
- `TileDef`/`ItemDef` are partial schema subsets (see `docs/PHASE_3_REPORT.md`); content is partial data.
- Placeholder tileset is not final art; see `game/assets/README.md` and `docs/ASSET_LICENSES.md`.
