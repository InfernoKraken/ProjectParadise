extends RefCounted

var document: MapDocument
var species: Array = []
var species_by_name := {}
var map_directory: String
var rematch_rules: Script
var payout_rules: Script
var personality_rules: Script


func _init(root: String, catalog: MapDocument) -> void:
	document = catalog
	map_directory = root.path_join("data/maps")
	rematch_rules = load(root.path_join("world/trainer_rematch.gd"))
	payout_rules = load(root.path_join("world/trainer_payout.gd"))
	personality_rules = load(root.path_join("world/trainer_personality.gd"))
	var base: Variant = _read(root.path_join("data/battle_data.json"))
	var evolved: Variant = _read(root.path_join("data/evolved_fakemon.json"))
	if base is Dictionary and base.get("fakemon") is Array:
		species.append_array(base.fakemon)
	if evolved is Array:
		species.append_array(evolved)
	for entry: Variant in species:
		if entry is Dictionary:
			species_by_name[str(entry.get("name", "")).to_lower()] = entry


func trainers() -> Dictionary:
	var value: Variant = document.data.get("trainers")
	return value if value is Dictionary else {}


func has_trainer(id: String) -> bool:
	return trainers().get(id) is Dictionary


func catalog_problem() -> String:
	if not document.parse_error.is_empty():
		return document.parse_error
	if not document.data.get("trainers") is Dictionary:
		return "The trainer catalog needs a trainers object."
	if "trainers" in document.duplicate_keys.get("$", []):
		return "Duplicate trainers object in the catalog JSON."
	var duplicates: Array = document.duplicate_keys.get("$.trainers", [])
	if not duplicates.is_empty():
		return "Duplicate trainer IDs in JSON: " + ", ".join(PackedStringArray(duplicates))
	return ""


func create_trainer(copy_from: String = "") -> String:
	if not catalog_problem().is_empty():
		return ""
	var number := maxi(1, int(document.data.get("next_trainer_number", 1)))
	var id := "trainer_%03d" % number
	while trainers().has(id):
		number += 1
		id = "trainer_%03d" % number
	document.data["next_trainer_number"] = number + 1
	var trainer := {"name": "New Trainer", "team": [], "dialogue": ["Let's battle!"]}
	if has_trainer(copy_from):
		trainer = trainers()[copy_from].duplicate(true)
		trainer["name"] = str(trainer.get("name", copy_from)) + " Copy"
	trainer["personality"] = trainer.get("personality", personality_rules.DEFAULT)
	trainers()[id] = trainer
	document.dirty = true
	return id


func species_for(reference: Variant) -> Dictionary:
	if reference is String:
		return species_by_name.get(reference.to_lower(), {})
	return {}


func trainer_warnings(trainer: Dictionary) -> PackedStringArray:
	var warnings := PackedStringArray()
	if trainer.get("personality", personality_rules.DEFAULT) not in personality_rules.OPTIONS:
		warnings.append("Personality must be Random, Red, Green, Blue, or Yellow.")
	if not payout_rules.valid_rate(trainer.get("payout_rate", payout_rules.DEFAULT_RATE)):
		warnings.append("Payout rate must be a non-negative number.")
	var team: Variant = trainer.get("team", [])
	if not team is Array or team.is_empty():
		warnings.append("The team is empty or malformed.")
		return warnings
	if trainer.get("battle_format", "single") == "double" and team.size() < 2:
		warnings.append("Double battles require a team of at least two Fakemon.")
	if team.size() > rematch_rules.MAX_TEAM_SIZE:
		warnings.append("The team exceeds the limit of %d members." % rematch_rules.MAX_TEAM_SIZE)
	for index in team.size():
		var member: Variant = team[index]
		var prefix := "Slot %d" % (index + 1)
		if not member is Dictionary:
			warnings.append(prefix + " needs a Fakemon team record.")
			continue
		var reference: Variant = member.get("fakemon")
		if species_for(reference).is_empty():
			warnings.append("%s has an invalid species reference (%s)." % [prefix, str(reference)])
		var level: Variant = member.get("level", species_for(reference).get("level", 5))
		if not (level is int or level is float) or not is_finite(float(level)) or floorf(float(level)) != float(level) or float(level) < 1 or float(level) > rematch_rules.MAX_LEVEL:
			warnings.append(prefix + " needs a whole-number level from 1 to %d." % rematch_rules.MAX_LEVEL)
		if member.has("moves") or member.has("held_item"):
			warnings.append(prefix + " contains a move or item override that trainer battles do not use.")
	return warnings


