extends RefCounted

const MAX_LEVEL := 100
const MAX_TEAM_SIZE := 7


static func enabled(trainer: Dictionary) -> bool:
	return trainer.get("rematch_enabled", false) == true


static func auto_evolve(trainer: Dictionary) -> bool:
	return trainer.get("rematch_auto_evolve", false) == true


static func level_bonus(trainer: Dictionary) -> int:
	var value: Variant = trainer.get("rematch_level_bonus", 0)
	if not (value is int or value is float) or not is_finite(float(value)):
		return 0
	# A larger bonus still caps every member at the same maximum level.
	return int(clampf(float(value), 0, MAX_LEVEL - 1))


static func resolve(team: Array, species: Array, bonus: int, evolve: bool) -> Dictionary:
	var rows: Array[Dictionary] = []
	var warnings := PackedStringArray()
	if team.size() > MAX_TEAM_SIZE:
		warnings.append("The team exceeds the limit of %d members." % MAX_TEAM_SIZE)
		return {"rows": rows, "warnings": warnings}
	var evolutions := {}
	if evolve:
		for index in species.size():
			var target: Variant = species[index]
			if target is Dictionary and target.get("evolves_from") is String:
				var parent: String = target.evolves_from
				if not evolutions.has(parent):
					evolutions[parent] = []
				evolutions[parent].append(index)

	for slot in team.size():
		var member: Variant = team[slot]
		if not member is Dictionary:
			warnings.append("Slot %d needs a Fakemon team record." % (slot + 1))
			continue
		var index := species_index(member.get("fakemon"), species)
		if index < 0:
			warnings.append("Slot %d has an unresolved species." % (slot + 1))
			continue
		var base: Dictionary = species[index]
		var authored_level: Variant = member.get("level", base.get("level", 5))
		var level := 5
		if _is_number(authored_level) or (authored_level is String and authored_level.is_valid_int()):
			level = int(clampf(float(authored_level), 1, MAX_LEVEL))
		level = mini(level + clampi(bonus, 0, MAX_LEVEL - 1), MAX_LEVEL)
		if evolve:
			index = _evolve(index, species, evolutions, level, warnings)
		rows.append({"species_index": index, "level": level})
	return {"rows": rows, "warnings": warnings}


static func species_index(reference: Variant, species: Array) -> int:
	if reference is String:
		for index in species.size():
			if species[index] is Dictionary and reference.nocasecmp_to(str(species[index].get("name", ""))) == 0:
				return index
	return -1


static func _evolve(start: int, species: Array, evolutions: Dictionary, level: int, warnings: PackedStringArray) -> int:
	var current := start
	var visited := {start: true}
	while true:
		var name := str(species[current].get("name", ""))
		var eligible: Array[int] = []
		for index: int in evolutions.get(name, []):
			var target: Dictionary = species[index]
			# The current data represents a pure level evolution with these two fields.
			# Extra evolution fields may describe conditions this resolver cannot evaluate.
			if target.keys().any(func(key): return str(key).begins_with("evolution_") and key != "evolution_level"):
				continue
			var threshold: Variant = target.get("evolution_level")
			if not _is_number(threshold) or float(threshold) != floorf(float(threshold)) or float(threshold) < 1 or float(threshold) > MAX_LEVEL or str(target.get("name", "")).is_empty():
				warnings.append("%s has a malformed level evolution to %s." % [name, str(target.get("name", "an unnamed species"))])
				continue
			if level >= int(threshold):
				eligible.append(index)
		if eligible.is_empty():
			break
		if eligible.size() > 1:
			warnings.append("%s has multiple eligible evolutions at level %d." % [name, level])
			break
		var next := eligible[0]
		if visited.has(next):
			warnings.append("%s has a cycle in its level evolution path." % name)
			break
		visited[next] = true
		current = next
	return current


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


