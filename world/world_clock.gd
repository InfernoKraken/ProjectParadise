class_name ParadiseWorldClock
extends Node

signal minute_changed(world_minutes: float)
signal day_started(day: int)

const MINUTES_PER_DAY := 1440.0

@export_range(0.0, MINUTES_PER_DAY, 1.0) var world_minutes := 480.0:
	set(value):
		world_minutes = fposmod(value, MINUTES_PER_DAY)
		minute_changed.emit(world_minutes)
@export_range(0.0, 120.0, 0.1) var minutes_per_real_second := 1.0

var day := 0
var paused := false
var coastal_effect_time := 0.0
var _coastal_start_msec := 0

func _ready() -> void:
	_coastal_start_msec = Time.get_ticks_msec()
	get_tree().process_frame.connect(_update_coastal_effect_time)

func _update_coastal_effect_time() -> void:
	coastal_effect_time = (Time.get_ticks_msec() - _coastal_start_msec) / 1000.0
	RenderingServer.global_shader_parameter_set("coastal_effect_time", coastal_effect_time)

func _process(delta: float) -> void:
	preload("res://world/overworld_texture_animation.gd").advance(delta)
	if paused or minutes_per_real_second <= 0.0:
		return
	advance_minutes(delta * minutes_per_real_second)

func advance_minutes(minutes: float) -> void:
	var total := world_minutes + minutes
	var elapsed_days := floori(total / MINUTES_PER_DAY)
	day += elapsed_days
	world_minutes = total
	if elapsed_days > 0:
		day_started.emit(day)

func get_day_progress() -> float:
	return world_minutes / MINUTES_PER_DAY

func set_time(hour: int, minute: int = 0) -> void:
	world_minutes = clampi(hour, 0, 23) * 60.0 + clampi(minute, 0, 59)

func formatted_time() -> String:
	return "%02d:%02d" % [int(world_minutes) / 60, int(world_minutes) % 60]
