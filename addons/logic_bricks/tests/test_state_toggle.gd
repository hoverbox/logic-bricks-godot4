extends SceneTree

# godot --headless --path . --script res://addons/logic_bricks/tests/test_state_toggle.gd
const Manager = preload("res://addons/logic_bricks/core/logic_brick_manager.gd")

func _initialize() -> void:
	call_deferred("run_checks")

func run_checks() -> void:
	var manager := Manager.new()
	var node = Node.new()
	node.set_meta("logic_bricks_states", [{"id": "state_1"}, {"id": "state_2"}])
	var script := GDScript.new()
	script.source_code = "extends Node\n" + manager._generate_code_for_chains(node, [])
	assert(script.reload() == OK, "Generated state runtime must compile")
	node.set_script(script)
	root.add_child(node)
	assert(node._logic_brick_get_state_signature() == "state_1")
	# A no-op must not use up this frame's transition.
	node._logic_brick_set_state("state_1")
	# Reproduce the two input chains, both seeing the same just-pressed edge.
	if node._logic_brick_chain_state_matches("state_1"):
		node._logic_brick_set_state("state_2")
	if node._logic_brick_chain_state_matches("state_2"):
		node._logic_brick_set_state("state_1")
	assert(node._logic_brick_get_state_signature() == "state_2", "One press must not switch back")
	# The new state's property/delay chains can run immediately.
	assert(node._logic_brick_chain_state_matches("state_2"))
	assert(node._logic_brick_chain_state_matches("state_1", true))
	# A second callback in the same frame must not change the state again.
	node._logic_brick_set_state("state_1")
	assert(node._logic_brick_get_state_signature() == "state_2")
	var first_frame := Engine.get_process_frames()
	while Engine.get_process_frames() == first_frame:
		await process_frame
	node._logic_brick_set_state("state_1")
	node._logic_brick_set_state("state_2")
	assert(node._logic_brick_get_state_signature() == "state_1", "Next press must toggle back")
	node.free()
	print("Logic Bricks state toggle checks passed")
	quit(0)