func rematch_preview(trainer: Dictionary) -> Dictionary:
	var team: Variant = trainer.get("team", [])
	return rematch_rules.resolve(team if team is Array else [], species,
		rematch_rules.level_bonus(trainer), rematch_rules.auto_evolve(trainer))


func scan(live_path: String = "", live_map: Dictionary = {}, live_definitions: Dictionary = {}, live_error: String = "") -> Dictionary:
	var index := {"maps": {}, "groups": {}, "rows": [], "references": {}, "warnings": PackedStringArray(), "unreadable": false}
	var groups := _map_groups()
	var filenames := DirAccess.get_files_at(map_directory)
	if not live_path.is_empty() and live_path.get_base_dir() == map_directory and not live_path.get_file() in filenames:
		filenames.append(live_path.get_file())
	for filename in filenames:
		if not filename.ends_with(".json") or filename == "map_index.json" or filename.ends_with("_NPC_Data.json"):
			continue
		var path := map_directory.path_join(filename)
		var live := path == live_path
		var map: Variant = live_map if live else _read(path)
		var companion := path.get_basename() + "_NPC_Data.json"
		var definitions: Variant = live_definitions if live else (_read(companion) if FileAccess.file_exists(companion) else {})
		if not map is Dictionary or not definitions is Dictionary or (live and not live_error.is_empty()):
			index.unreadable = true
			index.warnings.append("Could not read map or NPC data for " + filename)
			continue
		var metadata: Variant = map.get("map_metadata", {})
		index.maps[path] = str(metadata.get("display_name", filename.get_basename())) if metadata is Dictionary else filename.get_basename()
		var fallback_group := str(metadata.get("group", "")) if metadata is Dictionary else ""
		index.groups[path] = groups.get(filename, [fallback_group] if not fallback_group.is_empty() else ["Ungrouped"])
		_scan_map(index, path, map, definitions)
	return index


func _map_groups() -> Dictionary:
	var manifest: Variant = _read(map_directory.path_join("map_index.json"))
	var result := {}
	if not manifest is Dictionary or not manifest.get("map_groups") is Dictionary:
		return result
	var map_files: Dictionary = {}
	for field in ["sections", "maps"]:
		var records: Variant = manifest.get(field)
		if records is Dictionary:
			map_files.merge(records, true)
	for group: String in manifest.map_groups:
		var members: Variant = manifest.map_groups[group]
		if not members is Array:
			continue
		for id: Variant in members:
			var filename: Variant = map_files.get(id) if id is String else null
			if filename is String:
				if not result.has(filename): result[filename] = []
				if not group in result[filename]: result[filename].append(group)
	return result


