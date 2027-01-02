extends SceneTree

const BattleScene := preload("res://battle/battle.tscn")

var battle: Control


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(17)
	battle = BattleScene.instantiate()
	root.add_child(battle)
	battle.battle_animator.animations_enabled = false
	var moves: Dictionary = battle.battle_data["moves"]
	moves["test_double_priority"] = {"name": "Quick Strike", "type": "Normal", "damage_class": "Physical", "power": 10000, "priority": 4}
	moves["test_double_strike"] = {"name": "Strike", "type": "Normal", "damage_class": "Physical", "power": 10000}
	moves["test_double_weather"] = {"name": "Rain", "type": "Water", "damage_class": "Status", "power": 0, "sets_weather": "Monsoon"}

	var allies: Array[Dictionary] = [
		_mon(0, "test_double_priority", 5), _mon(1, "test_double_strike", 90),
	]
	var enemies: Array[Dictionary] = [
		_mon(2, "test_double_strike", 100, 1), _mon(3, "test_double_weather", 40, 1),
		_mon(4, "test_double_weather", 50, 1),
	]
	battle.begin_battle_with_enemy_party(allies, 0, enemies, false, true)
	assert(battle.player_slots == [0, 1] and battle.opponent_slots == [0, 1])
	assert(battle.participating_party_indices == [0, 1])
	assert(not battle.capture_button.visible and not battle.run_button.visible)
	assert(battle.double_panels[0]["panel"].get_node("CombatantHotkey").text == "1")
	assert(battle.double_panels[3]["panel"].get_node("CombatantHotkey").text == "4")
	assert(battle.double_panels[0]["panel"].get_parent() == battle.battle_sidebar)
	var portrait := ImageTexture.create_from_image(Image.create(320, 480, false, Image.FORMAT_RGBA8))
	battle._fit_battle_background(portrait)
	var fitted: Vector2 = battle.battlefield.size * battle.battlefield.scale
	assert(is_equal_approx(fitted.x / fitted.y, 320.0 / 480.0))
	assert(fitted.x <= battle.BATTLEFIELD_RECT.size.x and fitted.y <= battle.BATTLEFIELD_RECT.size.y)
	_check_battler_alignment()
	_press_key(KEY_2)
	assert(battle.double_input_slot == 1 and battle.move_menu.visible)
	battle._on_move_selected("test_double_strike")
	_press_key(KEY_4)
	assert(battle.double_input_slot == 0 and battle.double_commands[0].slot == 1 and battle.double_commands[0].target == 1)
	_press_key(KEY_ESCAPE)
	assert(battle.double_input_slot == 1 and battle.double_commands.is_empty())
	_press_key(KEY_1)
	battle._on_move_selected("test_double_priority")
	assert(battle.target_moves.size() == 2)
	assert(battle.double_commands.is_empty())
	battle.double_panels[2]["panel"].pressed.emit()
	assert(battle.double_input_slot == 1 and battle.double_commands.size() == 1)
	_press_key(KEY_ESCAPE)
	assert(battle.double_input_slot == 0 and battle.double_commands.is_empty())
	_choose_move("test_double_priority")
	_press_key(KEY_3)
	_choose_move("test_double_strike")
	_press_key(KEY_3)
	await _wait_for_turn()
	assert(battle.party_hp == [int(allies[0]["max_hp"]), int(allies[1]["max_hp"])], "%s\n%s" % [battle.party_hp, battle.message_label.text])
	assert(battle.opponent_party_hp == [0, 0, 1])
	assert(battle.opponent_slots == [2, -1])
	for enemy: Dictionary in battle.opponent_party:
		assert(enemy["last_successful_move"].is_empty())
	assert(battle.weather.is_empty())
	var expected_exp: int = battle._experience_for(enemies[0]) + battle._experience_for(enemies[1]) + battle._experience_for(enemies[2])
	_choose_move("test_double_priority")
	assert(not battle.move_menu.visible and battle.double_input_slot == 1)
	_choose_move("test_double_strike")
	await _wait_for_turn()
	assert(battle.player_won and battle.experience_earned == expected_exp)

	allies = [
		_mon(0, "test_double_strike", 10, 1), _mon(1, "test_double_weather", 200, 10),
		_mon(2, "test_double_strike", 60),
	]
	enemies = [_mon(3, "test_double_strike", 100), _mon(4, "test_double_weather", 5)]
	battle.begin_battle_with_enemy_party(allies, 0, enemies, false, true)
	var second_ally: Dictionary = battle.battle_party[1]
	battle._create_scheduled_effect_from_move(moves["prayer"], second_ally, battle.opponent, true)
	battle._process_scheduled_effects("start_of_turn")
	assert(battle.party_hp[0] == 1 and battle.party_hp[1] > 10)
	# Resolve the enemy orders explicitly so the first foe always targets the lead.
	var lead: Dictionary = battle._double_command(true, 0, 0, moves["test_double_strike"], "test_double_strike")
	_choose_move("test_double_strike")
	_press_key(KEY_3)
	assert(battle.double_commands[0].index == lead.index)
	# The second ally's field move never asks for a target.
	assert(not battle._move_targets_foe(moves["test_double_weather"]))
	var rain: Dictionary = battle._double_command(true, 1, 0, moves["test_double_weather"], "test_double_weather")
	var strike: Dictionary = battle._double_command(false, 0, 0, moves["test_double_strike"], "test_double_strike")
	battle.double_resolving = true
	await battle._execute_double_command(rain)
	await battle._execute_double_command(strike)
	await battle._execute_double_command(lead)
	assert(battle.battle_party[0]["last_successful_move"].is_empty())
	assert(battle.opponent_party_hp[0] == enemies[0]["max_hp"])
	assert(battle.battle_party[1]["last_successful_move"] == "test_double_weather")
	battle._finish_double_turn()
	assert(battle.weather_turns_remaining == int(battle.battle_data["weather"]["Monsoon"]["duration"]) - 1)
	assert(battle.forced_switch and battle.switch_panel.visible)
	_press_key(KEY_2)
	assert(battle.player_slots == [-1, 1])
	_press_key(KEY_3)
	assert(battle.player_slots == [2, 1] and not battle.forced_switch)
	assert(battle.participating_party_indices == [0, 1, 2])
	assert(battle.double_input_slot == 0 and battle.player["name"] == allies[2]["name"])

	var single_enemy: Array[Dictionary] = [_mon(3, "test_double_weather", 5, 1)]
	battle.begin_battle_with_enemy_party(allies, 2, single_enemy, true)
	assert(not battle.is_double_battle and battle.capture_button.visible)
	assert(battle.single_panels[0]["panel"].visible and not battle.double_panels[0]["panel"].visible)
	assert(not battle.single_panels[0]["panel"].has_node("CombatantHotkey"))
	assert(_sprite_foot(battle.player_square).is_equal_approx(Vector2(320, 353)))
	assert(_sprite_foot(battle.opponent_square).is_equal_approx(Vector2(660, 243)))
	_choose_move("test_double_strike")
	await process_frame
	assert(battle.player_won and battle.opponent_hp == 0)
	if not await _check_trainer_entry(allies):
		quit(1)
		return
	print("DOUBLE_BATTLE_PASSED")
	quit()


