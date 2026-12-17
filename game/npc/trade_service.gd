class_name TradeService
extends RefCounted
## Fixed-price NPC shop service: 25% sell floor, unsellable quest/key items,
## daily stock decrement, and atomic buy/sell transactions (GDD §9, DATA_SCHEMAS §2.8, AC-16).


static func sell_price_for(item_def: ItemDef, npc_def: NpcDef = null) -> int:
	if item_def == null or not item_def.sellable or item_def.category == "quest":
		return 0
	if npc_def != null:
		for entry: Dictionary in npc_def.shop_entries:
			if StringName(str(entry.get("item_id", ""))) != item_def.id:
				continue
			if entry.has("sell_price") and entry["sell_price"] != null:
				return maxi(0, int(entry["sell_price"]))
			if entry.has("buy_price"):
				return maxi(0, floori(float(int(entry["buy_price"])) * 0.25))
			break
	return maxi(0, floori(float(maxi(0, item_def.value)) * 0.25))


static func buy_item(
	npc: NpcRuntime,
	item_id: StringName,
	count: int,
	inventory: InventoryContainer,
	progression: PlayerProgression,
	item_defs: Dictionary
) -> Dictionary:
	if npc == null or npc.def == null or inventory == null or progression == null or count <= 0:
		return {"ok": false, "error": "invalid_request"}
	var shop_entry: Dictionary = {}
	for entry: Dictionary in npc.def.shop_entries:
		if StringName(str(entry.get("item_id", ""))) == item_id:
			shop_entry = entry
			break
	if shop_entry.is_empty():
		return {"ok": false, "error": "item_not_sold"}
	var stock := int(npc.shop_stock.get(item_id, 0))
	if stock < count:
		return {"ok": false, "error": "out_of_stock"}
	var unit_price := int(shop_entry.get("buy_price", 0))
	if unit_price <= 0:
		return {"ok": false, "error": "invalid_price"}
	var total_cost := unit_price * count
	if progression.lumen < total_cost:
		return {"ok": false, "error": "insufficient_lumen"}
	if inventory.can_add(item_id, count, item_defs) > 0:
		return {"ok": false, "error": "inventory_full"}
	progression.lumen -= total_cost
	npc.shop_stock[item_id] = stock - count
	inventory.add_item(item_id, count, item_defs)
	return {"ok": true, "spent": total_cost}


static func sell_item(
	npc: NpcRuntime,
	item_id: StringName,
	count: int,
	inventory: InventoryContainer,
	progression: PlayerProgression,
	item_defs: Dictionary
) -> Dictionary:
	if inventory == null or progression == null or count <= 0:
		return {"ok": false, "error": "invalid_request"}
	var idef := item_defs.get(item_id) as ItemDef
	if idef == null:
		return {"ok": false, "error": "unknown_item"}
	var unit_sell := sell_price_for(idef, null if npc == null else npc.def)
	if unit_sell <= 0:
		return {"ok": false, "error": "unsellable"}
	if inventory.count_item(item_id) < count:
		return {"ok": false, "error": "insufficient_items"}
	if not inventory.remove_item(item_id, count):
		return {"ok": false, "error": "insufficient_items"}
	var earned := unit_sell * count
	progression.lumen += earned
	return {"ok": true, "earned": earned}
