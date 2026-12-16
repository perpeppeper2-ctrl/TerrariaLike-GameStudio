# Save Format and Recovery Specification — 1.0

**Status:** Phase 1 design approved at the Phase 1 gate (2026-12-16) and recorded in ADR-0004. Phase 3 implements the core 4-slot format, `USAC` zstd dirty-chunk codec, staging validation, atomic rotation, 2 backups, recovery, v0→v1 migration, and per-slot synchronous queuing (`game/save_system/*`, tested in `tests/unit/test_chunk_codec.gd` and `tests/unit/test_save_system.gd`). Autosave 300 s timers, worker-thread background encoding, and Android pause hooks remain Phase 6–8 work.

## 1. Goals and scope

- Local, offline saves under `user://saves/`; no account/network required.
- Four independent slots (`slot_1` … `slot_4`), each tagged `survival` or `creative`; modes never share mutable state in one slot.
- Only modified world chunks and mutable state are stored; unmodified chunks regenerate deterministically from seed + generator version.
- No data loss: atomic commits, checksum validation, two rotated backups, safe migration, bounded parsing, and explicit errors.
- Save integrity is independent from gameplay death/penalties (death never deletes or overwrites save data).

## 2. Directory layout

```text
user://saves/
  slot_1/
    main/                  # current complete committed save
      manifest.json
      state.json
      chunks/c_<cx>_<cy>.bin
    backup_1/              # previous complete save (newest backup)
    backup_2/              # older complete save
    staging/               # temporary directory only during a write; never trusted as current
    corrupt_<unix>/        # optional preserved corrupt main moved aside during recovery
  slot_2/ … slot_4/
```

`settings.cfg` lives at `user://settings.cfg`, separate from saves. Cloud sync is not part of 1.0.

## 3. `manifest.json` (written last in staging, versioned)

UTF-8 JSON, max 8 MiB. Required fields:

```json
{
  "format": "ultimate_sandbox_save",
  "save_version": 1,
  "game_version": "0.1.0",
  "generator_version": 1,
  "world_seed": "phase1-alpha",
  "world_size": "standard",
  "world_width": 2048,
  "world_height": 512,
  "mode": "survival",
  "created_at_unix": 0,
  "updated_at_unix": 0,
  "play_time_sec": 0,
  "state": { "file": "state.json", "sha256": "<64 hex>", "size": 0 },
  "dirty_chunks": [
    { "cx": 12, "cy": 5, "file": "chunks/c_12_5.bin", "sha256": "<64 hex>", "size": 0 }
  ]
}
```

- `world_size` is `standard` or `large`; width/height must match the known size table. `mode` is `survival` or `creative`.
- `dirty_chunks` coordinates must be inside world bounds and unique; filenames must match `c_<cx>_<cy>.bin` with integer coordinates.
- Every listed file must exist, match size and SHA-256, and parse within limits. Manifest JSON missing/extra unknown fields: unknown fields are ignored for forward-compatible metadata only if `save_version` is known; critical fields are required.
- Future `save_version` (> supported) is rejected with a clear "newer version" message; never partially loaded.

## 4. `state.json`

UTF-8 JSON, max 16 MiB, schema-versioned inside `save_version`. Sections:

- `player`: position (`x`,`y` floats), velocity zeroed on load, `hp`, `stamina`, `mana`, `level`, `xp`, `discipline`, `skill_points`, `allocated_skills` (`skill_id` → rank), `lumen`, `inventory_slots` (40 entries: null or `{id,count}`), `equipment_slots` (5 entries: null or item ID), `active_statuses`, `respawn_point`, `progression_flags`.
- `world`: `day`, `time_of_day_sec`, `weather` per biome, `boss_defeated` flags, `containers` (`container_id` → 20 slots), `crops` (tile pos, crop ID, `days_grown`; visual stage is derived from crop data, never persisted), `npc_states` (recruited/housed/home/temporary position/schedule), `quests` (`quest_id` → state + objective progress), `notice_board` (current task, day), `discovered_shrines`.
- `statistics`: optional counters (play time already in manifest; kills, crafts, deaths) — never required for correctness.

