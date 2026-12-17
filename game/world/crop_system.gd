class_name CropSystem
extends RefCounted
## Pure farming system: hand-till soil, plant seeds, advance days_grown once at dawn,
## derive 3 visual stages without watering, and harvest yields (GDD §8, DATA_SCHEMAS §2.10, AC-13).

var planted: Dictionary = {}  # Vector2i -> {crop_id: StringName, days_grown: int}
var rng_seed: int = 1


func setup(p_rng_seed: int = 1) -> void:
	rng_seed = p_rng_seed
	planted.clear()


func till_tile(world: WorldState, pos: Vector2i, tile_defs: Dictionary) -> Dictionary:
	if world == null or not world.is_loaded(pos):
		return {"ok": false, "error": "not_loaded"}
	var tid := world.get_tile(pos)
	var def := tile_defs.get(tid) as TileDef
	if def == null or not def.tags.has("tillable"):
		return {"ok": false, "error": "not_tillable"}
	if not tile_defs.has(&"tile.farmland"):
		return {"ok": false, "error": "missing_farmland_def"}
	var edit := world.set_tile(pos, &"tile.farmland")
	return {"ok": edit.ok, "error": edit.error}


func plant_seed(
	world: WorldState,
	pos: Vector2i,
	seed_item_id: StringName,
	inventory: InventoryContainer,
	item_defs: Dictionary,
	crop_defs: Dictionary
) -> Dictionary:
	if world == null or not world.is_loaded(pos):
		return {"ok": false, "error": "not_loaded"}
	if inventory == null:
		return {"ok": false, "error": "inventory_required"}
	if planted.has(pos):
		return {"ok": false, "error": "already_planted"}
	var sdef := item_defs.get(seed_item_id) as ItemDef
	if sdef == null or sdef.category != "seed":
		return {"ok": false, "error": "not_a_seed"}
	var crop_id := StringName(str(sdef.seed_data.get("crop_id", "")))
	var cdef := crop_defs.get(crop_id) as CropDef
	if cdef == null:
		return {"ok": false, "error": "unknown_crop"}
	if world.get_tile(pos) != cdef.plant_tile_id:
		return {"ok": false, "error": "invalid_soil"}
	if not inventory.remove_item(seed_item_id, 1):
		return {"ok": false, "error": "missing_seed"}
	planted[pos] = {"crop_id": crop_id, "days_grown": 0}
	return {"ok": true, "crop_id": crop_id}


func advance_dawn(crop_defs: Dictionary) -> void:
	for pos: Vector2i in planted:
		var entry: Dictionary = planted[pos]
		var cdef := crop_defs.get(StringName(entry["crop_id"])) as CropDef
		if cdef == null:
			continue
		entry["days_grown"] = mini(cdef.days_to_mature, int(entry["days_grown"]) + 1)


func get_stage(pos: Vector2i, crop_defs: Dictionary) -> int:
	if not planted.has(pos):
		return -1
	var entry: Dictionary = planted[pos]
	var cdef := crop_defs.get(StringName(entry["crop_id"])) as CropDef
	if cdef == null:
		return 0
	return cdef.derived_stage(int(entry["days_grown"]))


func harvest(
	pos: Vector2i,
	inventory: InventoryContainer,
	crop_defs: Dictionary,
	item_defs: Dictionary = {}
) -> Dictionary:
	if inventory == null:
		return {"ok": false, "error": "inventory_required"}
	if not planted.has(pos):
		return {"ok": false, "error": "no_crop"}
	var entry: Dictionary = planted[pos]
	var cdef := crop_defs.get(StringName(entry["crop_id"])) as CropDef
	if cdef == null:
		return {"ok": false, "error": "unknown_crop"}
	if not cdef.is_mature(int(entry["days_grown"])):
		return {"ok": false, "error": "not_mature"}
	var produce_count := cdef.harvest_min
	if cdef.harvest_max > cdef.harvest_min:
		var u := StableHash.unit(rng_seed, pos.x, pos.y, int(entry["days_grown"]))
		produce_count = mini(
			cdef.harvest_max,
			cdef.harvest_min + int(floor(u * float(cdef.harvest_max - cdef.harvest_min + 1)))
		)
	var bonus_seeds := 0
	if cdef.bonus_seed_chance > 0.0:
		var su := StableHash.unit(rng_seed, pos.x + 17, pos.y + 31, int(entry["days_grown"]))
		if su < cdef.bonus_seed_chance:
			bonus_seeds = 1
	# Check produce and bonus seed together so a final free slot cannot silently drop the seed.
	var probe := InventoryContainer.new(inventory.slot_count)
	probe.slots = inventory.slots.duplicate(true)
	if probe.add_item(cdef.produce_item_id, produce_count, item_defs) > 0:
		return {"ok": false, "error": "inventory_full"}
	if bonus_seeds > 0 and probe.add_item(cdef.seed_item_id, bonus_seeds, item_defs) > 0:
		return {"ok": false, "error": "inventory_full"}
	inventory.add_item(cdef.produce_item_id, produce_count, item_defs)
	if bonus_seeds > 0:
		inventory.add_item(cdef.seed_item_id, bonus_seeds, item_defs)
	planted.erase(pos)
	return {
		"ok": true,
		"produce_id": cdef.produce_item_id,
		"produce_count": produce_count,
		"seed_id": cdef.seed_item_id,
		"bonus_seeds": bonus_seeds,
	}


func to_save_data() -> Array:
	var keys: Array[Vector2i] = []
	for pos: Vector2i in planted:
		keys.append(pos)
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)
	var out: Array = []
	for pos: Vector2i in keys:
		var entry: Dictionary = planted[pos]
		out.append({
			"x": pos.x,
			"y": pos.y,
			"crop_id": String(entry["crop_id"]),
			"days_grown": int(entry["days_grown"]),
		})
	return out


func from_save_data(raw: Array, crop_defs: Dictionary = {}) -> void:
	planted.clear()
	for entry: Variant in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		var pos := Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))
		var cid := StringName(str(d.get("crop_id", "")))
		if cid.is_empty():
			continue
		var days_grown := maxi(0, int(d.get("days_grown", 0)))
		if not crop_defs.is_empty():
			var cdef := crop_defs.get(cid) as CropDef
			if cdef == null:
				continue
			days_grown = mini(days_grown, cdef.days_to_mature)
		planted[pos] = {"crop_id": cid, "days_grown": days_grown}
