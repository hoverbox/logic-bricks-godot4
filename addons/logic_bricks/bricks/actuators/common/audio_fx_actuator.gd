@tool

extends "res://addons/logic_bricks/core/logic_brick.gd"

## Audio FX Actuator - Add, remove, or clear effects on a named sound.
## Works with the 2D Audio and 3D Audio bricks: give those a Sound Name
## (for example Footsteps), then use that name here.
##
## Godot can only put effects on buses, so each Sound Name has its own bus
## ("Sound: Footsteps", see core/sound_bus_helper.gd). Effects added by this
## brick are tagged with metadata ("lb_fx") so it can find, fade, and remove
## its own effects.

const SoundBusHelper = preload("res://addons/logic_bricks/core/sound_bus_helper.gd")


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Audio FX"


func get_brick_info() -> Dictionary:
	return {
		"class": "AudioFXActuator",
		"name": "Audio FX",
		"type": "actuator",
		"category": "Audio",
		"description": "Add, remove, or clear effects (muffle, reverb, echo, radio...) on a named sound from the 2D/3D Audio bricks.",
		"menu_order": 40,
		"aliases": []
	}


func _initialize_properties() -> void:
	properties = {
		"mode": "add",              # add, remove, clear_all
		"sound_name": "",           # Sound Name set on 2D/3D Audio bricks
		"effect": "muffle",         # muffle, reverb, pitch_shift, distortion, echo, radio, chorus, phaser
		"cutoff_hz": 800.0,         # Muffle
		"room_size": 0.8,           # Reverb
		"wet": 0.4,                 # Reverb, Chorus
		"pitch_scale": 0.7,         # Pitch Shift
		"drive": 0.5,               # Distortion
		"delay_ms": 300.0,          # Echo
		"feedback": 0.4,            # Echo
		"low_cut_hz": 400.0,        # Radio
		"high_cut_hz": 3000.0,      # Radio
		"depth": 0.7,               # Phaser
		"rate_hz": 0.5,             # Phaser
		"fade_time": 0.5,           # Seconds to fade the effect in / out
		"keep_after_exit": false,   # Leave the effect on after this node leaves the scene
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "mode",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Add,Remove,Clear All",
			"default": "add"
		},
		{
			"name": "sound_name", "required": true, "required_label": "a sound name",
			"type": TYPE_STRING,
			"default": ""
		},
		{
			"name": "effect",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "Muffle,Reverb,Pitch Shift,Distortion,Echo,Radio,Chorus,Phaser",
			"default": "muffle"
		},
		{
			"name": "cutoff_hz",
			"type": TYPE_FLOAT,
			"default": 800.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "100,20000,10"
		},
		{
			"name": "room_size",
			"type": TYPE_FLOAT,
			"default": 0.8,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,1.0,0.01"
		},
		{
			"name": "wet",
			"type": TYPE_FLOAT,
			"default": 0.4,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,1.0,0.01"
		},
		{
			"name": "pitch_scale",
			"type": TYPE_FLOAT,
			"default": 0.7,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.25,2.0,0.01"
		},
		{
			"name": "drive",
			"type": TYPE_FLOAT,
			"default": 0.5,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,1.0,0.01"
		},
		{
			"name": "delay_ms",
			"type": TYPE_FLOAT,
			"default": 300.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "20,1500,10"
		},
		{
			"name": "feedback",
			"type": TYPE_FLOAT,
			"default": 0.4,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,0.9,0.01"
		},
		{
			"name": "low_cut_hz",
			"type": TYPE_FLOAT,
			"default": 400.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "20,2000,10"
		},
		{
			"name": "high_cut_hz",
			"type": TYPE_FLOAT,
			"default": 3000.0,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "1000,10000,10"
		},
		{
			"name": "depth",
			"type": TYPE_FLOAT,
			"default": 0.7,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.1,4.0,0.01"
		},
		{
			"name": "rate_hz",
			"type": TYPE_FLOAT,
			"default": 0.5,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.01,10.0,0.01"
		},
		{
			"name": "fade_time",
			"type": TYPE_FLOAT,
			"default": 0.5,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.0,10.0,0.05"
		},
		{
			"name": "keep_after_exit",
			"type": TYPE_BOOL,
			"default": false
		},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Adds effects to a sound played by the 2D Audio or 3D Audio bricks.\nGive those bricks a Sound Name (for example Footsteps), then type the same name here.\nEffects fade in and out smoothly and can be added before or while the sound plays.",
		"mode": "Add: put the effect on the sound (or update it if it is already there).\nRemove: fade the effect out and take it off.\nClear All: remove every effect from the sound.",
		"sound_name": "The Sound Name typed on the 2D Audio or 3D Audio bricks.\nEvery audio brick with this name gets the effect.",
		"effect": "Muffle: underwater, pause menus, ringing ears, sounds behind a wall.\nReverb: caves, halls, bathrooms.\nPitch Shift: slow motion or chipmunk voices without changing speed.\nDistortion: low health, damage, a broken speaker.\nEcho: canyons and big empty spaces.\nRadio: walkie-talkies, phones, intercoms.\nChorus: dreamy or magical sounds.\nPhaser: dazed, sci-fi, or swirling sounds.",
		"cutoff_hz": "How muffled the sound gets. Sounds above this pitch are removed.\nLower = more muffled. 500-1000 sounds underwater.",
		"room_size": "How big the room sounds. 0 = small closet, 1 = huge cathedral.",
		"wet": "How much of the effect you hear mixed in with the normal sound.\n0 = none, 1 = as strong as possible.",
		"pitch_scale": "New pitch. 1.0 = normal, below 1 = deeper, above 1 = higher.\nUnlike the Pitch field on the audio bricks, this does not change the playback speed.",
		"drive": "How crunchy the distortion is. 0 = clean, 1 = very distorted.",
		"delay_ms": "Time between each echo in milliseconds. 1000 ms = 1 second.",
		"feedback": "How much each echo repeats. 0 = one echo, higher = echoes keep bouncing.",
		"low_cut_hz": "Radio: removes deep sounds below this pitch. Higher = thinner, tinnier sound.",
		"high_cut_hz": "Radio: removes bright sounds above this pitch. Lower = more muffled, cheaper speaker.",
		"depth": "How strong the phaser sweep is.",
		"rate_hz": "How fast the phaser sweeps, in sweeps per second.",
		"fade_time": "Seconds to fade the effect in (Add) or out (Remove). 0 = instant.",
		"keep_after_exit": "Off: the effect is removed automatically when this node leaves the scene (for example when the level changes).\nOn: the effect stays until a Remove or Clear All brick takes it off.",
	}


