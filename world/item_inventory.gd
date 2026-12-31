extends RefCounted

const CATALOG_PATH := "res://data/items.json"
const ART_DIRECTORY := "res://assets/overworld/"
const STARTING_TATIONS := 1000
const DEFAULT_SHOP_PRICE := 100
const DISCOUNT_PER_HALF_HEART := 5

var catalog: Dictionary = {}
var quantities: Dictionary = {}
var collected: Dictionary = {}
var tations := STARTING_TATIONS
var _items_by_sprite: Dictionary = {}


func load_catalog() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if not parsed is Dictionary:
		push_error("Could not load item catalog: " + CATALOG_PATH)
		return
	catalog = parsed
	_items_by_sprite.clear()
	for item_id: String in catalog:
		var item: Dictionary = catalog[item_id]
		if not item.has("sprite") or not item.get("pickup_from_sprite", true):
			continue
		_items_by_sprite[ART_DIRECTORY + String(item.sprite)] = item_id
		for variant: String in item.get("variants", []):
			_items_by_sprite[ART_DIRECTORY + variant] = item_id


func item_for_sprite(texture: Texture2D) -> String:
	return _items_by_sprite.get(texture.resource_path, "") if texture != null else ""


func collect(item_id: String, pickup_id: String) -> bool:
	if collected.has(pickup_id) or not add_item(item_id):
		return false
	collected[pickup_id] = true
	return true


func add_item(item_id: String) -> bool:
	if not catalog.has(item_id):
		return false
	quantities[item_id] = int(quantities.get(item_id, 0)) + 1
	return true


func shop_price(item_id: String, half_hearts := 0) -> int:
	var base_price := int(catalog[item_id].get("shop_price", DEFAULT_SHOP_PRICE))
	var price_percent := 100 - half_hearts * DISCOUNT_PER_HALF_HEART
	return roundi(base_price * price_percent / 100.0)


func buy_item(item_id: String, half_hearts := 0) -> bool:
	if not catalog.has(item_id):
		return false
	var price := shop_price(item_id, half_hearts)
	if price <= 0 or tations < price:
		return false
	add_item(item_id)
	tations -= price
	return true


func try_take_items(required: Dictionary) -> bool:
	for item_id: String in required:
		if int(quantities.get(item_id, 0)) < int(required[item_id]):
			return false
	for item_id: String in required:
		var remaining := int(quantities[item_id]) - int(required[item_id])
		if remaining == 0:
			quantities.erase(item_id)
		else:
			quantities[item_id] = remaining
	return true


func restore(saved_quantities: Variant, saved_pickups: Variant, saved_tations: Variant = STARTING_TATIONS) -> void:
	quantities.clear()
	collected.clear()
	tations = STARTING_TATIONS
	if (saved_tations is int or saved_tations is float) and is_finite(float(saved_tations)):
		tations = maxi(0, int(saved_tations))
	if saved_quantities is Dictionary:
		for item_id: String in catalog:
			var count: Variant = saved_quantities.get(item_id, 0)
			if (count is int or count is float) and count >= 1:
				quantities[item_id] = int(count)
	if saved_pickups is Array:
		for pickup_id: Variant in saved_pickups:
			if pickup_id is String and not pickup_id.is_empty():
				collected[pickup_id] = true
