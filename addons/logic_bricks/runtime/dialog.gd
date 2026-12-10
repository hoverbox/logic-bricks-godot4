extends RefCounted
## Dialog runtime used by the Dialog action. Generated scripts call it with
##     const LBDialog = preload("res://addons/logic_bricks/runtime/dialog.gd")
##
## A conversation is a list of lines. Each line is a Dictionary:
##     {"box": "NPCDialog", "speaker": "Shopkeeper", "text": "Welcome!", "portrait": "res://shopkeeper.png"}
## Optional keys:
##     "next": 4           the line to show after this one (0 = first, -1 = end)
##     "responses": [{"text": "Sure!", "next": 2}, {"text": "No thanks", "next": -1}]
##                         the player picks one; "next" says where it goes
##                         (no "next" = the line after this one)
##     "answer_box": "PlayerDialog"   the box the responses appear in
##
## "box" is the name of a dialog box in the scene, such as one built from UI
## Builder's Dialogue Box template. Inside the box, these pieces are found by
## the start of their names (so DialogueText2 works too):
##     DialogueText  - Label or RichTextLabel that shows the line (needed)
##     SpeakerName   - Label that shows who is talking (optional)
##     Portrait      - TextureRect, or a frame the picture is shown inside (optional)
##     Choices       - Container for response buttons (optional; made if missing)
##     NextButton    - hidden while the player picks a response (optional)
##
## Every call to next_line() shows the next line. While responses are showing,
## a call picks the highlighted response. The conversation's progress is kept in
## a Dictionary (state) that belongs to the calling script.

const TEXT_PIECE := "DialogueText"
const SPEAKER_PIECE := "SpeakerName"
const PORTRAIT_PIECE := "Portrait"
const CHOICES_PIECE := "Choices"
const NEXT_PIECE := "NextButton"
const MADE_HERE_META := "_lb_dialog_choices"


## Picks a response with the number keys 1-9 while responses are showing.
## (Up/Down and Enter work through the buttons' keyboard focus.)
class ChoiceKeys extends Node:
	var count := 0
	var on_pick: Callable  # called with the response number (0 = first)

	func _input(event: InputEvent) -> void:
		if not (event is InputEventKey) or not event.pressed or event.echo:
			return
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		var number := -1
		if key >= KEY_1 and key <= KEY_9:
			number = key - KEY_1
		elif key >= KEY_KP_1 and key <= KEY_KP_9:
			number = key - KEY_KP_1
		if number >= 0 and number < count:
			get_viewport().set_input_as_handled()
			on_pick.call(number)


## Shows the next line (or picks the highlighted response). Returns true on the
## call that ends the conversation.
##
## options:
##   letters_per_second  typing speed, 0 = show the whole line at once
##   hide_other_boxes    only the current line's box is visible
##   hide_at_end         hide every box of this conversation when it ends
##   restart             after the end, the next call starts again from line 1
##   on_end              Callable run when the conversation ends
static func next_line(caller: Node, state: Dictionary, lines: Array, options: Dictionary = {}) -> bool:
	if lines.is_empty():
		return false
	state["caller"] = caller
	state["lines"] = lines
	state["options"] = options

	# The press that picked a response this frame doesn't also move on.
	if state.get("picked_frame", -1) == Engine.get_process_frames():
		return false

	# A line that is still typing finishes first; the next call moves on.
	var tween: Tween = state.get("tween")
	if tween and tween.is_valid() and tween.is_running():
		tween.kill()
		var typing: Node = state.get("typing_node")
		if is_instance_valid(typing):
			typing.set("visible_ratio", 1.0)
		state.erase("tween")
		_show_responses_if_any(state)
		return false

	if state.get("choosing", false):
		return pick(state, _highlighted_choice(state), int(state.get("choice_id", 0)))

	# Responses in the line's own box come up on the press after the line.
	if state.get("responses_pending", false):
		_show_responses_if_any(state, true)
		return false

	if state.get("finished", false):
		if not options.get("restart", false):
			return false  # one-time conversation: already over
		state["finished"] = false
		state["index"] = -1

	var index: int = state.get("index", -1)
	var target := index + 1
	if index >= 0 and index < lines.size():
		target = int((lines[index] as Dictionary).get("next", index + 1))
	return _go_to(state, target)


