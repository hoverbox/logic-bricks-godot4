@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"

## Dialog Actuator - plays a conversation one line at a time.
##
## Each line says which dialog box shows it (for example NPCDialog or
## PlayerDialog), who is talking, the text, and an optional portrait. Every time
## this action runs, the next line shows. A line can let the player pick a
## response; each response says which line comes next, so conversations branch.
## Made for UI Builder's Dialogue Box template: inside a box it uses the pieces
## named DialogueText, SpeakerName and Portrait. The work is done by
## res://addons/logic_bricks/runtime/dialog.gd.

const RUNTIME_CONST := "const LBDialog = preload(\"res://addons/logic_bricks/runtime/dialog.gd\")"


func _init() -> void:
	super._init()
	brick_type = BrickType.ACTUATOR
	brick_name = "Dialog"


func get_brick_info() -> Dictionary:
	return {
		"class": "DialogActuator",
		"name": "Dialog",
		"type": "actuator",
		"category": "Player Systems",
		"description": "Plays a conversation one line at a time in one or more dialog boxes, with optional player responses.",
		"menu_order": 20,
		"domain": "common"
	}


func _initialize_properties() -> void:
	properties = {
		"lines": [],
		"typewriter": false,
		"letters_per_second": 40.0,
		"hide_other_boxes": true,
		"send_signal_at_start": "",
		"hide_boxes_at_end": true,
		"restart_at_end": true,
		"send_signal_at_end": "",
		"set_true_at_end": "",
	}


func get_property_definitions() -> Array:
	return [
		{
			"name": "lines", "type": TYPE_ARRAY, "default": [],
			"item_label": "Line",
			"item_default": {"box": "", "speaker": "", "text": "", "portrait": "", "goto": "", "has_responses": false, "answer_box": "", "responses": []},
			"item_copy_previous": ["box", "speaker", "portrait"],
			"item_index_refs": [{"key": "goto"}, {"list": "responses", "key": "goto"}],
			"item_fields": [
				{"key": "box", "row": 0, "width": 120, "placeholder": "Box, e.g. NPCDialog",
					"node_reference": true, "accepted_node_types": ["CanvasLayer", "Control"],
					"tooltip": "The dialog box that shows this line: the name of a UI Builder Dialogue Box in the level, such as NPCDialog."},
				{"key": "speaker", "row": 0, "width": 110, "placeholder": "Speaker (optional)",
					"tooltip": "Written into the box's SpeakerName. Leave empty to keep the name already there."},
				{"key": "text", "row": 1, "expand": true, "placeholder": "What they say",
					"tooltip": "The line of dialog."},
				{"key": "portrait", "row": 2, "expand": true, "placeholder": "Portrait image (optional)",
					"file_filters": "*.png,*.jpg,*.jpeg,*.webp,*.svg",
					"tooltip": "Shown in the box's Portrait. If the Portrait is a plain frame, the picture appears inside it."},
				{"key": "goto", "row": 2, "width": 52, "label": "Then", "placeholder": "next",
					"visible_if": {"has_responses": false},
					"tooltip": "Which line comes after this one: a line number, or end. Leave empty for the next line.\nUse it to finish a branch: the last line of an answer can jump back to the main conversation, or end it."},
				{"key": "has_responses", "row": 3, "kind": "check", "label": "Player responses",
					"tooltip": "After this line the player picks a response. Each response says which line comes next."},
				{"key": "answer_box", "row": 3, "width": 120, "label": "in", "placeholder": "same box",
					"node_reference": true, "accepted_node_types": ["CanvasLayer", "Control"],
					"visible_if": {"has_responses": true},
					"tooltip": "The box the responses appear in, usually PlayerDialog. The response buttons take the place of its DialogueText. Leave empty to show them in this line's box: the line shows first, and the next press replaces it with the responses."},
				{"key": "responses", "row": 4, "kind": "sublist", "visible_if": {"has_responses": true},
					"add_label": "+ Response", "max": 9,
					"item_default": {"text": "", "goto": ""},
					"fields": [
						{"key": "text", "expand": true, "placeholder": "What the player can answer"},
						{"key": "goto", "label": "→ line", "width": 52, "placeholder": "next",
							"tooltip": "The line to show when the player picks this response: a line number, or end. Leave empty for the next line."},
					]},
			],
		},
		{"name": "typewriter", "type": TYPE_BOOL, "default": false},
		{"name": "letters_per_second", "type": TYPE_FLOAT, "default": 40.0, "hint": PROPERTY_HINT_RANGE, "hint_string": "1,200,1",
			"visible_if": {"typewriter": true}},
		{"name": "hide_other_boxes", "type": TYPE_BOOL, "default": true},
		{"name": "send_signal_at_start", "type": TYPE_STRING, "default": "", "placeholder": "Signal name (optional)"},
		{"name": "_when_it_ends", "type": TYPE_NIL, "hint": 999, "hint_string": "When It Ends"},
		{"name": "hide_boxes_at_end", "type": TYPE_BOOL, "default": true},
		{"name": "restart_at_end", "type": TYPE_BOOL, "default": true},
		{"name": "send_signal_at_end", "type": TYPE_STRING, "default": "", "placeholder": "Signal name (optional)"},
		{"name": "set_true_at_end", "type": TYPE_STRING, "default": "", "variable_picker": true, "variable_types": ["bool"]},
	]


