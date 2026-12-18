class_name EquipmentState
extends RefCounted
## Player equipment slots: head, body, legs, accessory_1, accessory_2 (GDD §4.3, DATA_SCHEMAS §2.2).

signal changed

const SLOT_ORDER: Array[String] = ["head", "body", "legs", "accessory_1", "accessory_2"]

var slots: Dictionary = {
	"head": &"",
	"body": &"",
	"legs": &"",
	"accessory_1": &"",
	"accessory_2": &"",
}


func get_equipped(slot_name: String) -> StringName:
	return StringName(slots.get(slot_name, &""))


func can_equip(item_def: ItemDef, slot_name: String) -> bool:
	if item_def == null or not (slot_name in SLOT_ORDER):
		return false
	if item_def.category == "armor":
		return String(item_def.armor_data.get("equip_slot", "")) == slot_name
	if item_def.category == "accessory":
		return slot_name == "accessory_1" or slot_name == "accessory_2"
	return false


func equip_from_inventory(
	inventory: InventoryContainer,
	inv_index: int,
	slot_name: String,
	item_defs: Dictionary
) -> bool:
	if inventory == null or not (slot_name in SLOT_ORDER):
		return false
	var stack: Variant = inventory.get_slot(inv_index)
	if typeof(stack) != TYPE_DICTIONARY:
		return false
	var item_id := StringName((stack as Dictionary)["id"])
	var def := item_defs.get(item_id) as ItemDef
	if not can_equip(def, slot_name):
		return false
	if int((stack as Dictionary)["count"]) != 1:
		return false
	var previous := get_equipped(slot_name)
	if not inventory.set_slot_direct(inv_index, previous, 1 if not previous.is_empty() else 0, item_defs):
		return false
	slots[slot_name] = item_id
	changed.emit()
	return true


func unequip_error(
	slot_name: String,
	inventory: InventoryContainer,
	item_defs: Dictionary = {}
) -> String:
	if inventory == null:
		return "missing_inventory"
	if not (slot_name in SLOT_ORDER):
		return "unknown_slot"
	var current := get_equipped(slot_name)
	if current.is_empty():
		return "empty_slot"
	if inventory.can_add(current, 1, item_defs) != 0:
		return "inventory_full"
	return ""


func unequip_to_inventory(
	slot_name: String,
	inventory: InventoryContainer,
	item_defs: Dictionary = {}
) -> bool:
	var err := unequip_error(slot_name, inventory, item_defs)
	if not err.is_empty():
		return false
	var current := get_equipped(slot_name)
	inventory.add_item(current, 1, item_defs)
	slots[slot_name] = &""
	changed.emit()
	return true


func aggregate_stats(item_defs: Dictionary) -> Dictionary:
	var defense := 0
	var cold_immune := false
	var heat_immune := false
	var knockback_resist := 0.0
	var health_regen := 0.0
	var move_speed_pct := 0.0
	for slot_name: String in SLOT_ORDER:
		var item_id := get_equipped(slot_name)
		if item_id.is_empty():
			continue
		var def := item_defs.get(item_id) as ItemDef
		if def == null:
			continue
		if def.category == "armor":
			defense += maxi(0, int(def.armor_data.get("defense", 0)))
		elif def.category == "accessory":
			var effects: Variant = def.accessory_data.get("effects", def.accessory_data)
			if typeof(effects) == TYPE_DICTIONARY:
				var eff: Dictionary = effects
				cold_immune = cold_immune or bool(eff.get("cold_immune", false))
				heat_immune = heat_immune or bool(eff.get("heat_immune", false))
				knockback_resist += float(eff.get("knockback_resist_pct", 0.0))
				health_regen += maxf(0.0, float(eff.get("health_regen_per_sec", 0.0)))
				move_speed_pct += float(eff.get("move_speed_pct", 0.0))
	return {
		"defense": defense,
		"cold_immune": cold_immune,
		"heat_immune": heat_immune,
		"knockback_resist_pct": clampf(knockback_resist, 0.0, 0.8),
		"health_regen_per_sec": health_regen,
		"move_speed_pct": clampf(move_speed_pct, -0.5, 0.5),
	}


func to_save_data() -> Array:
	var out: Array = []
	for slot_name: String in SLOT_ORDER:
		var item_id := get_equipped(slot_name)
		out.append(null if item_id.is_empty() else String(item_id))
	return out


func from_save_data(raw: Array, item_defs: Dictionary = {}) -> bool:
	if raw.size() != SLOT_ORDER.size():
		return false
	var next: Dictionary = {}
	for i in SLOT_ORDER.size():
		var slot_name := SLOT_ORDER[i]
		var entry: Variant = raw[i]
		if entry == null:
			next[slot_name] = &""
			continue
		if typeof(entry) != TYPE_STRING and typeof(entry) != TYPE_STRING_NAME:
			return false
		var item_id := StringName(String(entry))
		if item_id.is_empty():
			next[slot_name] = &""
			continue
		if not item_defs.is_empty():
			var def := item_defs.get(item_id) as ItemDef
			if not can_equip(def, slot_name):
				return false
		next[slot_name] = item_id
	slots = next
	changed.emit()
	return true
