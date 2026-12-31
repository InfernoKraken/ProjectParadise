extends SceneTree

const Rematch := preload("res://world/trainer_rematch.gd")


func _initialize() -> void:
	var species := [
		{"name": "First", "level": 5},
		{"name": "Second", "evolves_from": "First", "evolution_level": 15},
		{"name": "Third", "evolves_from": "Second", "evolution_level": 35},
		{"name": "Item", "evolves_from": "First", "evolution_level": 1, "evolution_item": "Stone"},
	]
	var authored := [{"fakemon": "First", "level": 10}, {"fakemon": "Third", "level": 98}]
	var original := authored.duplicate(true)
	var original_species := species.duplicate(true)

	assert(not Rematch.enabled({}) and Rematch.level_bonus({}) == 0 and not Rematch.auto_evolve({}))
	assert(Rematch.resolve(authored, species, 0, false).rows[0] == {"species_index": 0, "level": 10})
	assert(Rematch.resolve(authored, species, 5, false).rows[0] == {"species_index": 0, "level": 15})
	assert(Rematch.resolve(authored, species, 5, true).rows[0] == {"species_index": 1, "level": 15})
	assert(Rematch.resolve([{"fakemon": "First"}], species, 10, true).rows[0] == {"species_index": 1, "level": 15})
	assert(Rematch.resolve([0], species, 10, true).rows.is_empty())

	var first_rematch := Rematch.resolve(authored, species, 30, true)
	assert(first_rematch.rows == [{"species_index": 2, "level": 40}, {"species_index": 2, "level": 100}])
	assert(first_rematch == Rematch.resolve(authored, species, 30, true))
	assert(first_rematch.warnings.is_empty())
	assert(authored == original and species == original_species)

	var ambiguous := species.duplicate(true)
	ambiguous.append({"name": "Branch", "evolves_from": "First", "evolution_level": 20})
	var branch := Rematch.resolve(authored, ambiguous, 30, true)
	assert(branch.rows[0].species_index == 0)
	assert("multiple eligible" in branch.warnings[0])

	var malformed := species.duplicate(true)
	malformed[1].evolution_level = 0
	var invalid := Rematch.resolve(authored, malformed, 30, true)
	assert(invalid.rows[0].species_index == 0)
	assert("malformed" in invalid.warnings[0])

	var cycle := species.duplicate(true)
	cycle[0].merge({"evolves_from": "Third", "evolution_level": 1})
	var loop := Rematch.resolve(authored, cycle, 30, true)
	assert(loop.rows[0].species_index == 2)
	assert("cycle" in loop.warnings[0])

	print("TRAINER_REMATCH_PASSED")
	quit()
