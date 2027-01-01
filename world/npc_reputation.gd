extends RefCounted

const DEFAULT_SCORE := 0
const MIN_SCORE := 0
const MAX_SCORE := 100
const FRIEND_INFLUENCE_THRESHOLD := 60
const POINTS_PER_HALF_HEART := 10
const Registry := preload("scripting/command_registry.gd")


static func validation_error(changes: Variant) -> String:
	if not changes is Dictionary:
		return "NPC reputation_changes must map quest flags to point changes."
	for flag: Variant in changes:
		if not flag is String or not Registry.identifier(flag):
			return "NPC reputation changes require a valid quest flag."
		var points: Variant = changes[flag]
		if not (points is int or points is float) or absf(float(points)) > MAX_SCORE or points != floorf(float(points)):
			return "NPC reputation changes must be whole numbers from -100 to 100."
	return ""


static func score(changes: Dictionary, flags: RefCounted, earned_points := 0) -> int:
	var points := DEFAULT_SCORE + earned_points
	for flag: String in changes:
		if flags.has_flag(flag):
			points += int(changes[flag])
	return clampi(points, MIN_SCORE, MAX_SCORE)


static func half_hearts(points: int) -> int:
	return floori(float(clampi(points, MIN_SCORE, MAX_SCORE)) / POINTS_PER_HALF_HEART)


static func is_friend(points: int) -> bool:
	return points > FRIEND_INFLUENCE_THRESHOLD
