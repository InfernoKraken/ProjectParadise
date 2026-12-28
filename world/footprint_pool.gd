extends MultiMeshInstance3D

enum Mode { ON, PLAYER_ONLY, OFF }

const CAPACITY := 64
const LIFETIME := 5.0
const WASH_INTERVAL := 0.05
const HEIGHT := preload("res://world/shoreline_wave_mesh.gd").HEIGHT + 0.002
const SETTINGS_PATH := preload("res://battle/battle_speed.gd").SETTINGS_PATH

var mode := Mode.ON
var _stamps: Array[Dictionary] = []
var _next_wash_check := 0.0
@onready var _clock: ParadiseWorldClock = get_node("/root/WorldClock")

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.21, 0.34)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/footprint.gdshader")
	material.render_priority = 2
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		var saved: Variant = config.get_value("overworld", "footprints", Mode.ON)
		if saved is int and saved in Mode.values():
			mode = saved
	set_process(false)

func set_mode(value: int) -> void:
	mode = value
	for index in range(_stamps.size() - 1, -1, -1):
		if not allows(_stamps[index].player):
			_remove(index)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("overworld", "footprints", mode)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save footprint preference: %s" % error_string(error))

func allows(is_player: bool) -> bool:
	return mode == Mode.ON or (mode == Mode.PLAYER_ONLY and is_player)

func stamp(position: Vector3, direction: Vector2, left: bool, mud: bool, is_player: bool,
		wash: Callable) -> void:
	var now := _clock.coastal_effect_time
	if wash.is_valid() and wash.call(now):
		return
	if _stamps.size() == CAPACITY:
		var oldest := 0
		for index in range(1, CAPACITY):
			if _stamps[index].born < _stamps[oldest].born:
				oldest = index
		_remove(oldest)
	var basis := Basis(Vector3.UP, atan2(-direction.x, -direction.y))
	var index := _stamps.size()
	_stamps.append({"born": now, "wash": wash, "player": is_player})
	multimesh.set_instance_transform(index, Transform3D(basis, position))
	multimesh.set_instance_custom_data(index, Color(fposmod(now, 64.0) / 64.0, float(mud), 0.0 if left else 1.0, 0.0))
	multimesh.visible_instance_count = _stamps.size()
	set_process(true)

func clear() -> void:
	_stamps.clear()
	multimesh.visible_instance_count = 0
	set_process(false)

func _process(_delta: float) -> void:
	var now := _clock.coastal_effect_time
	var check_wash := now >= _next_wash_check
	if check_wash:
		_next_wash_check = now + WASH_INTERVAL
	for index in range(_stamps.size() - 1, -1, -1):
		var mark := _stamps[index]
		var wash: Callable = mark.wash
		if now - float(mark.born) >= LIFETIME or (check_wash and wash.is_valid() and wash.call(now)):
			_remove(index)

func _remove(index: int) -> void:
	var last := _stamps.size() - 1
	if index != last:
		_stamps[index] = _stamps[last]
		multimesh.set_instance_transform(index, multimesh.get_instance_transform(last))
		multimesh.set_instance_custom_data(index, multimesh.get_instance_custom_data(last))
	_stamps.pop_back()
	multimesh.visible_instance_count = _stamps.size()
	if _stamps.is_empty():
		set_process(false)
