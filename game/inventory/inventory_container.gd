class_name InventoryContainer
extends RefCounted
## UI-independent item container for player inventory (40 slots: 0..9 hotbar,
## 10..39 backpack) and chests (20 slots) (ARCHITECTURE.md §6, GDD §4.3).

signal changed

const PLAYER_SLOTS := 40
const HOTBAR_SLOTS := 10
const CHEST_SLOTS := 20
const DEFAULT_MAX_STACK := 200

var slot_count: int = PLAYER_SLOTS
var slots: Array = []


func _init(p_slot_count: int = PLAYER_SLOTS) -> void:
	slot_count = maxi(1, p_slot_count)
	slots.resize(slot_count)
	slots.fill(null)


func get_slot(index: int) -> Variant:
	if index < 0 or index >= slot_count:
		return null
	var entry: Variant = slots[index]
	if typeof(entry) != TYPE_DICTIONARY:
		return null
	return (entry as Dictionary).duplicate()


func total_count() -> int:
	var total := 0
	for entry: Variant in slots:
		if typeof(entry) == TYPE_DICTIONARY:
			total += int((entry as Dictionary).get("count", 0))
	return total


func count_item(item_id: StringName) -> int:
	var total := 0
	for entry: Variant in slots:
		if typeof(entry) == TYPE_DICTIONARY:
			var stack: Dictionary = entry
			if StringName(stack["id"]) == item_id:
				total += int(stack["count"])
	return total


## Returns how much of `count` could NOT fit (0 means all fit). Does not mutate.
func can_add(item_id: StringName, count: int, item_defs: Dictionary = {}) -> int:
	if item_id.is_empty() or count <= 0:
		return maxi(0, count)
	var max_stack := _max_stack_for(item_id, item_defs)
	var remaining := count
	for entry: Variant in slots:
		if typeof(entry) == TYPE_DICTIONARY:
			var stack: Dictionary = entry
			if StringName(stack["id"]) == item_id:
				var space := maxi(0, max_stack - int(stack["count"]))
				var take := mini(space, remaining)
				remaining -= take
				if remaining == 0:
					return 0
	for entry: Variant in slots:
		if entry == null:
			var take := mini(max_stack, remaining)
			remaining -= take
			if remaining == 0:
				return 0
	return remaining


## Adds up to `count` items and returns the leftover count that did not fit.
func add_item(item_id: StringName, count: int, item_defs: Dictionary = {}) -> int:
	if item_id.is_empty() or count <= 0:
		return maxi(0, count)
	var max_stack := _max_stack_for(item_id, item_defs)
	var remaining := count
	var mutated := false
	for i in slot_count:
		if typeof(slots[i]) == TYPE_DICTIONARY:
			var stack: Dictionary = slots[i]
			if StringName(stack["id"]) == item_id:
				var current := int(stack["count"])
				var space := maxi(0, max_stack - current)
				if space > 0:
					var add_now := mini(space, remaining)
					stack["count"] = current + add_now
					remaining -= add_now
					mutated = true
					if remaining == 0:
						break
	if remaining > 0:
		for i in slot_count:
			if slots[i] == null:
				var add_now := mini(max_stack, remaining)
				slots[i] = {"id": item_id, "count": add_now}
				remaining -= add_now
				mutated = true
				if remaining == 0:
					break
	if mutated:
		changed.emit()
	return remaining


## Atomically removes `count` of `item_id`. Returns false with no change if insufficient.
func remove_item(item_id: StringName, count: int) -> bool:
	if count <= 0:
		return count == 0
	if count_item(item_id) < count:
		return false
	var remaining := count
	for i in range(slot_count - 1, -1, -1):
		if typeof(slots[i]) == TYPE_DICTIONARY:
			var stack: Dictionary = slots[i]
			if StringName(stack["id"]) == item_id:
				var current := int(stack["count"])
				if current <= remaining:
					remaining -= current
					slots[i] = null
				else:
					stack["count"] = current - remaining
					remaining = 0
				if remaining == 0:
					break
	changed.emit()
	return true


func move_slot(from_index: int, to_index: int, item_defs: Dictionary = {}) -> bool:
	if from_index < 0 or from_index >= slot_count or to_index < 0 or to_index >= slot_count:
		return false
	if from_index == to_index:
		return false
	var src: Variant = slots[from_index]
	if typeof(src) != TYPE_DICTIONARY:
		return false
	var src_dict: Dictionary = src
	var dst: Variant = slots[to_index]
	if dst == null:
		slots[to_index] = src_dict
		slots[from_index] = null
		changed.emit()
		return true
	var dst_dict: Dictionary = dst
	var src_id := StringName(src_dict["id"])
	var dst_id := StringName(dst_dict["id"])
	var max_stack := _max_stack_for(src_id, item_defs)
	if src_id == dst_id and int(dst_dict["count"]) < max_stack:
		var space := max_stack - int(dst_dict["count"])
		var move_qty := mini(space, int(src_dict["count"]))
		dst_dict["count"] = int(dst_dict["count"]) + move_qty
		var left := int(src_dict["count"]) - move_qty
		slots[from_index] = null if left <= 0 else {"id": src_id, "count": left}
		changed.emit()
		return true
	slots[to_index] = src_dict
	slots[from_index] = dst_dict
	changed.emit()
	return true