func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Plays a conversation. Every time this action runs, the next line shows, so connect a trigger that fires once per press, such as Button (Just Pressed) on NextButton or Input Map (Just Pressed).\nEach line picks its dialog box, so the NPC and the player can each have their own. Inside a box it fills DialogueText, SpeakerName and Portrait (UI Builder's Dialogue Box template).\nTick Player responses on a line to let the player answer; each response jumps to a line number, so the conversation can branch.",
		"lines": "The conversation, in order. Each line picks the box that shows it, who is talking, the text and an optional portrait.\nPlayer responses: the player picks an answer with the number keys, Up/Down and Enter, or the mouse. Each answer goes to a line number (or end).",
		"typewriter": "Type each line out letter by letter. Running the action while a line is typing shows the rest of it at once.",
		"letters_per_second": "Typing speed.",
		"hide_other_boxes": "Only the box of the current line is visible (and the box with the player's responses).",
		"send_signal_at_start": "Optional. Sends this signal when the conversation starts (the first line shows). Catch it with a Signal Receive trigger, for example to freeze the player: switch the player to a Talking state here, and back with Send Signal At End.",
		"hide_boxes_at_end": "Hide every box of this conversation after the last line.",
		"restart_at_end": "On: running the action again after the end starts the conversation over.\nOff: the conversation plays only once.",
		"send_signal_at_end": "Optional. Sends this signal when the conversation ends. Catch it with a Signal Receive trigger (for example to open a door or give an item).",
		"set_true_at_end": "Optional bool variable set to true when the conversation ends. A Variable trigger can react to it.",
	}


func get_configuration_warnings(node: Node = null) -> Array[String]:
	var warnings := super.get_configuration_warnings(node)
	if _clean_lines().is_empty():
		warnings.append("Add at least one line with a box name and text.")
		return warnings
	var saved := _saved_lines()
	var count := saved.size()
	for line in saved:
		if _is_blank(line):
			continue
		var n: int = line["number"]
		if str(line["box"]).is_empty():
			warnings.append("Line %d has no box name." % n)
		if line["has_responses"]:
			if line["responses"].is_empty():
				warnings.append("Line %d: add at least one response, or untick Player responses." % n)
			for r in line["responses"].size():
				var response: Dictionary = line["responses"][r]
				if str(response["text"]).strip_edges().is_empty():
					warnings.append("Line %d: response %d has no text." % [n, r + 1])
				if not _valid_goto(response["goto"], count):
					warnings.append("Line %d: response %d must go to a line number from 1 to %d, or end." % [n, r + 1, count])
		elif not _valid_goto(line["goto"], count):
			warnings.append("Line %d: Then must be a line number from 1 to %d, or end." % [n, count])
	var variable := str(properties.get("set_true_at_end", "")).strip_edges()
	if not variable.is_empty() and not variable.is_valid_identifier():
		warnings.append("'%s' isn't a valid variable name." % variable)
	return warnings


## Long-lived: the conversation keeps its place when the node changes state.
func get_kept_member_vars() -> PackedStringArray:
	return PackedStringArray(["_lb_dialog_*"])


func generate_code(_node: Node, chain_name: String) -> Dictionary:
	var lines := _clean_lines()
	if lines.is_empty():
		return {"actuator_code": "push_warning(\"Dialog Action: add at least one line.\")"}

	var label := _unique_label(chain_name)
	var state_var := "_lb_dialog_%s" % label
	var lines_const := "_lb_dialog_lines_%s" % label
	var end_method := "_lb_dialog_ended_%s" % label
	var member_vars: Array[String] = [RUNTIME_CONST]
	var literals := PackedStringArray()
	for line in lines:
		literals.append(_line_literal(line, lines))
	member_vars.append("const %s = [%s]" % [lines_const, ", ".join(literals)])
	member_vars.append("var %s: Dictionary = {}  # Dialog: which line is showing" % state_var)

	var end_lines: Array[String] = []
	var variable := str(properties.get("set_true_at_end", "")).strip_edges()
	if variable.is_valid_identifier():
		end_lines.append("\t%s = true" % variable)
	var signal_name := str(properties.get("send_signal_at_end", "")).strip_edges()
	if not signal_name.is_empty():
		end_lines.append("\tfor _target in get_tree().get_nodes_in_group(\"_logic_bricks_message_listeners\"):")
		end_lines.append("\t\tif _target.has_method(\"_on_message_received\"):")
		end_lines.append("\t\t\t_target._on_message_received(\"%s\", \"\", self)" % _gd_string(signal_name))

	var speed := "0.0"
	if properties.get("typewriter", false):
		speed = _num("letters_per_second", 40.0, 1)
	var options := "{\"letters_per_second\": %s, \"hide_other_boxes\": %s, \"hide_at_end\": %s, \"restart\": %s" % [
		speed,
		_bool_literal(properties.get("hide_other_boxes", true)),
		_bool_literal(properties.get("hide_boxes_at_end", true)),
		_bool_literal(properties.get("restart_at_end", true)),
	]
	var methods: Array[String] = []
	if not end_lines.is_empty():
		# Runs when the conversation ends, after a line or after a response.
		options += ", \"on_end\": %s" % end_method
		methods.append("func %s() -> void:\n\t# The conversation just ended\n%s" % [end_method, "\n".join(end_lines)])
	options += "}"

	var code_lines: Array[String] = ["# Dialog: show the next line (or pick the highlighted response)"]
	var start_signal := str(properties.get("send_signal_at_start", "")).strip_edges()
	if start_signal.is_empty():
		code_lines.append("LBDialog.next_line(self, %s, %s, %s)" % [state_var, lines_const, options])
	else:
		code_lines.append("var _was_talking_%s = LBDialog.is_talking(%s)" % [label, state_var])
		code_lines.append("LBDialog.next_line(self, %s, %s, %s)" % [state_var, lines_const, options])
		code_lines.append("if not _was_talking_%s and LBDialog.is_talking(%s):" % [label, state_var])
		code_lines.append("\t# The conversation just started")
		code_lines.append("\tfor _target in get_tree().get_nodes_in_group(\"_logic_bricks_message_listeners\"):")
		code_lines.append("\t\tif _target.has_method(\"_on_message_received\"):")
		code_lines.append("\t\t\t_target._on_message_received(\"%s\", \"\", self)" % _gd_string(start_signal))
	var result := {"actuator_code": "\n".join(code_lines), "member_vars": member_vars}
	if not methods.is_empty():
		result["methods"] = methods
	return result