## Which effect setting fields belong to each effect.
const EFFECT_FIELDS := {
	"muffle": ["cutoff_hz"],
	"reverb": ["room_size", "wet"],
	"pitch_shift": ["pitch_scale"],
	"distortion": ["drive"],
	"echo": ["delay_ms", "feedback"],
	"radio": ["low_cut_hz", "high_cut_hz"],
	"chorus": ["wet"],
	"phaser": ["depth", "rate_hz"],
}


func _norm(value) -> String:
	return str(value).strip_edges().to_lower().replace(" ", "_")


func get_field_visibility_rules(_context_node: Node) -> Dictionary:
	var shown := {}
	var mode := _norm(properties.get("mode", "add"))
	var effect := _norm(properties.get("effect", "muffle"))
	var is_add := mode == "add"
	var is_clear := mode == "clear_all"
	var effect_fields: Array = EFFECT_FIELDS.get(effect, [])
	for field in ["cutoff_hz", "room_size", "wet", "pitch_scale", "drive", "delay_ms", "feedback", "low_cut_hz", "high_cut_hz", "depth", "rate_hz"]:
		shown[field] = is_add and effect_fields.has(field)
	shown["effect"] = not is_clear
	shown["fade_time"] = not is_clear
	shown["keep_after_exit"] = is_add
	return shown


