extends RefCounted

const DEFAULT_PRICE := 100
const KNOWN_FIELDS := [
	"name", "sprite", "variants", "shop_price", "gift_tags",
	"pickup_from_sprite", "disappears_on_pickup",
]

var items: Dictionary = {}
var error := ""
var _catalog_path: String
var art_directory: String
var _original_text := ""
var _loaded := false


func _init(game_root: String) -> void:
	_catalog_path = game_root.path_join("data/items.json")
	art_directory = game_root.path_join("assets/overworld")


func read() -> bool:
	var file := FileAccess.open(_catalog_path, FileAccess.READ)
	if file == null:
		error = "Could not open " + _catalog_path
		return false
	var source := file.get_as_text()
	var json := JSON.new()
	if json.parse(source) != OK or not json.data is Dictionary:
		error = "Expected an item catalog object in data/items.json. " + json.get_error_message()
		return false
	for id: String in json.data:
		if not json.data[id] is Dictionary:
			error = "Expected an item object for " + id
			return false
		var item: Dictionary = json.data[id]
		for field: String in ["variants", "gift_tags"]:
			if item.has(field) and not item[field] is Array:
				error = "Expected an array for %s on %s." % [field, id]
				return false
	items = json.data
	_original_text = source
	_loaded = true
	return true


func save() -> bool:
	if not _loaded or not FileAccess.file_exists(_catalog_path) \
			or FileAccess.get_file_as_string(_catalog_path) != _original_text:
		error = "data/items.json changed on disk. Reopen the editor before saving."
		return false

	# Keep one item per line and retain catalog order, including sprite lookup precedence.
	var rows := PackedStringArray()
	for id: String in items:
		rows.append("\t%s: %s" % [JSON.stringify(id), _format_item(items[id])])
	var source := "{\n" + ",\n".join(rows) + "\n}\n"
	var temp_path := "%s.%d.%d.tmp" % [_catalog_path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		error = "Could not stage data/items.json."
		return false
	file.store_string(source)
	file.close()
	if FileAccess.get_file_as_string(temp_path) != source:
		DirAccess.remove_absolute(temp_path)
		error = "Could not verify the staged item catalog."
		return false
	var result := DirAccess.rename_absolute(temp_path, _catalog_path)
	if result != OK:
		DirAccess.remove_absolute(temp_path)
		error = "Could not replace data/items.json. " + error_string(result)
		return false
	_original_text = source
	return true


func _format_item(item: Dictionary) -> String:
	var fields := PackedStringArray()
	for key: String in item:
		var value: Variant = item[key]
		var formatted := JSON.stringify(value, "", false, true)
		if value is Array:
			var entries := PackedStringArray()
			for entry: Variant in value:
				entries.append(JSON.stringify(entry, "", false, true))
			formatted = "[" + ", ".join(entries) + "]"
		fields.append("%s: %s" % [JSON.stringify(key), formatted])
	return "{" + ", ".join(fields) + "}"


func sprite_path(relative_path: String) -> String:
	var path := relative_path.replace("\\", "/")
	if path.is_empty() or path.is_absolute_path() or ".." in path.split("/"):
		return ""
	return art_directory.path_join(path)


func has_sprite(relative_path: String) -> bool:
	var path := sprite_path(relative_path)
	return not path.is_empty() and FileAccess.file_exists(path)


func sprite_warnings(sprite: String, variants: Array) -> PackedStringArray:
	var warnings := PackedStringArray()
	if not has_sprite(sprite):
		warnings.append("Missing main sprite: " + sprite if not sprite.is_empty() else "No main sprite assigned.")
	for variant: Variant in variants:
		if not has_sprite(str(variant)):
			warnings.append("Missing variant: " + str(variant))
	return warnings