Rules: positions/slots validated on load; unknown item IDs are a load error (or migrated alias); inventory/equipment counts must be within item `max_stack`; no executable/object data. Regular enemies/projectiles/particles are not persisted; they respawn via spawn rules.

## 5. Dirty chunk binary files

- Only chunks whose content differs from pristine generation (or that have stored container edits) are written. On load, saved chunk files override generation; all other chunks are generated from seed + `generator_version`.
- Each file `.bin` max **64 KiB**, contents:

| Offset | Bytes | Field |
| --- | --- | --- |
| 0 | 4 | Magic ASCII `USAC` |
| 4 | 2 | `format_version` u16 LE (= 1) |
| 6 | 2 | `generator_version` u16 LE |
| 8 | 4 | `chunk_x` i32 LE |
| 12 | 4 | `chunk_y` i32 LE |
| 16 | 4 | `uncompressed_size` u32 LE (≤ 65536) |
| 20 | 32 | `payload_sha256` = SHA-256 of uncompressed payload |
| 52 | rest | zstd-compressed payload |

- Uncompressed payload (all integers little-endian, arrays row-major `index = x + y*32`, 0 ≤ x,y < 32):
  1. `u16 tile_palette_count` (0..255), then for each index `1..count`: `u16 byte_len` (1..64) + UTF-8 stable tile ID. Palette index 0 is reserved for air/none.
  2. `u16 wall_palette_count` (0..255), then for each index `1..count`: `u16 byte_len` (1..64) + UTF-8 stable wall ID. Index 0 = no wall.
  3. `u16 blocks[1024]` palette indices.
  4. `u16 walls[1024]` palette indices.
  5. `u8 liquid_kind[1024]` (0 none, 1 water, 2 lava).
  6. `u8 liquid_level[1024]` (0..8; 0 when kind is 0, > 0 when kind is 1/2).
- Exact payload size = `2 + Σ(2+len(tile_ids)) + 2 + Σ(2+len(wall_ids)) + 1024*2 + 1024*2 + 1024 + 1024`; verify equals `uncompressed_size` before/while decoding. Reject unknown tile/wall IDs, out-of-range palette indices, palette counts >255, invalid liquid kinds/levels, out-of-bounds chunk coordinates, or truncated streams.
- **Writer palette overflow is explicit:** palettes hold at most 255 distinct IDs per layer. If a valid chunk contains >255 distinct tile or wall IDs, the writer fails with structured `SaveError.PALETTE_OVERFLOW` before staging/rotation, leaves the previous `main`/backups untouched, and never truncates or aliases IDs. Read-side palette counts >255 are corrupt input and are rejected. Unit tests cover both directions.
- Writer: encode payload → enforce palette limit → compress with zstd → hash payload → write header+compressed data. Verify by reading back/decompressing during staging validation.

## 6. Atomic commit and crash safety

1. Serialize a consistent snapshot on the main thread (no mutation from worker threads).
2. Write `state.json`, all new `chunks/*.bin`, then `manifest.json` into `slot_<n>/staging/`. Flush/close every file. (Encoding/writing may run on one background worker; only one save at a time per slot.)
3. **Staging validation:** reopen/read `manifest.json`, verify file sizes/hashes, decode every chunk payload (checksum/size/IDs) and parse state JSON structurally. Any failure aborts before touching `main`/backups; staging is discarded.
4. **Commit rotation** (same filesystem, `DirAccess.rename_absolute`):
   - remove old `backup_2` if present;
   - rename `backup_1` → `backup_2`;
   - rename `main` → `backup_1`;
   - rename `staging` → `main`.
   Failure after step 3 still leaves at least `backup_1` (old main) valid. On next load, if `main` is missing but `backup_1` is valid, recovery is offered; a leftover `staging` is never loaded automatically.
5. Save result reported via `SaveResult`/`save_finished`. Save failure never deletes or overwrites the previous `main`/backups.

