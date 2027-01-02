extends SceneTree

const BattleScene := preload("res://battle/battle.tscn")

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var battle := BattleScene.instantiate()
	root.add_child(battle)
	battle.battle_animator.animations_enabled = false
	var moves: Dictionary = battle.battle_data.moves
	for doubles: bool in [false, true]:
		var allies: Array[Dictionary] = []
		var foes: Array[Dictionary] = []
		for index in 2:
			allies.append(battle.create_fakemon(battle.battle_data.fakemon[index], 20))
			foes.append(battle.create_fakemon(battle.battle_data.fakemon[index + 2], 20))
		for mon: Dictionary in allies + foes:
			mon.max_hp = 2000
			mon.current_hp = 2000
		battle.begin_battle_with_enemy_party(allies, 0, foes, false, doubles)
		var user: Dictionary = battle.player
		var target: Dictionary = battle.opponent
		target.moves = ["kinetic_surge"]
		user.battle_types_override = ["Normal"]
		target.battle_types_override = ["Normal"]
		await battle._perform_player_attack(moves.conduct, "conduct")
		assert(battle.player_hp == 1600)
		for stat: String in battle.COMBAT_STATS:
			assert(is_equal_approx(user.stat_modifiers[stat], 1.2))
		user.speed = 300
		target.speed = 100
		assert(battle._calculate_damage(user, target, moves.kinetic_surge).power == 100)
		await battle._perform_player_attack(moves.kinetic_surge, "kinetic_surge")
		user.speed = 10
		assert(battle._calculate_damage(user, target, moves.kinetic_surge).power == 60)
		assert(battle._calculate_damage(user, target, moves.arc_reversal).power == 70)
		await battle._perform_enemy_attack(false, "kinetic_surge")
		assert(battle._calculate_damage(user, target, moves.arc_reversal).power == 140)
		await battle._perform_player_attack(moves.arc_reversal, "arc_reversal")
		battle._apply_end_turn_effects()
		assert(battle._calculate_damage(user, target, moves.arc_reversal).power == 70)
		target.stat_modifiers.attack = 1.3
		target.stat_modifiers.defense = 0.8
		await battle._perform_player_attack(moves.reap, "reap")
		assert(target.stat_modifiers.attack == 1.0 and target.stat_modifiers.defense == 0.8)
		await battle._perform_player_attack(moves.haunt, "haunt")
		for turn in 4:
			battle._apply_end_turn_effects()
			assert(is_equal_approx(target.stat_modifiers.speed, 1.0 - mini(turn + 1, 3) * 0.1))
		var before: int = battle.opponent_hp
		await battle._perform_player_attack(moves.echo, "echo")
		var after_hit: int = battle.opponent_hp
		assert(after_hit < before)
		battle._apply_end_turn_effects()
		assert(battle.opponent_hp == after_hit)
		battle._apply_end_turn_effects()
		assert(battle.opponent_hp == 2 * after_hit - before)
		before = battle.opponent_hp
		await battle._perform_player_attack(moves.volt_measure, "volt_measure")
		assert(battle.opponent_hp == before - floori(before * 0.5))
		var cards: Array[Dictionary] = battle.double_panels if doubles else battle.single_panels
		var animator := MoveAnimationPlayer.new()
		var context := MoveAnimationContext.new()
		context.anchor_repository = GeneratedAnchorRepository.new()
		animator._context = context
		for card: Dictionary in cards:
			var art: Control = card.square
			var other_art: Control = cards[(cards.find(card) + 1) % cards.size()].square
			for file_name: String in ResourceLoader.list_directory("res://data/move_animations"):
				if not file_name.ends_with(".json"):
					continue
				var definition: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/move_animations/" + file_name))
				for event: Dictionary in definition.get("events", []):
					if not String(event.get("asset", "")).get_file().begins_with("Attack_Base_"):
						continue
					var on_user := String(event.position.battler) == "user"
					context.user = art if on_user else other_art
					context.target = other_art if on_user else art
					var sprite := animator._create_sprite(event)
					assert(sprite.texture != null and sprite.position.is_equal_approx(art.position + Vector2(art.size.x * 0.5, art.size.y)), file_name)
					sprite.free()
		animator.free()
	print("SPECIAL_MOVES_PASSED")
	quit()