## Picks response number choice (0 = first) of the showing line. Returns true
## if that ended the conversation.
static func pick(state: Dictionary, choice: int, choice_id: int) -> bool:
	if not state.get("choosing", false) or choice_id != int(state.get("choice_id", 0)):
		return false
	var lines: Array = state.get("lines", [])
	var index: int = state.get("index", -1)
	if index < 0 or index >= lines.size():
		return false
	var responses: Array = (lines[index] as Dictionary).get("responses", [])
	if choice < 0 or choice >= responses.size():
		return false
	state["picked_frame"] = Engine.get_process_frames()
	_clear_responses(state)
	var response: Dictionary = responses[choice]
	state["last_choice"] = choice
	return _go_to(state, int(response.get("next", index + 1)))


## True while a conversation is showing (started and not finished).
static func is_talking(state: Dictionary) -> bool:
	return state.get("index", -1) >= 0 and not state.get("finished", false)


## Ends the conversation now, and hides its boxes.
static func stop(caller: Node, state: Dictionary, lines: Array) -> void:
	var tween: Tween = state.get("tween")
	if tween and tween.is_valid():
		tween.kill()
	state.erase("tween")
	_clear_responses(state)
	state["index"] = -1
	state["finished"] = false
	for box_name in box_names(lines):
		var box := find_box(caller, state, box_name)
		if box:
			box.set("visible", false)


static func _go_to(state: Dictionary, target: int) -> bool:
	var lines: Array = state["lines"]
	if target < 0 or target >= lines.size():
		return _end(state)
	_show_line(state, target)
	return false


static func _end(state: Dictionary) -> bool:
	var caller: Node = state["caller"]
	var options: Dictionary = state.get("options", {})
	_clear_responses(state)
	state["index"] = -1
	state["finished"] = true
	if options.get("hide_at_end", true):
		for box_name in box_names(state["lines"]):
			var box := find_box(caller, state, box_name)
			if box:
				box.set("visible", false)
	var on_end = options.get("on_end")
	if on_end is Callable and on_end.is_valid():
		on_end.call()
	return true


static func _show_line(state: Dictionary, index: int) -> void:
	var caller: Node = state["caller"]
	var lines: Array = state["lines"]
	var options: Dictionary = state.get("options", {})
	state["index"] = index
	var line: Dictionary = lines[index]
	var box_name := clean_name(line.get("box", ""))
	var box := find_box(caller, state, box_name)
	if box == null:
		_warn_once(state, "box:" + box_name, "Dialog Action: could not find a dialog box named '%s'." % box_name)
		return

	if options.get("hide_other_boxes", true):
		var keep := [box_name, clean_name(line.get("answer_box", box_name))] if line.has("responses") else [box_name]
		for other_name in box_names(lines):
			if not keep.has(other_name):
				var other := find_box(caller, state, other_name)
				if other:
					other.set("visible", false)
	show_box(box)

	var text_node := find_piece(box, TEXT_PIECE)
	if text_node == null:
		_warn_once(state, "text:" + box_name, "Dialog Action: '%s' has no Label named DialogueText inside it." % box_name)
		return
	var line_text := str(line.get("text", ""))
	text_node.set("text", line_text)

	var speaker := str(line.get("speaker", ""))
	if not speaker.is_empty():
		var speaker_node := find_piece(box, SPEAKER_PIECE)
		if speaker_node:
			speaker_node.set("text", speaker)

	var portrait_path := str(line.get("portrait", "")).strip_edges()
	if not portrait_path.is_empty():
		var portrait_node := find_piece(box, PORTRAIT_PIECE)
		var texture := load(portrait_path) as Texture2D if ResourceLoader.exists(portrait_path) else null
		if texture == null:
			_warn_once(state, "portrait:" + portrait_path, "Dialog Action: could not load the portrait '%s'." % portrait_path)
		elif portrait_node is TextureRect:
			portrait_node.texture = texture
		elif portrait_node is Control:
			# A shape frame (UI Builder's default Portrait is a rounded box):
			# show the picture inside it.
			portrait_image(portrait_node).texture = texture
		else:
			_warn_once(state, "portrait_missing:" + box_name, "Dialog Action: '%s' has no Portrait inside it." % box_name)

	var speed: float = float(options.get("letters_per_second", 0.0))
	if speed > 0.0 and line_text.length() > 0:
		text_node.set("visible_ratio", 0.0)
		var typing_tween := caller.create_tween()
		typing_tween.tween_property(text_node, "visible_ratio", 1.0, line_text.length() / speed)
		state["tween"] = typing_tween
		state["typing_node"] = text_node
		# Responses appear once the line has finished typing.
		typing_tween.finished.connect(func():
			if state.get("index", -1) == index:
				_show_responses_if_any(state))
	else:
		text_node.set("visible_ratio", 1.0)
		_show_responses_if_any(state)


# --- Responses ------------------------------------------------------------------