## The effect settings as generated code: {"part:property": value}.
## "part" is the index of the effect inside the group (Radio uses two filters).
func _effect_values(effect: String) -> Array[String]:
	var values: Array[String] = []
	match effect:
		"muffle":
			values.append("\"0:cutoff_hz\": %s" % _num("cutoff_hz", 800.0, 1))
		"reverb":
			values.append("\"0:room_size\": %s" % _num("room_size", 0.8, 2))
			values.append("\"0:wet\": %s" % _num("wet", 0.4, 2))
		"pitch_shift":
			values.append("\"0:pitch_scale\": %s" % _num("pitch_scale", 0.7, 2))
		"distortion":
			var drive := _num("drive", 0.5, 2)
			values.append("\"0:drive\": %s" % drive)
			# Distortion makes sounds louder; turn the output down as drive goes up.
			values.append("\"0:post_gain\": -8.0 * %s" % drive)
		"echo":
			var delay_ms := _num("delay_ms", 300.0, 1)
			values.append("\"0:tap1_delay_ms\": %s" % delay_ms)
			values.append("\"0:feedback_delay_ms\": %s" % delay_ms)
			values.append("\"0:tap1_level_db\": -6.0")
			values.append("\"0:feedback_level_db\": linear_to_db(maxf(%s, 0.001))" % _num("feedback", 0.4, 2))
		"radio":
			values.append("\"0:cutoff_hz\": %s" % _num("low_cut_hz", 400.0, 1))
			values.append("\"1:cutoff_hz\": %s" % _num("high_cut_hz", 3000.0, 1))
		"chorus":
			values.append("\"0:wet\": %s" % _num("wet", 0.4, 2))
		"phaser":
			values.append("\"0:depth\": %s" % _num("depth", 0.7, 2))
			values.append("\"0:rate_hz\": %s" % _num("rate_hz", 0.5, 2))
	return values


func generate_code(_node: Node, _chain_name: String) -> Dictionary:
	var mode := _norm(properties.get("mode", "add"))
	var effect := _norm(properties.get("effect", "muffle"))
	if not EFFECT_FIELDS.has(effect):
		effect = "muffle"
	var sound_name := str(properties.get("sound_name", "")).strip_edges()
	if sound_name.is_empty():
		return {"actuator_code": "push_warning(\"Audio FX: No Sound Name set - type the Sound Name used on a 2D/3D Audio brick\")"}
	var sound_code := "\"%s\"" % _gd_string(sound_name)
	var fade_time := _num("fade_time", 0.5, 2)
	var keep_after_exit := bool(properties.get("keep_after_exit", false))
	var effect_label := effect.capitalize()

	var code_lines: Array[String] = []
	match mode:
		"remove":
			code_lines.append("# Audio FX - Remove %s from the %s sound" % [effect_label, sound_name])
			code_lines.append("_lb_audio_fx_remove(%s, \"%s\", %s)" % [sound_code, effect, fade_time])
		"clear_all":
			code_lines.append("# Audio FX - Remove all effects from the %s sound" % sound_name)
			code_lines.append("_lb_audio_fx_clear(%s)" % sound_code)
		_:
			code_lines.append("# Audio FX - Add %s to the %s sound" % [effect_label, sound_name])
			code_lines.append("_lb_audio_fx_add(%s, \"%s\", {%s}, %s, %s)" % [
				sound_code, effect, ", ".join(_effect_values(effect)), fade_time,
				str(keep_after_exit).to_lower()
			])

	return {
		"actuator_code": "\n".join(code_lines),
		"ready_code": ["if not tree_exiting.is_connected(_lb_audio_fx_on_exit): tree_exiting.connect(_lb_audio_fx_on_exit)"],
		"methods": _helper_methods(),
	}


