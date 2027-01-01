extends RefCounted

const DEFAULT_RATE := 10.0


static func valid_rate(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0


static func rate(trainer: Dictionary) -> float:
	var value: Variant = trainer.get("payout_rate", DEFAULT_RATE)
	return float(value) if valid_rate(value) else DEFAULT_RATE


static func for_team(trainer: Dictionary, team: Array[Dictionary]) -> int:
	var highest_level := 0
	var total_levels := 0
	for member in team:
		var level := int(member.level)
		highest_level = maxi(highest_level, level)
		total_levels += level
	return calculate_payout(rate(trainer), highest_level, total_levels)


static func calculate_payout(rate: float, highest_level: int, total_levels: int) -> int:
	return roundi(rate * (
		0.8 * highest_level +
		0.2 * total_levels
	))