## Shows the showing line's responses. In the line's own box they wait for the
## next press (from_press), so the player can read the line before the
## response buttons take the place of its text.
static func _show_responses_if_any(state: Dictionary, from_press := false) -> void:
	var lines: Array = state.get("lines", [])
	var index: int = state.get("index", -1)
	if index < 0 or index >= lines.size() or state.get("choosing", false):
		return
	var line: Dictionary = lines[index]
	var responses: Array = line.get("responses", [])
	if responses.is_empty():
		return
	var caller: Node = state["caller"]
	var box_name := clean_name(line.get("box", ""))
	var answer_name := clean_name(line.get("answer_box", box_name))
	if answer_name == box_name and not from_press:
		state["responses_pending"] = true
		return
	state.erase("responses_pending")
	var answer_box := find_box(caller, state, answer_name)
	if answer_box == null:
		_warn_once(state, "box:" + answer_name, "Dialog Action: could not find a dialog box named '%s' for the responses." % answer_name)
		return
	show_box(answer_box)
	if answer_name != box_name:
		# Name the player in their box: the speaker of the first line that box shows.
		var speaker := _speaker_for_box(lines, answer_name)
		var speaker_node := find_piece(answer_box, SPEAKER_PIECE)
		if speaker_node and not speaker.is_empty():
			speaker_node.set("text", speaker)
	# The box's Next button does nothing while choosing, so it steps aside.
	var next_button := find_piece(answer_box, NEXT_PIECE) as Control
	if next_button and next_button.visible:
		next_button.visible = false
		state["hidden_next"] = next_button
	var container := _choices_container(state, answer_box)
	if container == null:
		_warn_once(state, "choices:" + answer_name, "Dialog Action: '%s' has no DialogueText to put the responses in." % answer_name)
		return

	state["choosing"] = true
	var choice_id: int = int(state.get("choice_id", 0)) + 1
	state["choice_id"] = choice_id
	var font_size := _font_size_of(find_piece(answer_box, TEXT_PIECE))
	var buttons: Array = []
	for i in responses.size():
		var button := Button.new()
		button.text = "%d.  %s" % [i + 1, str((responses[i] as Dictionary).get("text", ""))]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		button.focus_mode = Control.FOCUS_ALL
		if font_size > 0:
			button.add_theme_font_size_override("font_size", font_size)
		var choice := i
		button.pressed.connect(func(): pick(state, choice, choice_id))
		button.mouse_entered.connect(button.grab_focus)
		container.add_child(button)
		buttons.append(button)
	state["choice_buttons"] = buttons
	var keys := ChoiceKeys.new()
	keys.name = "ChoiceKeys"
	keys.count = buttons.size()
	keys.on_pick = func(number: int): pick(state, number, choice_id)
	container.add_child(keys)
	state["choice_keys"] = keys
	if not buttons.is_empty():
		(buttons[0] as Button).grab_focus.call_deferred()


## The Container the response buttons go in: the box's own Choices piece, or one
## made over its DialogueText. The DialogueText is hidden while the player
## chooses, so the buttons take its place.
static func _choices_container(state: Dictionary, box: Node) -> Container:
	# A Choices container the box was designed with is used as it is. (The one
	# this code makes over DialogueText is marked, so it isn't mistaken for it.)
	var existing := find_piece(box, CHOICES_PIECE)
	if existing is Container and not existing.has_meta(MADE_HERE_META):
		existing.visible = true
		state["choices_container"] = existing
		return existing
	var text_node := find_piece(box, TEXT_PIECE) as Control
	if text_node == null:
		return null
	var holder := text_node.get_parent().get_node_or_null("Choices") as VBoxContainer
	if holder == null:
		holder = VBoxContainer.new()
		holder.name = "Choices"
		holder.set_meta(MADE_HERE_META, true)
		holder.add_theme_constant_override("separation", 4)
		text_node.get_parent().add_child(holder)
		holder.anchor_left = text_node.anchor_left
		holder.anchor_top = text_node.anchor_top
		holder.anchor_right = text_node.anchor_right
		holder.anchor_bottom = text_node.anchor_bottom
		holder.offset_left = text_node.offset_left
		holder.offset_top = text_node.offset_top
		holder.offset_right = text_node.offset_right
		holder.offset_bottom = text_node.offset_bottom
	holder.alignment = BoxContainer.ALIGNMENT_BEGIN
	holder.visible = true
	text_node.visible = false
	state["hidden_text"] = text_node
	state["choices_container"] = holder
	return holder