func _check_battler_alignment() -> void:
	var arena_positions := {
		"Rainforest": [Vector2(327, 368), Vector2(673, 224), Vector2(411, 388), Vector2(264, 359), Vector2(613, 227), Vector2(737, 219)],
		"Lush_Cave": [Vector2(335, 376), Vector2(681, 221), Vector2(420, 392), Vector2(272, 357), Vector2(625, 227), Vector2(741, 224)],
		"Swimming": [Vector2(344, 357), Vector2(684, 225), Vector2(428, 372), Vector2(272, 344), Vector2(625, 229), Vector2(748, 221)],
		"Saltwater": [Vector2(315, 374), Vector2(692, 248), Vector2(403, 386), Vector2(224, 356), Vector2(623, 251), Vector2(769, 245)],
		"City": [Vector2(320, 353), Vector2(660, 243), Vector2(420, 378), Vector2(275, 350), Vector2(616, 238), Vector2(725, 235)],
	}
	var cards: Array[Dictionary] = battle.single_panels + battle.double_panels
	for arena: String in arena_positions:
		battle.set_battle_background(arena, arena in ["Swimming", "Saltwater"], arena == "Saltwater")
		var reference_scale: Vector2 = battle.battlefield.size / Vector2(960, 540)
		for slot in cards.size():
			assert(_sprite_foot(cards[slot]["square"]).is_equal_approx(arena_positions[arena][slot] * reference_scale),
				"%s battler slot %d missed its platform anchor." % [arena, slot])