## 7. Load and recovery

- Loading validates directory structure, manifest, file hashes, state parsing, chunk decoding, and ID references before applying any state. On any failure, nothing is partially applied.
- **Recovery candidates:** `main`, `backup_1`, `backup_2` (newest first). UI shows slot status and offers explicit restore if the selected candidate is not `main` or if `main` is corrupt. Restoring a valid backup copies it to `staging`, validates, commits using section 6 rotation, and moves faulty `main` to `corrupt_<unix>/` (kept until next successful save; never auto-deleted before recovery succeeds). If no candidate is valid, report clearly; do not silently start a new world over the slot.
- Delete slot requires explicit user confirmation; it moves/deletes only that slot directory, never backup directories of other slots.

## 8. Save triggers and concurrency

- Autosave every **300 s** of unpaused gameplay; manual save from pause menu; save on scene exit/quit and on Android `NOTIFICATION_APPLICATION_PAUSED`/background (after pausing simulation).
- One save in flight per slot. Triggers while a save is running set `save_pending`; the latest pending save runs after the current one. UI disables duplicate manual saves while saving.
- Snapshot is deep-copied data; gameplay continues only after snapshot capture; worker encoding/writing uses no scene tree/autoload/state references. Loading is blocked while a save is in flight (wait or cancel pending).
- `Creative` and `Survival` slots use the same format with `mode`; load rejects mode mismatch vs UI flow and never merges player/inventory data across slots.

## 9. Versioning and migrations

- `save_version` increments on any save-format change; `generator_version` increments on any worldgen change that alters pristine output.
- On load: same version → load; older supported version → run sequential migration functions on a staging copy (original `main`/backups untouched) then validate/commit; newer version → refuse with clear message; generator version mismatch without migration → refuse with clear message (cannot safely regenerate unmodified chunks).
- Each migration has a fixture-based test (synthetic older fixture → expected current state). Before 1.0's first release, save compatibility is not promised across pre-release milestones; from 1.0 onward, breaking format changes require migrations. Backup rotation means migration keeps the pre-migration save recoverable.
- Removed/renamed content IDs require migration mapping or explicit load error; never silently drop items.

## 10. Parsing safety and limits

- Never use Godot `bytes_to_var*`/object deserialization on save data. Decode only explicit bounded binary fields and JSON primitives.
- Enforce limits: manifest ≤ 8 MiB, state ≤ 16 MiB, chunk file ≤ 64 KiB, uncompressed chunk payload ≤ 64 KiB, palette counts ≤ 255, string byte lengths 1..64, array lengths fixed (`1024` for chunk layers), integers ranges as defined, zstd output capped.
- JSON parse failure/invalid types/invalid coordinates produce structured errors (`SaveError` with code + path), never crashes or silent defaults.
- No secrets or personal data stored in saves.

## 11. Required tests (Phase 3/7)

- State + chunk encode/decode round-trip equality (blocks, walls, liquids, palettes, order independence).
- Palette bounds: chunk with >255 distinct tile/wall IDs fails write with `PALETTE_OVERFLOW` and preserves the prior save; corrupt palette counts >255 are rejected on read.
- Dirty-only persistence: unmodified chunks regenerate identically; edited chunk persists; revert-to-pristine handling; chunk unload never writes directly to disk.
- Corruption matrix: bad magic/version, wrong checksum (manifest and payload), truncated files, out-of-range indexes/coords, oversized inputs, decompression mismatch, invalid JSON, missing files → clean error, no partial load.
- Backup recovery: corrupt main → restore backup_1/backup_2; missing main after simulated crash → recovery offered; staging never auto-loaded; rotation keeps 2 backups.
- Migration: fixture older version migrates and validates; failed migration leaves original untouched; newer version rejected.
- Concurrency: save trigger during save queues once; load waits/refuses during save; save failure leaves previous save intact.
- Slot isolation + mode tagging; Creative/Survival separation.
- Android background/restore save test on device/emulator in Phase 8.
