extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := preload("res://tools/move_creator/move_animation_editor.tscn")
	var editor := scene.instantiate()
	root.add_child(editor)
	editor._add_event(MoveAnimationEditorModel.TYPES.find("impact_sprite"))
	await process_frame

	var browser = editor.effect_asset_browser
	assert(not browser.visible, "The browser should stay closed until Browse is pressed.")
	for row in editor.properties.get_children():
		if row is HBoxContainer:
			for child in row.get_children():
				if child is Button and child.text == "Browse…":
					child.pressed.emit()
	assert(browser.visible and browser._results.item_count > 0)
	browser._reset_page()
	assert(browser._results.item_count == browser.PAGE_SIZE)
	assert(browser._results.get_item_icon(0) != null, "File results should have thumbnails.")
	assert(not browser._next.disabled)
	browser._next.pressed.emit()
	assert(not browser._previous.disabled)

	var impact := _select_option(browser._family, "Impact")
	assert(impact)
	assert(_select_option(browser._tag, "Dust"))
	browser._search.text = "dust clouds"
	browser._search.text_changed.emit(browser._search.text)
	assert(browser._results.item_count == 1)
	assert(browser._results.get_item_text(0) == "Attack_Impact_Dust_Clouds.png")
	browser._results.select(0)
	browser._results.item_activated.emit(0)
	assert(editor.model.selected_event["asset"] == "res://assets/move_effects/Attack_Impact_Dust_Clouds.png")

	browser.open_assets(editor.model.effect_assets(), "", {"flowerType": "orchid"})
	assert(_select_option(browser._family, "Contextual"))
	browser._search.text = "bloom bud"
	browser._search.text_changed.emit(browser._search.text)
	assert(browser._results.item_count == 1 and browser._results.get_item_icon(0) != null)
	browser._results.select(0)
	browser.confirmed.emit()
	assert(editor.model.selected_event["asset"] == "bloom_bud", "Choosing an alias must preserve its contextual behavior.")
	browser.hide()
	await _test_weather_browser()
	print("MOVE_EFFECT_ASSET_BROWSER_TEST_PASSED")
	quit()


func _test_weather_browser() -> void:
	var weather := WeatherEditor.new()
	root.add_child(weather)
	var browser = weather.asset_browser
	var cases := [
		["background_overlay", "asset", "Rootmind", "Network", "rootmind fungal network 00", "res://assets/battle/weather/rootmind_fungal_network_00.png"],
		["sprite_effect", "asset_family", "Rootmind", "Network", "rootmind fungal network", "rootmind_fungal_network"],
		["particle_effect", "particle_sprite", "Sandstorm", "Particle", "sandstorm particle 00", "Sandstorm_Particle"],
	]
	for test_case in cases:
		weather.model.add_element(test_case[0])
		weather._rebuild_properties()
		await process_frame
		for row in weather.properties.get_children():
			if row is HBoxContainer:
				for child in row.get_children():
					if child is Button and child.text == "Browse…":
						child.pressed.emit()
		assert(browser.visible)
		assert(_select_option(browser._family, test_case[2]))
		assert(_select_option(browser._tag, test_case[3]))
		var original: String = weather.model.selected_element[test_case[1]]
		browser._search.text = test_case[4]
		browser._search.text_changed.emit(test_case[4])
		assert(browser._results.item_count == 1 and browser._results.get_item_icon(0) != null)
		assert(weather.model.selected_element[test_case[1]] == original)
		browser._results.select(0)
		browser._results.item_activated.emit(0)
		assert(weather.model.selected_element[test_case[1]] == test_case[5])


func _select_option(options: OptionButton, label: String) -> bool:
	for index in options.item_count:
		if options.get_item_text(index) == label:
			options.select(index)
			options.item_selected.emit(index)
			return true
	return false