func _check_trainer_entry(allies: Array[Dictionary]) -> bool:
	# Load after SceneTree initializes the WorldClock autoload.
	var game: Node = load("res://world/main.gd").new()
	game.world = Node3D.new()
	game.add_child(game.world)
	game.map_ui = CanvasLayer.new()
	game.add_child(game.map_ui)
	game.hint_label = Label.new()
	game.map_ui.add_child(game.hint_label)
	game.battle = battle
	var trainer := {"battle_format": "double", "team": [{"fakemon": "Dartlet"}, {"fakemon": "Skeeter"}]}
	game.party.assign([allies[0]])
	game._begin_trainer_battle(trainer.team, "TestDoubleTrainer", trainer)
	assert(not game.in_battle and "two conscious Fakemon" in game.hint_label.text)
	game.party.assign(allies)
	game._begin_trainer_battle(trainer.team, "TestDoubleTrainer", trainer)
	assert(game.in_battle and battle.is_double_battle and game.active_trainer_win_flag == "TestDoubleTrainer")

	var trainer_npc := Area3D.new()
	game.add_child(trainer_npc)
	trainer_npc.set_meta("trainer_id", "companion")
	game.trainer_catalog["companion"] = {"name": "Camila", "team": [
		{"fakemon": "Lochirp", "level": 4}, {"fakemon": "Dartlet", "level": 9},
	]}
	game.trainer_companion.home = trainer_npc
	game.in_battle = false
	game.party.assign([allies[0]])
	game._begin_trainer_battle(trainer.team, "TestDoubleWithCompanion", trainer)
	assert(game.in_battle and battle.player_slots == [0, 1] and game.party.size() == 1)
	assert(battle.battle_party[1].name == "Lochirp" and battle.battle_party[1].level == 4)
	assert("Camila sent out Lochirp!" in battle.double_log)
	assert(battle._player_command_slots() == [0])
	assert(battle.double_panels[1]["panel"].disabled)
	assert(battle.double_panels[1]["panel"].get_node("CombatantHotkey").text == "AI")
	_press_key(KEY_2)
	assert(battle.double_input_slot == 0 and not battle.move_menu.visible)
	var guest: Dictionary = battle.battle_party[1]
	guest["moves"] = ["test_double_priority", "test_double_weather"]
	guest["move_cooldowns"]["test_double_weather"] = 1
	# Keep the companion's action independent of the trainer species' learnsets.
	for enemy: Dictionary in battle.opponent_party:
		enemy["moves"] = ["test_double_weather"]
	battle.opponent_party_hp.assign([1, 1])
	var targets: Array[int] = [1]
	var ai_command: Dictionary = battle._double_ai_command(true, 1, targets)
	assert(ai_command.spent == "test_double_priority" and ai_command.target == 1)
	_choose_move("test_double_strike")
	_press_key(KEY_3)
	await _wait_for_turn()
	assert(battle.player_won and battle.opponent_party_hp == [0, 0])
	assert(guest.last_successful_move == "test_double_priority", battle.double_log)
	var result := {}
	battle.battle_finished.connect(func(_won, _escaped, _captured, _exp, recipients, _active, hp, conditions):
		result.assign({"recipients": recipients, "hp": hp, "conditions": conditions}), CONNECT_ONE_SHOT)
	battle.party_hp[1] = 0
	battle.battle_party[1]["condition"] = "Burn"
	battle._on_return_pressed()
	assert(result.recipients == [0] and result.hp.size() == 1 and result.conditions.size() == 1)

	game.in_battle = false
	game.party.assign([allies[0], allies[1]])
	game._begin_trainer_battle(trainer.team, "TestDoubleWithReserve", trainer)
	assert(battle.player_slots == [0, 2] and battle._double_reserves(true) == [1])

	var friend_team: Array[Dictionary] = game._friend_team(trainer_npc)
	friend_team[0]["current_hp"] = 1
	friend_team[1]["current_hp"] = 1
	var fainted_reserve := _mon(3, "test_double_weather", 5, 0)
	friend_team.insert(1, fainted_reserve)
	var wild: Array[Dictionary] = [_mon(4, "test_double_strike", 100)]
	assert(game._open_battle(wild, true))
	assert(battle.player_slots == [0, 2])
	var ally_target: Array[int] = [1]
	for expected_slots in [[0, 4], [0, -1]]:
		var strike: Dictionary = battle._double_ai_command(false, 0, ally_target)
		battle.double_resolving = true
		await battle._execute_double_command(strike)
		battle._finish_double_turn()
		assert(battle.player_slots == expected_slots, battle.message_label.text)
		assert(battle._player_command_slots() == [0] and not battle.forced_switch)
		assert(battle._double_reserves(true) == [1])
		assert(battle.participating_party_indices == [0, 2, 4])
		assert(battle.double_panels[1]["panel"].visible == (expected_slots[1] >= 0))
		if expected_slots[1] >= 0:
			assert("Camila sent out Dartlet!" in battle.double_log)

	game.in_battle = false
	var single_enemy: Array[Dictionary] = [allies[1]]
	game._open_battle(single_enemy, false)
	assert(not battle.is_double_battle and battle.battle_party.size() == game.party.size())

	game.map_data["authored_maps"] = {
		"ocean": {"map_type": "City", "is_water_ocean": true},
		"freshwater": {"map_type": "Rainforest"},
	}
	game.active_authored_map_id = "ocean"
	game.swimming = true
	assert(game._open_battle(single_enemy, true))
	assert(battle.battle_background.texture.resource_path == battle.SALTWATER_BATTLE_BACKGROUND_PATH)
	game.swimming = false
	assert(game._open_battle(single_enemy, true))
	assert(battle.battle_background.texture.resource_path == battle.BATTLE_BACKGROUND_PATHS["City"])
	game.active_authored_map_id = "freshwater"
	game.swimming = true
	assert(game._open_battle(single_enemy, true))
	assert(battle.battle_background.texture.resource_path == battle.SWIMMING_BATTLE_BACKGROUND_PATH)
	game.free()
	return true


func _mon(species_index: int, move: String, speed: int, hp := -1) -> Dictionary:
	var mon: Dictionary = battle.create_fakemon(battle.battle_data["fakemon"][species_index], 10)
	mon["moves"] = [move]
	mon["speed"] = speed
	if hp >= 0:
		mon["current_hp"] = hp
	return mon


func _choose_move(move: String) -> void:
	battle._on_attack_pressed()
	battle._on_move_selected(move)


func _sprite_foot(sprite: Control) -> Vector2:
	return sprite.position + Vector2(sprite.size.x * 0.5, sprite.size.y)


func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	battle._input(event)


func _wait_for_turn() -> void:
	while battle.double_resolving and not battle.battle_over:
		await process_frame
