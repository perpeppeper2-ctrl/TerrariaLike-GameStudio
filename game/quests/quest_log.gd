class_name QuestLog
extends RefCounted
## Quest tracking for 5-chapter main chain, 6 NPC side quests, and daily rotating
## notice-board tasks (docs/GDD.md §9, DATA_SCHEMAS §2.9, AC-16).

signal quest_accepted(quest_id: StringName)
signal quest_progressed(quest_id: StringName, objective_index: int)
signal quest_completed(quest_id: StringName)
signal quest_turned_in(quest_id: StringName)
signal notice_rotated(quest_id: StringName, day: int)

var states: Dictionary = {}  # quest_id -> "hidden"|"available"|"active"|"complete"|"turned_in"
var progress: Dictionary = {}  # quest_id -> Array[int]
var active_notice_id: StringName = &""
var active_notice_day: int = 0


func setup(quest_defs: Dictionary, world_seed: String, day: int = 1) -> void:
	states.clear()
	progress.clear()
	active_notice_id = &""
	active_notice_day = 0
	for qid: StringName in quest_defs:
		var qdef := quest_defs[qid] as QuestDef
		if qdef == null:
			continue
		var counts: Array[int] = []
		counts.resize(qdef.objectives.size())
		counts.fill(0)
		progress[qid] = counts
		states[qid] = "available" \
			if qdef.prerequisites.is_empty() and qdef.kind != "notice" and qdef.available_from == "auto" \
			else "hidden"
	rotate_notice_board(quest_defs, world_seed, day)


func get_state(quest_id: StringName) -> String:
	return str(states.get(quest_id, "hidden"))


func refresh_availability(
	quest_defs: Dictionary,
	progression_flags: Dictionary = {},
	npc_id: StringName = &""
) -> void:
	for qid: StringName in quest_defs:
		var qdef := quest_defs[qid] as QuestDef
		if qdef == null or qdef.kind == "notice":
			continue
		if get_state(qid) != "hidden":
			continue
		if qdef.available_from == "npc":
			if npc_id.is_empty() or qdef.turn_in_npc_id != npc_id:
				continue
		elif qdef.available_from != "auto":
			continue
		var ready := true
		for prereq: StringName in qdef.prerequisites:
			var pstr := String(prereq)
			if pstr.begins_with("flag."):
				if not bool(progression_flags.get(prereq, false)):
					ready = false
					break
			elif get_state(prereq) != "turned_in":
				ready = false
				break
		if ready:
			states[qid] = "available"


func accept_quest(
	quest_id: StringName,
	quest_defs: Dictionary,
	progression_flags: Dictionary = {},
	npc_id: StringName = &"",
	is_creative: bool = false
) -> bool:
	if is_creative:
		return false
	var qdef := quest_defs.get(quest_id) as QuestDef
	if qdef == null:
		return false
	if qdef.available_from == "npc" and (npc_id.is_empty() or qdef.turn_in_npc_id != npc_id):
		return false
	refresh_availability(quest_defs, progression_flags, npc_id)
	if get_state(quest_id) != "available":
		return false
	states[quest_id] = "active"
	quest_accepted.emit(quest_id)
	return true


func record_event(
	event_type: String,
	target_id: StringName,
	amount: int,
	quest_defs: Dictionary,
	is_creative: bool = false
) -> void:
	if is_creative or amount <= 0:
		return
	for qid: StringName in states:
		if states[qid] != "active":
			continue
		var qdef := quest_defs.get(qid) as QuestDef
		if qdef == null:
			continue
		var counts: Array = progress[qid]
		var changed := false
		for i in qdef.objectives.size():
			var obj: Dictionary = qdef.objectives[i]
			if str(obj.get("type", "")) == event_type and StringName(str(obj.get("target_id", ""))) == target_id:
				var need := int(obj.get("count", 1))
				if int(counts[i]) < need:
					counts[i] = mini(need, int(counts[i]) + amount)
					changed = true
					quest_progressed.emit(qid, i)
		if changed and _all_objectives_complete(qdef, counts):
			states[qid] = "complete"
			quest_completed.emit(qid)


func turn_in(
	quest_id: StringName,
	quest_defs: Dictionary,
	inventory: InventoryContainer,
	progression: PlayerProgression,
	item_defs: Dictionary = {},
	is_creative: bool = false,
	npc_id: StringName = &""
) -> Dictionary:
	if is_creative:
		return {"ok": false, "error": "creative_mode_no_quest_credit"}
	if get_state(quest_id) != "complete":
		return {"ok": false, "error": "not_complete"}
	var qdef := quest_defs.get(quest_id) as QuestDef
	if qdef == null:
		return {"ok": false, "error": "unknown_quest"}
	if not qdef.turn_in_npc_id.is_empty() and npc_id != qdef.turn_in_npc_id:
		return {"ok": false, "error": "wrong_npc"}
	if inventory != null:
		var probe := InventoryContainer.new(inventory.slot_count)
		probe.slots = inventory.slots.duplicate(true)
		for rew: Dictionary in qdef.rewards:
			if str(rew.get("type", "")) == "item":
				var iid := StringName(str(rew.get("item_id", "")))
				var cnt := int(rew.get("count", 1))
				if probe.add_item(iid, cnt, item_defs) > 0:
					return {"ok": false, "error": "inventory_full"}
	for rew: Dictionary in qdef.rewards:
		match str(rew.get("type", "")):
			"item":
				if inventory != null:
					inventory.add_item(StringName(str(rew["item_id"])), int(rew.get("count", 1)), item_defs)
			"lumen":
				if progression != null:
					progression.lumen += int(rew.get("amount", 0))
			"xp":
				if progression != null:
					progression.add_xp(int(rew.get("amount", 0)), is_creative)
	states[quest_id] = "turned_in"
	quest_turned_in.emit(quest_id)
	refresh_availability(quest_defs, {} if progression == null else progression.progression_flags)
	return {"ok": true}


func rotate_notice_board(quest_defs: Dictionary, world_seed: String, day: int) -> StringName:
	if day < 1:
		return &""
	if day <= active_notice_day and not active_notice_id.is_empty() and states.has(active_notice_id):
		return active_notice_id
	var notices: Array[StringName] = []
	for qid: StringName in quest_defs:
		var qdef := quest_defs[qid] as QuestDef
		if qdef != null and qdef.kind == "notice" and qdef.repeatable:
			notices.append(qid)
	notices.sort()
	if notices.is_empty():
		active_notice_id = &""
		active_notice_day = day
		return &""
	# Only one board task may be offered per day. Abandoned/active notices reset; turned-in history is kept.
	for qid: StringName in notices:
		var st := str(states.get(qid, "hidden"))
		if st == "available" or st == "active" or st == "complete":
			states[qid] = "hidden"
	var seed_val := StableHash.derive_seed(world_seed, "notice", 1)
	var idx := int(floor(StableHash.unit(seed_val, day, 313) * float(notices.size())))
	idx = clampi(idx, 0, notices.size() - 1)
	active_notice_id = notices[idx]
	active_notice_day = day
	var qdef := quest_defs[active_notice_id] as QuestDef
	var counts: Array[int] = []
	counts.resize(qdef.objectives.size())
	counts.fill(0)
	progress[active_notice_id] = counts
	states[active_notice_id] = "available"
	notice_rotated.emit(active_notice_id, day)
	return active_notice_id


static func _all_objectives_complete(qdef: QuestDef, counts: Array) -> bool:
	for i in qdef.objectives.size():
		var need := int(qdef.objectives[i].get("count", 1))
		if int(counts[i]) < need:
			return false
	return true
