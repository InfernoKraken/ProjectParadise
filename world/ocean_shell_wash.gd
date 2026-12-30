extends RefCounted

const Coast := preload("res://world/coastal_footprint_wash.gd")
const ITEMS := ["conch_shell", "scallop_shell"]
const MIN_WAIT := 60.0
const MAX_WAIT := 120.0
const RETRY_WAIT := 1.0

var coast: Coast
var origin: Vector3
var map_key: String
var visual_layer: int
var wait_remaining := randf_range(MIN_WAIT, MAX_WAIT)
var _contact_remaining := 0.0
var _contact_timeout: float
var _contact := Callable()
var _was_wet := false
var _point := Vector2.ZERO


func _init(source: Coast, map_origin: Vector3, key: String, layer: int) -> void:
	coast = source
	origin = map_origin
	map_key = key
	visual_layer = layer
	# Allow enough time to catch a full wave, including local cage overrides.
	_contact_timeout = coast.base.wave_period * 2.0
	for entry: Dictionary in coast.cages.entries:
		if entry.profile.waves_enabled:
			_contact_timeout = maxf(_contact_timeout, entry.profile.wave_period * 2.0)


func update(delta: float, wave_time: float, can_deposit: Callable) -> Variant:
	if not _contact.is_valid():
		wait_remaining -= delta
		if wait_remaining > 0.0:
			return null
		wait_remaining = RETRY_WAIT
		_choose_point(can_deposit)
		return null
	if not can_deposit.call(_point):
		_contact = Callable()
		return null
	var wet: bool = _contact.call(wave_time)
	if _was_wet and not wet:
		_contact = Callable()
		wait_remaining = randf_range(MIN_WAIT, MAX_WAIT)
		return _point
	_was_wet = wet
	_contact_remaining -= delta
	if _contact_remaining <= 0.0:
		_contact = Callable()
	return null


func contact_at(point: Vector2) -> Callable:
	return coast.at(point, point + Vector2(origin.x, origin.z))


func _choose_point(can_deposit: Callable) -> void:
	var segments := coast.shoreline.segments.duplicate()
	segments.shuffle()
	for segment: PackedVector2Array in segments:
		var midpoint := segment[0].lerp(segment[1], randf_range(0.2, 0.8))
		var normal := (segment[1] - segment[0]).orthogonal().normalized()
		var inset := randf_range(0.25, 0.65) * minf(0.4, coast.reach)
		for direction in [-1.0, 1.0]:
			var point := midpoint + normal * inset * float(direction)
			if not can_deposit.call(point) or coast.shoreline.clearance_at(point) < 0.2:
				continue
			var contact := contact_at(point)
			if contact.is_valid():
				_point = point
				_contact = contact
				_contact_remaining = _contact_timeout
				_was_wet = false
				return
