class_name CraftingService
extends RefCounted
## Atomic crafting service with station proximity and output-fit validation
## (docs/ARCHITECTURE.md §6, docs/DATA_SCHEMAS.md §2.3, AC-07).

signal item_crafted(recipe_id: StringName, count: int)

const STATION_HAND := &"station.hand"
const STATION_RANGE_TILES := 4


static func nearby_stations(
	world: WorldState,
	origin_pos: Vector2i,
	tile_defs: Dictionary,
	radius: int = STATION_RANGE_TILES
) -> Array[StringName]:
	var stations: Array[StringName] = [STATION_HAND]
	if world == null:
		return stations
	var seen: Dictionary = {STATION_HAND: true}
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var pos := origin_pos + Vector2i(dx, dy)
			if not world.is_loaded(pos):
				continue
			var tile_id := world.get_tile(pos)
			if tile_id == ChunkData.AIR:
				continue
			var def := tile_defs.get(tile_id) as TileDef
			if def != null and not def.station_id.is_empty() and not seen.has(def.station_id):
				seen[def.station_id] = true
				stations.append(def.station_id)
	return stations


func check(
	recipe_id: StringName,
	recipes: Dictionary,
	inventory: InventoryContainer,
	station_ids: Array[StringName],
	progression_flags: Dictionary = {},
	item_defs: Dictionary = {}
) -> CraftCheck:
	var recipe := recipes.get(recipe_id) as RecipeDef
	if recipe == null:
		return CraftCheck.new(false, "unknown_recipe")
	if inventory == null:
		return CraftCheck.new(false, "missing_inventory")
	if not recipe.requires_flag.is_empty() and not bool(progression_flags.get(recipe.requires_flag, false)):
		return CraftCheck.new(false, "missing_flag", [String(recipe.requires_flag)])
	if recipe.station_id != STATION_HAND and not (recipe.station_id in station_ids):
		return CraftCheck.new(false, "missing_station", [String(recipe.station_id)])
	var total_needed: Dictionary = {}
	for entry: Dictionary in recipe.inputs:
		var item_id := StringName(str(entry["item_id"]))
		total_needed[item_id] = int(total_needed.get(item_id, 0)) + int(entry["count"])
	var missing_items: Array[String] = []
	for item_id: StringName in total_needed:
		if inventory.count_item(item_id) < int(total_needed[item_id]):
			missing_items.append(String(item_id))
	if not missing_items.is_empty():
		return CraftCheck.new(false, "missing_ingredients", missing_items)
	if not _outputs_fit(recipe, inventory, item_defs):
		return CraftCheck.new(false, "inventory_full")
	return CraftCheck.new(true)


func craft(
	recipe_id: StringName,
	recipes: Dictionary,
	inventory: InventoryContainer,
	station_ids: Array[StringName],
	progression_flags: Dictionary = {},
	item_defs: Dictionary = {}
) -> CraftResult:
	var validation := check(recipe_id, recipes, inventory, station_ids, progression_flags, item_defs)
	if not validation.ok:
		return CraftResult.new(false, validation.error)
	var recipe := recipes[recipe_id] as RecipeDef
	for entry: Dictionary in recipe.inputs:
		var item_id := StringName(str(entry["item_id"]))
		var need := int(entry["count"])
		if not inventory.remove_item(item_id, need):
			return CraftResult.new(false, "missing_ingredients")
	var total_crafted := 0
	var produced: Array[Dictionary] = []
	for out_entry: Dictionary in recipe.outputs:
		var out_id := StringName(str(out_entry["item_id"]))
		var out_count := int(out_entry["count"])
		var remainder := inventory.add_item(out_id, out_count, item_defs)
		if remainder != 0:
			return CraftResult.new(false, "inventory_full")
		total_crafted += out_count
		produced.append({"item_id": out_id, "count": out_count})
	var res := CraftResult.new(true)
	res.recipe_id = recipe_id
	res.outputs = produced
	item_crafted.emit(recipe_id, total_crafted)
	return res


## Simulates input removal + output addition on a scratch container so multi-output
## recipes never leave partial state when inventory is tight.
static func _outputs_fit(
	recipe: RecipeDef,
	inventory: InventoryContainer,
	item_defs: Dictionary
) -> bool:
	var scratch := InventoryContainer.new(inventory.slot_count)
	for i in inventory.slot_count:
		var slot: Variant = inventory.get_slot(i)
		if typeof(slot) == TYPE_DICTIONARY:
			var d: Dictionary = slot
			if not scratch.set_slot_direct(i, StringName(d["id"]), int(d["count"]), item_defs):
				return false
	for entry: Dictionary in recipe.inputs:
		if not scratch.remove_item(StringName(str(entry["item_id"])), int(entry["count"])):
			return false
	for out_entry: Dictionary in recipe.outputs:
		var rem := scratch.add_item(
			StringName(str(out_entry["item_id"])),
			int(out_entry["count"]),
			item_defs
		)
		if rem > 0:
			return false
	return true
