extends RefCounted

const DAILY_LIMIT := 2
const Reputation := preload("npc_reputation.gd")
const GIFT_COOLDOWN_RESPONSE := "I've already received two gifts today. Try again tomorrow."
const BATTLE_COOLDOWN_RESPONSE := "We've already battled twice today. Try again tomorrow."
const RESPONSES := {
	"Red": ["Interesting! I could do something with this.", "What exactly am I supposed to do with this?"],
	"Green": ["You thought of me? How sweet!", "Well, it's the thought that counts."],
	"Blue": ["This will come in handy. Thank you.", "I'm not sure where I'll put this."],
	"Yellow": ["Hey, that's pretty neat!", "Uh, thanks. I guess?"],
}

var recipients: Dictionary = {}


func influence_for(recipient: String) -> int:
	return int(recipients.get(recipient, {}).get("influence", 0))


func gifts_remaining(recipient: String, day: int) -> int:
	return _remaining(recipient, day, "last_gift_day")


func battles_remaining(recipient: String, day: int) -> int:
	return _remaining(recipient, day, "last_battle_day")


func _remaining(recipient: String, day: int, field: String) -> int:
	var last: Dictionary = recipients.get(recipient, {}).get(field, {})
	return DAILY_LIMIT - int(last.get("count", 0)) if last.get("day", -1) == day else DAILY_LIMIT


func _record_interaction(recipient: String, day: int, field: String) -> void:
	var state: Dictionary = recipients.get(recipient, {})
	state[field] = {"day": day, "count": mini(DAILY_LIMIT, DAILY_LIMIT - _remaining(recipient, day, field) + 1)}
	recipients[recipient] = state


func record_battle(recipient: String, day: int) -> void:
	_record_interaction(recipient, day, "last_battle_day")


func _add_influence(recipient: String, points: int) -> void:
	var state: Dictionary = recipients.get(recipient, {})
	state["influence"] = clampi(influence_for(recipient) + points, -Reputation.MAX_SCORE, Reputation.MAX_SCORE)
	recipients[recipient] = state


func reward_win(recipient: String, personality: String) -> void:
	_add_influence(recipient, 10 if _personality(personality) == "Yellow" else 5)


func penalize_shortfall(recipient: String) -> void:
	_add_influence(recipient, -2)


func give(inventory: RefCounted, item_id: String, personality: String, recipient: String, day: int) -> Dictionary:
	if gifts_remaining(recipient, day) == 0:
		return {"points": 0, "response": GIFT_COOLDOWN_RESPONSE}
	var item: Variant = inventory.catalog.get(item_id)
	if not item is Dictionary or not item.get("gift_tags") is Array or not inventory.try_take_items({item_id: 1}):
		return {"points": 0, "response": "That gift is no longer in your Bag."}
	personality = _personality(personality)
	var matched: bool = personality in item.gift_tags
	var preferred_points := 5 if personality == "Yellow" else 10
	var points := preferred_points if matched else 2
	_record_interaction(recipient, day, "last_gift_day")
	_add_influence(recipient, points)
	return {"points": points, "response": RESPONSES[personality][0 if matched else 1]}


func _personality(value: String) -> String:
	return value if value in RESPONSES else "Yellow"


func restore(saved: Variant) -> void:
	recipients.clear()
	if not saved is Dictionary:
		return
	for key: String in saved:
		var state: Variant = saved[key]
		if not state is Dictionary:
			continue
		var restored := {"influence": clampi(int(state.get("influence", 0)), -Reputation.MAX_SCORE, Reputation.MAX_SCORE)}
		for field in ["last_gift_day", "last_battle_day"]:
			var last: Variant = state.get(field)
			if last is Dictionary:
				restored[field] = {"day": int(last.get("day", -1)), "count": clampi(int(last.get("count", 0)), 0, DAILY_LIMIT)}
		recipients[key] = restored