func split_stack(index: int, split_count: int, target_index: int = -1) -> bool:
	if index < 0 or index >= slot_count or split_count <= 0:
		return false
	var src: Variant = slots[index]
	if typeof(src) != TYPE_DICTIONARY:
		return false
	var src_dict: Dictionary = src
	var current := int(src_dict["count"])
	if split_count >= current:
		return false
	var dst_idx := target_index
	if dst_idx < 0:
		for i in slot_count:
			if slots[i] == null:
				dst_idx = i
				break
	if dst_idx < 0 or dst_idx >= slot_count or dst_idx == index or slots[dst_idx] != null:
		return false
	src_dict["count"] = current - split_count
	slots[dst_idx] = {"id": StringName(src_dict["id"]), "count": split_count}
	changed.emit()
	return true


## Shift/quick-move inside the player inventory (hotbar <-> backpack) or to another container.
func quick_move(index: int, target: InventoryContainer = null, item_defs: Dictionary = {}) -> bool:
	if index < 0 or index >= slot_count:
		return false
	var src: Variant = slots[index]
	if typeof(src) != TYPE_DICTIONARY:
		return false
	var src_dict: Dictionary = src
	var item_id := StringName(src_dict["id"])
	var count := int(src_dict["count"])
	if target != null and target != self:
		var remainder := target.add_item(item_id, count, item_defs)
		if remainder == count:
			return false
		if remainder == 0:
			slots[index] = null
		else:
			src_dict["count"] = remainder
		changed.emit()
		return true
	if slot_count != PLAYER_SLOTS:
		return false
	var range_start := HOTBAR_SLOTS if index < HOTBAR_SLOTS else 0
	var range_end := slot_count if index < HOTBAR_SLOTS else HOTBAR_SLOTS
	var max_stack := _max_stack_for(item_id, item_defs)
	var remaining := count
	for i in range(range_start, range_end):
		if typeof(slots[i]) == TYPE_DICTIONARY:
			var dst: Dictionary = slots[i]
			if StringName(dst["id"]) == item_id:
				var space := maxi(0, max_stack - int(dst["count"]))
				if space > 0:
					var take := mini(space, remaining)
					dst["count"] = int(dst["count"]) + take
					remaining -= take
					if remaining == 0:
						break
	if remaining > 0:
		for i in range(range_start, range_end):
			if slots[i] == null:
				var take := mini(max_stack, remaining)
				slots[i] = {"id": item_id, "count": take}
				remaining -= take
				if remaining == 0:
					break
	if remaining == count:
		return false
	if remaining == 0:
		slots[index] = null
	else:
		src_dict["count"] = remaining
	changed.emit()
	return true


## Drops `count` items (or entire stack if count < 0) and returns {id, count} or empty.
func drop_slot(index: int, count: int = -1) -> Dictionary:
	if index < 0 or index >= slot_count:
		return {}
	var src: Variant = slots[index]
	if typeof(src) != TYPE_DICTIONARY:
		return {}
	var src_dict: Dictionary = src
	var current := int(src_dict["count"])
	var drop_qty := current if count < 0 else mini(current, count)
	if drop_qty <= 0:
		return {}
	var item_id := StringName(src_dict["id"])
	var left := current - drop_qty
	slots[index] = null if left <= 0 else {"id": item_id, "count": left}
	changed.emit()
	return {"id": item_id, "count": drop_qty}


func set_slot_direct(index: int, item_id: StringName, count: int, item_defs: Dictionary = {}) -> bool:
	if index < 0 or index >= slot_count:
		return false
	if item_id.is_empty() or count <= 0:
		slots[index] = null
		changed.emit()
		return true
	var max_stack := _max_stack_for(item_id, item_defs)
	if count > max_stack:
		return false
	slots[index] = {"id": item_id, "count": count}
	changed.emit()
	return true


func to_save_data() -> Array:
	var out: Array = []
	out.resize(slot_count)
	for i in slot_count:
		var entry: Variant = slots[i]
		if typeof(entry) == TYPE_DICTIONARY:
			var stack: Dictionary = entry
			out[i] = {"id": String(stack["id"]), "count": int(stack["count"])}
		else:
			out[i] = null
	return out


func from_save_data(raw: Array, item_defs: Dictionary = {}) -> bool:
	if raw.size() != slot_count:
		return false
	var next_slots: Array = []
	next_slots.resize(slot_count)
	next_slots.fill(null)
	for i in slot_count:
		var entry: Variant = raw[i]
		if entry == null:
			continue
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		var stack: Dictionary = entry
		var item_id := StringName(str(stack.get("id", "")))
		var count := int(stack.get("count", 0))
		if item_id.is_empty() or count < 1:
			return false
		if not item_defs.is_empty() and not item_defs.has(item_id):
			return false
		if count > _max_stack_for(item_id, item_defs):
			return false
		next_slots[i] = {"id": item_id, "count": count}
	slots = next_slots
	changed.emit()
	return true


static func _max_stack_for(item_id: StringName, item_defs: Dictionary) -> int:
	var def: Variant = item_defs.get(item_id)
	if def is ItemDef and (def as ItemDef).max_stack > 0:
		return (def as ItemDef).max_stack
	return DEFAULT_MAX_STACK
