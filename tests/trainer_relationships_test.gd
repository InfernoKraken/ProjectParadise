extends SceneTree

const Relationships := preload("res://world/trainer_relationships.gd")
const Payout := preload("res://world/trainer_payout.gd")
const Inventory := preload("res://world/item_inventory.gd")
const Personality := preload("res://world/trainer_personality.gd")
const Reputation := preload("res://world/npc_reputation.gd")


func _initialize() -> void:
	var gifts := Relationships.new()
	var inventory := Inventory.new()
	inventory.load_catalog()
	for item_id in ["conch_shell", "conch_shell", "conch_shell", "banana"]:
		assert(inventory.add_item(item_id))

	var match_result := gifts.give(inventory, "conch_shell", "Yellow", "city:1", 10)
	assert(match_result == {"points": 5, "response": "Hey, that's pretty neat!"})
	var mismatch := gifts.give(inventory, "banana", "Yellow", "city:1", 10)
	assert(mismatch == {"points": 2, "response": "Uh, thanks. I guess?"})
	assert(gifts.influence_for("city:1") == 7)
	assert(gifts.battles_remaining("city:1", 10) == 2)
	gifts.record_battle("city:1", 10)
	gifts.record_battle("city:1", 10)
	gifts.reward_win("city:1", "Yellow")

	var restored := Relationships.new()
	restored.restore(JSON.parse_string(JSON.stringify(gifts.recipients)))
	assert(restored.gifts_remaining("city:1", 10) == 0)
	assert(restored.battles_remaining("city:1", 10) == 0)
	assert(restored.battles_remaining("city:2", 10) == 2)
	assert(restored.battles_remaining("city:1", 11) == 2)
	assert(restored.give(inventory, "conch_shell", "Yellow", "city:1", 10).points == 0)
	assert(inventory.quantities.conch_shell == 2)
	assert(restored.influence_for("city:1") == 17)

	assert(restored.give(inventory, "conch_shell", "Red", "city:2", 10).points == 10)
	restored.reward_win("city:2", "Red")
	assert(restored.influence_for("city:2") == 15)
	assert(restored.gifts_remaining("city:2", 10) == 1)
	assert(restored.gifts_remaining("city:1", 11) == 2)
	assert(restored.give(inventory, "missing", "Yellow", "city:1", 11).points == 0)
	assert(restored.gifts_remaining("city:1", 11) == 2)
	assert(restored.give(inventory, "conch_shell", "Yellow", "city:1", 11).points == 5)
	assert(restored.influence_for("city:1") == 22)
	restored.penalize_shortfall("city:1")
	restored.penalize_shortfall("city:3")
	var reloaded := Relationships.new()
	reloaded.restore(JSON.parse_string(JSON.stringify(restored.recipients)))
	assert(reloaded.influence_for("city:1") == 20)
	assert(reloaded.influence_for("city:3") == -2)

	assert(not Reputation.is_friend(60))
	assert(Reputation.is_friend(61))
	assert(Reputation.is_friend(100))

	var team: Array[Dictionary] = [{"level": 3}, {"level": 7}]
	assert(Payout.for_team({}, team) == 76)
	assert(Payout.for_team({"payout_rate": 2.5}, team) == 19)
	assert(Payout.for_team({"payout_rate": 0}, team) == 0)
	inventory.restore({}, [], -19)
	assert(inventory.tations == 0)

	assert(Personality.resolve("Green", "city:1", 123) == "Green")
	var colors := {}
	var seed_changed_color := false
	for index in 32:
		var key := "city:%d" % index
		var color := Personality.resolve("Random", key, 123)
		assert(color == Personality.resolve("Random", key, 123))
		colors[color] = true
		seed_changed_color = seed_changed_color or color != Personality.resolve("Random", key, 456)
	assert(colors.size() == 4 and not colors.has("Random") and seed_changed_color)

	print("TRAINER_RELATIONSHIPS_PASSED")
	quit()
