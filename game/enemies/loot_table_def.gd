class_name LootTableDef
extends Resource
## Seeded loot table definition (docs/DATA_SCHEMAS.md §2.7).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var rolls_min: int = -1
@export var rolls_max: int = -1
@export var entries: Array[Dictionary] = []
@export var guaranteed: Array[Dictionary] = []
@export var empty_weight: int = 0


func roll_loot(rng_seed: int) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for g: Dictionary in guaranteed:
		var item_id := StringName(str(g.get("item_id", "")))
		if item_id.is_empty():
			continue
		var min_c := maxi(1, int(g.get("min_count", 1)))
		var max_c := maxi(min_c, int(g.get("max_count", min_c)))
		var count := min_c
		if max_c > min_c:
			var u := StableHash.unit(rng_seed, results.size(), 91)
			count = mini(max_c, min_c + int(floor(u * float(max_c - min_c + 1))))
		results.append({"item_id": item_id, "count": count})
	if rolls_max <= 0 or entries.is_empty():
		return results
	var r_min := maxi(0, rolls_min)
	var r_max := maxi(r_min, rolls_max)
	var roll_count := r_min
	if r_max > r_min:
		var ru := StableHash.unit(rng_seed, 17, 33)
		roll_count = mini(r_max, r_min + int(floor(ru * float(r_max - r_min + 1))))
	var total_weight := float(maxi(0, empty_weight))
	for e: Dictionary in entries:
		total_weight += maxf(0.0, float(e.get("weight", 0.0)))
	if total_weight <= 0.0:
		return results
	for roll_idx in roll_count:
		var pick := StableHash.unit(rng_seed, roll_idx, 505) * total_weight
		if pick < float(maxi(0, empty_weight)):
			continue
		var cursor := float(maxi(0, empty_weight))
		var last_valid: Dictionary = {}
		var picked := false
		for entry_idx in entries.size():
			var e: Dictionary = entries[entry_idx]
			var w := maxf(0.0, float(e.get("weight", 0.0)))
			if w > 0.0:
				last_valid = e
			cursor += w
			if pick <= cursor:
				_append_entry_roll(results, e, rng_seed, roll_idx, entry_idx)
				picked = true
				break
		if not picked and not last_valid.is_empty():
			_append_entry_roll(results, last_valid, rng_seed, roll_idx, entries.size() - 1)
	return results


static func _append_entry_roll(
	results: Array[Dictionary],
	e: Dictionary,
	rng_seed: int,
	roll_idx: int,
	entry_idx: int
) -> void:
	var chance := float(e.get("chance", 1.0))
	if chance < 1.0 and StableHash.unit(rng_seed, roll_idx, entry_idx + 700) >= chance:
		return
	var item_id := StringName(str(e.get("item_id", "")))
	if item_id.is_empty():
		return
	var min_c := maxi(1, int(e.get("min_count", 1)))
	var max_c := maxi(min_c, int(e.get("max_count", min_c)))
	var count := min_c
	if max_c > min_c:
		var cu := StableHash.unit(rng_seed, roll_idx, entry_idx + 900)
		count = mini(max_c, min_c + int(floor(cu * float(max_c - min_c + 1))))
	results.append({"item_id": item_id, "count": count})
