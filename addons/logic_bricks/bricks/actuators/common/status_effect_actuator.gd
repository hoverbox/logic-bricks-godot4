@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Status Effect Action - gives a node Speed Up, Slow Down, Stunned or
## Invincible for a while, or takes effects away. Character Physics and Vehicle
## Physics react to them; anything else can react through the Status Effect
## trigger. Speed boots, freeze spells, boost pads, getting hit.
## The work is done by runtime/status_effect.gd (LBStatus).

const RUNTIME_CONST := "const LBStatus = preload(\"res://addons/logic_bricks/runtime/status_effect.gd\")"
const SIGNALS_CONST := "const LBSignals = preload(\"res://addons/logic_bricks/runtime/signals.gd\")"


func get_brick_info() -> Dictionary:
	return {
		"class": "StatusEffectActuator",
		"name": "Status Effect",
		"type": "actuator",
		"category": "Game Feel",
		"description": "Speed Up, Slow Down, Stunned or Invincible for a while (power-ups, freeze spells, getting hit).",
		"menu_order": 20,
		"domain": "common",
	}


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Status Effect"


func _initialize_properties() -> void:
	properties = {
		"action": "apply",          # apply, remove, clear_all
		"effect": "speed_up",       # speed_up, slow_down, stunned, invincible
		"duration": "1.5",
		"strength": "0.5",
		"if_already_active": "refresh",  # refresh, replace
		"target": "self",           # self, last_collided, last_signal_sender, lock_on_target
	}


func get_property_definitions() -> Array:
	return [
		{"name": "action", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Apply,Remove,Clear All", "default": "apply"},
		{"name": "effect", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Speed Up:speed_up,Slow Down:slow_down,Stunned:stunned,Invincible:invincible", "default": "speed_up", "visible_if": {"action": ["apply", "remove"]}},
		{"name": "duration", "type": TYPE_STRING, "default": "1.5", "visible_if": {"action": "apply"}},
		{"name": "strength", "type": TYPE_STRING, "default": "0.5", "visible_if": {"action": "apply"}},
		{"name": "if_already_active", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Refresh,Replace", "default": "refresh", "visible_if": {"action": "apply"}},
		{"name": "target", "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM, "hint_string": "Self,Last Collided,Last Signal Sender,Lock-On Target", "default": "self"},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Gives Speed Up, Slow Down, Stunned or Invincible for a while, or takes it away.\nCharacter Physics and Vehicle Physics react by themselves. Check effects with the Status Effect trigger (e.g. flash while Invincible).\nSpeed boots: Collision (group boots) -> Status Effect (Speed Up).\nGetting hit: Signal Receive (hit) -> Status Effect (Stunned).",
		"action": "Apply: start the effect.\nRemove: end one effect now.\nClear All: end every effect.",
		"effect": "Speed Up: moves faster (Strength 0.5 = 50% faster). A vehicle also speeds up hard.\nSlow Down: moves slower (Strength 0.5 = half speed).\nStunned: can't move by itself (a vehicle's mesh spins). Ends Speed Up.\nInvincible: Slow Down and Stunned can't be applied, and starting it ends them.",
		"duration": "Seconds the effect lasts.",
		"strength": "How strong it is. Speed Up and Slow Down use it as a fraction of normal speed.",
		"if_already_active": "Refresh: start the time again and keep the stronger strength.\nReplace: use the new strength and time.",
		"target": "Who gets the effect.\nSelf: this node.\nLast Collided: what this node last touched (Collision trigger), e.g. a trap slowing whoever stepped on it.\nLast Signal Sender: the node that sent the last signal this node received.\nLock-On Target: this node's Lock-On target.",
	}


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var action := str(properties.get("action", "apply")).to_lower().replace(" ", "_")
	var effect := str(properties.get("effect", "speed_up")).to_lower().replace(" ", "_").replace("-", "_")
	var if_active := str(properties.get("if_already_active", "refresh")).to_lower()
	var target_mode := str(properties.get("target", "self")).to_lower().replace(" ", "_").replace("-", "_")
	var member_vars: Array[String] = [RUNTIME_CONST]
	var target := "self"
	match target_mode:
		"last_collided":
			member_vars.append(SIGNALS_CONST)
			target = "LBSignals.last_collided(self)"
		"last_signal_sender":
			member_vars.append(SIGNALS_CONST)
			target = "LBSignals.last_sender(self)"
		"lock_on_target":
			member_vars.append(SIGNALS_CONST)
			target = "LBSignals.lock_on_target(self)"
	var code_lines: Array[String] = ["# Status Effect", "var _status_target = %s" % target, "if is_instance_valid(_status_target):"]
	match action:
		"remove":
			code_lines.append("\tLBStatus.remove(_status_target, \"%s\")" % _gd_string(effect))
		"clear_all":
			code_lines.append("\tLBStatus.clear(_status_target)")
		_:
			code_lines.append("\tLBStatus.apply(_status_target, \"%s\", %s, %s, \"%s\")" % [_gd_string(effect), _num("duration", 1.5), _num("strength", 0.5), _gd_string(if_active)])
	return {
		"actuator_code": "\n".join(code_lines),
		"member_vars": member_vars,
	}
