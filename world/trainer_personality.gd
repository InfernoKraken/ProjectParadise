extends RefCounted

const DEFAULT := "Random"
const OPTIONS := [DEFAULT, "Red", "Green", "Blue", "Yellow"]


static func resolve(authored: String, npc_key: String, save_seed: int) -> String:
	if authored != DEFAULT and authored in OPTIONS:
		return authored
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [save_seed, npc_key])
	return OPTIONS[rng.randi_range(1, OPTIONS.size() - 1)]