## Shared runtime helpers. The text is identical for every Audio FX brick, so the
## manager writes each one into the generated script only once.
func _helper_methods() -> Array[String]:
	var methods: Array[String] = [SoundBusHelper.helper_method()]

	methods.append('''
## Audio FX: the effects Logic Bricks added to a bus for one effect, in order.
func _lb_audio_fx_find(bus_index: int, fx_name: String) -> Array:
	var parts: Array = []
	for i in AudioServer.get_bus_effect_count(bus_index):
		var fx: AudioEffect = AudioServer.get_bus_effect(bus_index, i)
		if fx and str(fx.get_meta("lb_fx", "")) == fx_name:
			parts.append(fx)
	parts.sort_custom(func(a, b): return int(a.get_meta("lb_fx_part", 0)) < int(b.get_meta("lb_fx_part", 0)))
	return parts
'''.strip_edges())

	methods.append('''
## Audio FX: build the Godot effect(s) for an effect name.
func _lb_audio_fx_build(fx_name: String) -> Array:
	match fx_name:
		"muffle":
			return [AudioEffectLowPassFilter.new()]
		"reverb":
			return [AudioEffectReverb.new()]
		"pitch_shift":
			return [AudioEffectPitchShift.new()]
		"distortion":
			var distortion := AudioEffectDistortion.new()
			distortion.mode = AudioEffectDistortion.MODE_OVERDRIVE
			return [distortion]
		"echo":
			var delay := AudioEffectDelay.new()
			delay.tap2_active = false
			delay.feedback_active = true
			return [delay]
		"radio":
			return [AudioEffectHighPassFilter.new(), AudioEffectLowPassFilter.new()]
		"chorus":
			return [AudioEffectChorus.new()]
		"phaser":
			return [AudioEffectPhaser.new()]
	return []
'''.strip_edges())

	methods.append('''
## Audio FX: settings where each effect sounds "off". Fades go to and from these.
func _lb_audio_fx_neutral(fx_name: String) -> Dictionary:
	match fx_name:
		"muffle":
			return {"0:cutoff_hz": 20000.0}
		"reverb":
			return {"0:wet": 0.0}
		"pitch_shift":
			return {"0:pitch_scale": 1.0}
		"distortion":
			return {"0:drive": 0.0, "0:post_gain": 0.0}
		"echo":
			return {"0:tap1_level_db": -60.0, "0:feedback_level_db": -60.0}
		"radio":
			return {"0:cutoff_hz": 10.0, "1:cutoff_hz": 20000.0}
		"chorus":
			return {"0:wet": 0.0}
		"phaser":
			return {"0:depth": 0.1}
	return {}
'''.strip_edges())

	methods.append('''
## Audio FX: write {"part:property": value} settings onto the effect(s).
func _lb_audio_fx_set(parts: Array, values: Dictionary) -> void:
	for key in values:
		var split := str(key).split(":")
		var part := int(split[0])
		if part < parts.size():
			parts[part].set(split[1], values[key])
'''.strip_edges())

	methods.append('''
## Audio FX: true while a fade started by any Audio FX brick is still running.
func _lb_audio_fx_is_fading(parts: Array) -> bool:
	if not parts[0].has_meta("lb_fx_tween"):
		return false
	var tween = parts[0].get_meta("lb_fx_tween")
	return tween is Tween and tween.is_valid()
'''.strip_edges())

	methods.append('''
## Audio FX: stop a running fade.
func _lb_audio_fx_stop_fade(parts: Array) -> void:
	if _lb_audio_fx_is_fading(parts):
		parts[0].get_meta("lb_fx_tween").kill()
	parts[0].remove_meta("lb_fx_tween")
'''.strip_edges())

	methods.append('''
## Audio FX: fade effect settings to new values. Keeps running while the game is
## paused or slowed down, so it works for pause menus and slow motion.
func _lb_audio_fx_fade(parts: Array, targets: Dictionary, fade_time: float) -> Tween:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ignore_time_scale(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.tween_interval(fade_time)
	for key in targets:
		var split := str(key).split(":")
		var part := int(split[0])
		if part < parts.size():
			tween.tween_property(parts[part], NodePath(split[1]), float(targets[key]), fade_time)
	parts[0].set_meta("lb_fx_tween", tween)
	return tween
'''.strip_edges())

	methods.append('''
## Audio FX: take effect(s) off whichever bus they are on.
func _lb_audio_fx_delete(parts: Array) -> void:
	for bus_index in AudioServer.bus_count:
		for i in range(AudioServer.get_bus_effect_count(bus_index) - 1, -1, -1):
			if parts.has(AudioServer.get_bus_effect(bus_index, i)):
				AudioServer.remove_bus_effect(bus_index, i)
'''.strip_edges())

	methods.append('''
## Audio FX: add an effect to a bus, or update it if it is already there.
func _lb_audio_fx_add(sound_name: String, fx_name: String, values: Dictionary, fade_time: float, keep_after_exit: bool) -> void:
	var bus_index := AudioServer.get_bus_index(_lb_sound_bus(sound_name))
	var neutral := _lb_audio_fx_neutral(fx_name)
	var parts := _lb_audio_fx_find(bus_index, fx_name)
	if parts.is_empty():
		parts = _lb_audio_fx_build(fx_name)
		if parts.is_empty():
			return
		for i in parts.size():
			parts[i].set_meta("lb_fx", fx_name)
			parts[i].set_meta("lb_fx_part", i)
			AudioServer.add_bus_effect(bus_index, parts[i])
		_lb_audio_fx_set(parts, values)
		_lb_audio_fx_set(parts, neutral)
		parts[0].set_meta("lb_fx_state", "off")
	for fx in parts:
		fx.set_meta("lb_fx_owner", 0 if keep_after_exit else get_instance_id())
	var state := str(parts[0].get_meta("lb_fx_state", "on"))
	if state == "fading_in" and _lb_audio_fx_is_fading(parts):
		return
	if state == "on" or state == "fading_in":
		# Already on: keep settings up to date (so variables can drive them).
		parts[0].set_meta("lb_fx_state", "on")
		_lb_audio_fx_set(parts, values)
		return
	# Off, or fading out: fade (back) in.
	_lb_audio_fx_stop_fade(parts)
	if fade_time <= 0.0:
		_lb_audio_fx_set(parts, values)
		parts[0].set_meta("lb_fx_state", "on")
		return
	var faded := {}
	var instant := {}
	for key in values:
		if neutral.has(key):
			faded[key] = values[key]
		else:
			instant[key] = values[key]
	_lb_audio_fx_set(parts, instant)
	parts[0].set_meta("lb_fx_state", "fading_in")
	var tween := _lb_audio_fx_fade(parts, faded, fade_time)
	tween.finished.connect(func():
		if str(parts[0].get_meta("lb_fx_state", "")) == "fading_in":
			parts[0].set_meta("lb_fx_state", "on"))
'''.strip_edges())

	methods.append('''
## Audio FX: fade an effect out, then take it off the bus.
func _lb_audio_fx_remove(sound_name: String, fx_name: String, fade_time: float) -> void:
	var bus_index := AudioServer.get_bus_index(_lb_sound_bus(sound_name))
	var parts := _lb_audio_fx_find(bus_index, fx_name)
	if parts.is_empty():
		return
	if str(parts[0].get_meta("lb_fx_state", "")) == "fading_out" and _lb_audio_fx_is_fading(parts):
		return
	_lb_audio_fx_stop_fade(parts)
	if fade_time <= 0.0:
		_lb_audio_fx_delete(parts)
		return
	parts[0].set_meta("lb_fx_state", "fading_out")
	var tween := _lb_audio_fx_fade(parts, _lb_audio_fx_neutral(fx_name), fade_time)
	tween.finished.connect(func():
		if str(parts[0].get_meta("lb_fx_state", "")) == "fading_out":
			_lb_audio_fx_delete(parts))
'''.strip_edges())

	methods.append('''
## Audio FX: remove every effect Audio FX added to a named sound.
func _lb_audio_fx_clear(sound_name: String) -> void:
	var bus_index := AudioServer.get_bus_index(_lb_sound_bus(sound_name))
	for i in range(AudioServer.get_bus_effect_count(bus_index) - 1, -1, -1):
		var fx: AudioEffect = AudioServer.get_bus_effect(bus_index, i)
		if fx and fx.has_meta("lb_fx"):
			if fx.has_meta("lb_fx_tween"):
				var tween = fx.get_meta("lb_fx_tween")
				if tween is Tween and tween.is_valid():
					tween.kill()
			fx.set_meta("lb_fx_state", "removed")
			AudioServer.remove_bus_effect(bus_index, i)
'''.strip_edges())

	methods.append('''
## Audio FX: when this node leaves the scene, remove the effects it added
## (unless Keep After Exit was on), so effects don't leak into the next level.
func _lb_audio_fx_on_exit() -> void:
	var my_id := get_instance_id()
	for bus_index in AudioServer.bus_count:
		for i in range(AudioServer.get_bus_effect_count(bus_index) - 1, -1, -1):
			var fx: AudioEffect = AudioServer.get_bus_effect(bus_index, i)
			if fx and fx.has_meta("lb_fx") and int(fx.get_meta("lb_fx_owner", 0)) == my_id:
				fx.set_meta("lb_fx_state", "removed")
				AudioServer.remove_bus_effect(bus_index, i)
'''.strip_edges())

	return methods