func overview_rows(index: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in index.rows:
		if row.kind != "npc" or row.trainer_id.is_empty() or row.definition.get("type") == "vehicle":
			continue
		var catalog_link := has_trainer(row.trainer_id)
		var definition: Dictionary = trainers()[row.trainer_id] if catalog_link else {}
		var team: Variant = definition.get("team", [])
		var resolved: Dictionary = rematch_rules.resolve(team if team is Array else [], species, 0, false)
		var levels := PackedInt32Array()
		for member: Dictionary in resolved.rows:
			levels.append(member.level)
		result.append({
			"placement": row,
			"name": str(definition.get("name", row.label)),
			"levels": levels,
			"catalog_link": catalog_link,
			"unresolved": levels.is_empty() or not resolved.warnings.is_empty(),
		})
	return result


func _scan_map(index: Dictionary, path: String, map: Dictionary, definitions: Dictionary) -> void:
	var placed := {}
	_scan_placements(index, path, map, {}, definitions, placed)
	if map.get("shared_layout", false) and map.get("layout_instances") is Array:
		for instance: Variant in map.layout_instances:
			if instance is Dictionary and instance.get("id") is String and not instance.id.is_empty():
				_scan_placements(index, path, map, instance, definitions, placed)
	for key: Variant in definitions:
		var definition: Variant = definitions[key]
		if definition is Dictionary and definition.has("trainer_id") and not placed.has(str(key)):
			_add_row(index, {
				"file": path, "kind": "orphan", "instance": "", "npc_id": str(key),
				"trainer_id": str(definition.trainer_id), "label": "Missing placement for NPC " + str(key),
			})
			index.warnings.append("%s has a trainer assignment on NPC %s with no placement." % [path.get_file(), str(key)])


func _scan_placements(index: Dictionary, path: String, map: Dictionary, instance: Dictionary, definitions: Dictionary, placed: Dictionary) -> void:
	var placements: Variant = instance.get("npcs", map.get("npcs", []))
	if not placements is Array:
		return
	var associations: Variant = instance.get("script_interactions", map.get("script_interactions", {}))
	var source := str(instance.get("script_source", map.get("script_source", "")))
	var scope := str(instance.get("id", ""))
	var seen := {}
	for placement: Variant in placements:
		if not placement is Dictionary or not _valid_npc_id(placement.get("id")):
			continue
		var id := str(int(placement.id))
		if seen.has(id):
			index.warnings.append("%s has duplicate NPC ID %s%s." % [path.get_file(), id, " in " + scope if not scope.is_empty() else ""])
			continue
		seen[id] = true
		placed[id] = true
		var definition: Variant = definitions.get(id)
		if not definition is Dictionary:
			index.warnings.append("%s is missing the companion definition for NPC %s." % [path.get_file(), id])
			continue
		if definition.has("trainer_id") and not definition.trainer_id is String:
			index.warnings.append("%s · NPC %s needs a string trainer ID." % [path.get_file(), id])
		if not str(definition.get("trainer_id", "")).is_empty() and definition.get("type") == "vehicle":
			index.warnings.append("%s · vehicle NPC %s cannot start a trainer battle." % [path.get_file(), id])
		var block := str(associations.get("npc:" + id, "")) if associations is Dictionary else ""
		var base_placements: Variant = map.get("npcs", [])
		var can_edit: bool = instance.is_empty() or (not instance.has("script_interactions") and not instance.has("script_source")
			and base_placements is Array and base_placements.any(func(record): return record is Dictionary and record.get("id") == placement.id))
		_add_row(index, {
			"file": path, "kind": "npc", "instance": scope, "npc_id": id,
			"record": placement, "definition": definition, "trainer_id": str(definition.get("trainer_id", "")),
			"label": "NPC %s · %s" % [id, str(definition.get("sprite", ""))],
			"block": block, "source": source, "script_editable": can_edit,
		})


func _add_row(index: Dictionary, row: Dictionary) -> void:
	index.rows.append(row)
	var id: String = row.trainer_id
	if id.is_empty():
		return
	if not index.references.has(id):
		index.references[id] = []
	index.references[id].append(row)
	if not has_trainer(id):
		index.warnings.append("%s · %s links to missing trainer %s." % [row.file.get_file(), row.label, id])


func assignment_count(rows: Array) -> int:
	var authored := {}
	for row: Dictionary in rows:
		authored[row.file + "|npc:" + str(row.npc_id)] = true
	return authored.size()


func _valid_npc_id(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 1 and floorf(float(value)) == float(value)

func _read(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parser := JSON.new()
	return parser.data if parser.parse(file.get_as_text()) == OK else null
