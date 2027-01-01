extends RefCounted

static func level_threshold(level: int) -> int:
	return level * level * level


static func share(total: int, count: int, index: int) -> int:
	@warning_ignore("integer_division")
	return total / count + int(index < total % count)