static func _clear_responses(state: Dictionary) -> void:
	state["choosing"] = false
	state.erase("responses_pending")
	for button in state.get("choice_buttons", []):
		if is_instance_valid(button):
			button.queue_free()
	state["choice_buttons"] = []
	var keys = state.get("choice_keys")
	if is_instance_valid(keys):
		keys.queue_free()
	state.erase("choice_keys")
	for key in ["hidden_text", "hidden_next"]:
		var hidden = state.get(key)
		if is_instance_valid(hidden):
			hidden.visible = true
		state.erase(key)


static func _speaker_for_box(lines: Array, box_name: String) -> String:
	for line in lines:
		if clean_name((line as Dictionary).get("box", "")) == box_name and not str(line.get("speaker", "")).is_empty():
			return str(line["speaker"])
	return ""


static func _highlighted_choice(state: Dictionary) -> int:
	var buttons: Array = state.get("choice_buttons", [])
	for i in buttons.size():
		if is_instance_valid(buttons[i]) and (buttons[i] as Control).has_focus():
			return i
	return 0


static func _font_size_of(text_node: Node) -> int:
	if text_node is Label and (text_node as Label).label_settings:
		return (text_node as Label).label_settings.font_size
	if text_node is Control and (text_node as Control).has_theme_font_size_override("font_size"):
		return (text_node as Control).get_theme_font_size("font_size")
	return 0


# --- Finding boxes and pieces -------------------------------------------------------

## The different box names used by the lines (and their response boxes), in order.
static func box_names(lines: Array) -> Array[String]:
	var names: Array[String] = []
	for line in lines:
		for key in ["box", "answer_box"]:
			var box_name := clean_name((line as Dictionary).get(key, ""))
			if not box_name.is_empty() and not names.has(box_name):
				names.append(box_name)
	return names


## Finds a box by name in the current scene (remembered after the first find).
static func find_box(caller: Node, state: Dictionary, box_name: String) -> Node:
	if box_name.is_empty():
		return null
	if box_name.to_lower() == "self":
		return caller
	var boxes: Dictionary = state.get_or_add("boxes", {})
	var known = boxes.get(box_name)
	if known is Node and is_instance_valid(known) and known.is_inside_tree():
		return known
	var found: Node = null
	var tree := caller.get_tree()
	if tree.current_scene:
		found = _find_named(tree.current_scene, box_name)
	if found == null:
		found = _find_named(tree.root, box_name)
	if found:
		boxes[box_name] = found
	return found


## The first node inside box whose name starts with prefix (DialogueText,
## DialogueText2, ...). Text pieces must be Labels or RichTextLabels.
static func find_piece(box: Node, prefix: String) -> Node:
	var queue: Array[Node] = [box]
	while not queue.is_empty():
		var node: Node = queue.pop_front()
		for child in node.get_children():
			if String(child.name).begins_with(prefix) and _piece_fits(child, prefix):
				return child
			queue.append(child)
	return null


## The picture shown inside a Portrait frame that is a shape (Panel). It is a
## TextureRect named PortraitImage that fills the frame, made the first time.
static func portrait_image(frame: Control) -> TextureRect:
	var image := frame.get_node_or_null("PortraitImage") as TextureRect
	if image:
		return image
	image = TextureRect.new()
	image.name = "PortraitImage"
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inset := 6.0  # stay inside the frame's border and rounded corners
	image.offset_left = inset
	image.offset_top = inset
	image.offset_right = -inset
	image.offset_bottom = -inset
	frame.add_child(image)
	return image


## Shows the box, and any hidden CanvasLayer or Control above it (a UI Builder
## scene that starts hidden hides its top node).
static func show_box(box: Node) -> void:
	box.set("visible", true)
	var parent := box.get_parent()
	while parent and not (parent is Window):
		if (parent is CanvasLayer or parent is Control) and not parent.get("visible"):
			parent.set("visible", true)
		parent = parent.get_parent()


## Box names as typed, without a leading % (UI Builder shows names as %Name).
static func clean_name(value) -> String:
	var text := str(value).strip_edges()
	while text.begins_with("%"):
		text = text.substr(1)
	return text


static func _piece_fits(node: Node, prefix: String) -> bool:
	match prefix:
		TEXT_PIECE, SPEAKER_PIECE:
			return node is Label or node is RichTextLabel
		PORTRAIT_PIECE:
			return node is Control
		CHOICES_PIECE:
			return node is Container
		NEXT_PIECE:
			return node is Control
	return true


static func _find_named(start: Node, wanted: String) -> Node:
	if start.name == wanted:
		return start
	return start.find_child(wanted, true, false)


static func _warn_once(state: Dictionary, key: String, message: String) -> void:
	var warned: Dictionary = state.get_or_add("warned", {})
	if not warned.has(key):
		warned[key] = true
		push_warning(message)
