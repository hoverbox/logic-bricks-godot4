extends RefCounted

## Status effects used by the Status Effect action and trigger, and by
## Character Physics and Vehicle Physics: speed boots, freeze spells, boost
## pads, mini-turbos, getting hit.
##
## Effects: speed_up, slow_down, stunned, invincible. Each has a strength and a
## time left, kept as metadata on the node that has it, so any brick on that
## node (and other nodes) can read it.
##
##     speed_up    Character/Vehicle Physics move x (1 + strength) as fast.
##     slow_down   Character/Vehicle Physics move x (1 - strength) as fast.
##     stunned     No moving under its own control (a vehicle's mesh spins).
##                 Ends a speed_up.
##     invincible  Slow Down and Stunned can't be applied; starting it removes them.
##
## Generated scripts use this file as:
##     const LBStatus = preload("res://addons/logic_bricks/runtime/status_effect.gd")
##     LBStatus.apply(self, "speed_up", 1.5, 0.5, "refresh")
##
## Time is counted in physics ticks, so effects pause with the game and run the
## same in every test. An effect that ran out is noticed the next time any
## brick looks at it (update() just looks every frame).

const META := "_lb_status"              # {effect: {"end": s, "duration": s, "strength": x}}
const ENDED_META := "_lb_status_ended"  # {effect: number of times it has ended}
const STARTED_META := "_lb_status_started"  # {effect: number of times it has started}

const EFFECTS := ["speed_up", "slow_down", "stunned", "invincible"]
const BLOCKED_BY_INVINCIBLE := ["slow_down", "stunned"]
## Earlier names still work.
const ALIASES := {"boost": "speed_up", "slow": "slow_down", "spin_out": "stunned", "stun": "stunned"}


static func effect_key(effect: String) -> String:
	var key := effect.strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	return str(ALIASES.get(key, key))


## The status clock in seconds (physics ticks / ticks per second).
static func now() -> float:
	return float(Engine.get_physics_frames()) / float(maxi(1, Engine.physics_ticks_per_second))


static func _effects(node: Object) -> Dictionary:
	if node == null:
		return {}
	if not node.has_meta(META):
		node.set_meta(META, {})
	var fx: Dictionary = node.get_meta(META)
	var t := now()
	for effect in fx.keys():
		if float(fx[effect].get("end", 0.0)) <= t:
			fx.erase(effect)
			_bump(node, ENDED_META, effect)
	return fx


static func _bump(node: Object, meta_name: String, effect: String) -> void:
	var counts: Dictionary = node.get_meta(meta_name) if node.has_meta(meta_name) else {}
	counts[effect] = int(counts.get(effect, 0)) + 1
	node.set_meta(meta_name, counts)


## Start an effect. if_active: "replace" = the new strength and time,
## "refresh" = start the time again and keep the stronger strength.
## Returns false when it was blocked (Slow or Spin Out while Invincible).
static func apply(node: Object, effect: String, duration: float, strength: float = 1.0, if_active: String = "refresh") -> bool:
	if not is_instance_valid(node):
		return false
	effect = effect_key(effect)
	if not EFFECTS.has(effect):
		push_warning("Status Effect: unknown effect '%s'. Use Speed Up, Slow Down, Stunned or Invincible." % effect)
		return false
	if BLOCKED_BY_INVINCIBLE.has(effect) and is_active(node, "invincible"):
		return false
	var fx := _effects(node)
	var duration_s := maxf(0.0, duration)
	if fx.has(effect):
		var current: Dictionary = fx[effect]
		if effect_key(if_active) == "replace":
			current["strength"] = strength
			current["end"] = now() + duration_s
			current["duration"] = duration_s
		else:
			current["strength"] = maxf(float(current.get("strength", 0.0)), strength)
			current["end"] = maxf(float(current.get("end", 0.0)), now() + duration_s)
			current["duration"] = maxf(float(current.get("duration", 0.0)), duration_s)
	elif duration_s > 0.0:
		fx[effect] = {"end": now() + duration_s, "duration": duration_s, "strength": strength}
		_bump(node, STARTED_META, effect)
	match effect:
		"invincible":
			for blocked in BLOCKED_BY_INVINCIBLE:
				remove(node, blocked)
		"stunned":
			remove(node, "speed_up")
	return true


static func remove(node: Object, effect: String) -> void:
	effect = effect_key(effect)
	var fx := _effects(node)
	if fx.has(effect):
		fx.erase(effect)
		_bump(node, ENDED_META, effect)


static func clear(node: Object) -> void:
	for effect in _effects(node).keys():
		remove(node, effect)


static func is_active(node: Object, effect: String) -> bool:
	return is_instance_valid(node) and _effects(node).has(effect_key(effect))


static func strength(node: Object, effect: String, fallback: float = 0.0) -> float:
	var fx := _effects(node)
	var key := effect_key(effect)
	return float(fx[key].get("strength", fallback)) if fx.has(key) else fallback


static func time_left(node: Object, effect: String) -> float:
	var fx := _effects(node)
	var key := effect_key(effect)
	return maxf(0.0, float(fx[key].get("end", 0.0)) - now()) if fx.has(key) else 0.0


## How many times the effect has started / ended on this node. Triggers
## compare these with the last value they saw, so a start or end is reported
## once even when it happens between two checks.
static func started_count(node: Object, effect: String) -> int:
	var counts: Dictionary = node.get_meta(STARTED_META) if is_instance_valid(node) and node.has_meta(STARTED_META) else {}
	return int(counts.get(effect_key(effect), 0))


static func ended_count(node: Object, effect: String) -> int:
	var counts: Dictionary = node.get_meta(ENDED_META) if is_instance_valid(node) and node.has_meta(ENDED_META) else {}
	return int(counts.get(effect_key(effect), 0))


## Notice effects that ran out (reading any effect does this too).
static func update(node: Object, _delta: float = 0.0) -> void:
	if is_instance_valid(node) and node.has_meta(META):
		_effects(node)


## How fast this node should move because of its effects: 0 while stunned,
## 1 + Speed Up strength, x (1 - Slow Down strength).
static func speed_multiplier(node: Object) -> float:
	if not is_instance_valid(node) or not node.has_meta(META):
		return 1.0
	if is_active(node, "stunned"):
		return 0.0
	var m := 1.0
	if is_active(node, "speed_up"):
		m *= 1.0 + strength(node, "speed_up")
	if is_active(node, "slow_down"):
		m *= maxf(0.0, 1.0 - strength(node, "slow_down"))
	return m