## Every saved line, numbered as in the editor (1 = first), with names trimmed.
func _saved_lines() -> Array:
	var out: Array = []
	var saved = properties.get("lines", [])
	if not (saved is Array):
		return out
	for i in saved.size():
		var item = saved[i] if saved[i] is Dictionary else {}
		var responses: Array = []
		if item.get("responses") is Array:
			for r in item["responses"]:
				if r is Dictionary:
					responses.append({"text": str(r.get("text", "")), "goto": str(r.get("goto", "")).strip_edges()})
		out.append({
			"number": i + 1,
			"box": str(item.get("box", "")).strip_edges().trim_prefix("%"),
			"speaker": str(item.get("speaker", "")).strip_edges(),
			"text": str(item.get("text", "")),
			"portrait": str(item.get("portrait", "")).strip_edges(),
			"goto": str(item.get("goto", "")).strip_edges(),
			"has_responses": bool(item.get("has_responses", false)),
			"answer_box": str(item.get("answer_box", "")).strip_edges().trim_prefix("%"),
			"responses": responses,
		})
	return out


func _is_blank(line: Dictionary) -> bool:
	return str(line["text"]).strip_edges().is_empty() and str(line["box"]).is_empty()


## The lines that are played: blank lines (no box and no text) are skipped.
func _clean_lines() -> Array:
	return _saved_lines().filter(func(line): return not _is_blank(line))


func _valid_goto(value: String, count: int) -> bool:
	if value.is_empty() or value.to_lower() == "end":
		return true
	return value.is_valid_int() and int(value) >= 1 and int(value) <= count


## A Then / response target (editor line number, end, or empty) as an index
## into the played lines: -1 = end, -2 = just go on to the next line.
func _target_index(value: String, played: Array) -> int:
	if value.is_empty():
		return -2
	if value.to_lower() == "end" or not value.is_valid_int():
		return -1
	var number := int(value)
	for i in played.size():
		if int(played[i]["number"]) >= number:
			return i  # a skipped blank line goes on to the next played one
	return -1


func _line_literal(line: Dictionary, played: Array) -> String:
	var parts: Array[String] = ["\"box\": \"%s\"" % _gd_string(line["box"])]
	if not str(line["speaker"]).is_empty():
		parts.append("\"speaker\": \"%s\"" % _gd_string(line["speaker"]))
	parts.append("\"text\": \"%s\"" % _gd_string(line["text"]))
	if not str(line["portrait"]).is_empty():
		parts.append("\"portrait\": \"%s\"" % _gd_string(line["portrait"]))
	if line["has_responses"] and not line["responses"].is_empty():
		var responses := PackedStringArray()
		for response in line["responses"]:
			var target := _target_index(response["goto"], played)
			if target == -2:
				responses.append("{\"text\": \"%s\"}" % _gd_string(response["text"]))
			else:
				responses.append("{\"text\": \"%s\", \"next\": %d}" % [_gd_string(response["text"]), target])
		parts.append("\"responses\": [%s]" % ", ".join(responses))
		if not str(line["answer_box"]).is_empty():
			parts.append("\"answer_box\": \"%s\"" % _gd_string(line["answer_box"]))
	else:
		var then := _target_index(line["goto"], played)
		if then != -2:
			parts.append("\"next\": %d" % then)
	return "{%s}" % ", ".join(parts)


func _bool_literal(value) -> String:
	return "true" if bool(value) else "false"
