class_name SpawnDirector
extends RefCounted
## Ambient enemy spawn cap, safe-zone, boss-fight pause, and despawn rules
## (docs/WORLD_DESIGN.md §7, docs/ARCHITECTURE.md §6, AC-09).

const CAP_SURFACE_DAY := 8
const CAP_SURFACE_NIGHT := 14
const CAP_UNDERGROUND := 12
const CAP_HOLLOW_DEEP := 18
const BOSS_ADD_CAP := 6

const MIN_PLAYER_DIST_TILES := 12.0
const DESPAWN_DIST_TILES := 48.0
const OFFSCREEN_DESPAWN_SEC := 10.0
const HOUSE_SAFE_RADIUS_TILES := 12.0
const WORLD_SPAWN_GRACE_SEC := 20.0
const WORLD_SPAWN_SAFE_RADIUS_TILES := 16.0


static func cap_for(depth_band: String, is_night: bool, boss_active: bool) -> int:
	if boss_active:
		return 0  # regular ambient spawns pause; BossRuntime caps adds at 6
	match depth_band:
		"hollow":
			return CAP_HOLLOW_DEEP
		"shallow", "deep":
			return CAP_UNDERGROUND
		_:
			return CAP_SURFACE_NIGHT if is_night else CAP_SURFACE_DAY


static func can_spawn_at(
	pos_tiles: Vector2,
	player_pos_tiles: Vector2,
	house_doors: Array[Vector2i],
	world_spawn_tile: Vector2i,
	world_age_sec: float,
	is_creative: bool,
	world: WorldState = null
) -> Dictionary:
	if is_creative:
		return {"ok": false, "reason": "creative_mode"}
	if pos_tiles.distance_to(player_pos_tiles) < MIN_PLAYER_DIST_TILES:
		return {"ok": false, "reason": "too_close_to_player"}
	if world_age_sec < WORLD_SPAWN_GRACE_SEC \
		and pos_tiles.distance_to(Vector2(world_spawn_tile)) < WORLD_SPAWN_SAFE_RADIUS_TILES:
		return {"ok": false, "reason": "spawn_grace_zone"}
	for door: Vector2i in house_doors:
		if pos_tiles.distance_to(Vector2(door)) < HOUSE_SAFE_RADIUS_TILES:
			return {"ok": false, "reason": "near_npc_house"}
	if world != null:
		var tpos := Vector2i(floori(pos_tiles.x), floori(pos_tiles.y))
		if not world.is_loaded(tpos):
			return {"ok": false, "reason": "blocked_or_unloaded"}
		if world.get_tile(tpos) != ChunkData.AIR \
				or world.get_liquid(tpos) != ChunkData.NO_LIQUID:
			return {"ok": false, "reason": "blocked_or_unloaded"}
		var below := tpos + Vector2i(0, 1)
		if not world.is_loaded(below) or not world.is_solid(below):
			return {"ok": false, "reason": "no_solid_ground"}
	return {"ok": true, "reason": ""}


static func pick_enemy_for(
	biome_def: BiomeDef,
	depth_band: String,
	is_night: bool,
	active_counts: Dictionary,
	enemy_defs: Dictionary,
	rng_seed: int,
	roll_index: int
) -> StringName:
	if biome_def == null or biome_def.enemy_spawn_entries.is_empty():
		return &""
	var time_tag := "night" if is_night else "day"
	var band_rank := _band_rank(depth_band)
	var eligible: Array[Dictionary] = []
	var total_w := 0.0
	for entry: Dictionary in biome_def.enemy_spawn_entries:
		var eid := StringName(str(entry.get("enemy_id", "")))
		var edef := enemy_defs.get(eid) as EnemyDef
		if edef == null:
			continue
		if int(active_counts.get(eid, 0)) >= edef.max_alive:
			continue
		var t_req := str(entry.get("time", "any"))
		if t_req != "any" and t_req != time_tag:
			continue
		var min_r := _band_rank(str(entry.get("min_depth_band", "sky")))
		var max_r := _band_rank(str(entry.get("max_depth_band", "hollow")))
		if band_rank < min_r or band_rank > max_r:
			continue
		var w := float(entry.get("weight", 1.0))
		if w > 0.0:
			eligible.append({"id": eid, "weight": w})
			total_w += w
	if eligible.is_empty() or total_w <= 0.0:
		return &""
	var pick := StableHash.unit(rng_seed, roll_index, eligible.size()) * total_w
	var cursor := 0.0
	for item: Dictionary in eligible:
		cursor += float(item["weight"])
		if pick <= cursor:
			return StringName(item["id"])
	return StringName(eligible[eligible.size() - 1]["id"])


static func should_despawn(
	enemy_pos_tiles: Vector2,
	player_pos_tiles: Vector2,
	offscreen_sec: float
) -> bool:
	if enemy_pos_tiles.distance_to(player_pos_tiles) > DESPAWN_DIST_TILES:
		return true
	return offscreen_sec >= OFFSCREEN_DESPAWN_SEC


static func _band_rank(band: String) -> int:
	match band:
		"sky":
			return 0
		"surface":
			return 1
		"shallow":
			return 2
		"deep":
			return 3
		"hollow":
			return 4
		_:
			return 1
