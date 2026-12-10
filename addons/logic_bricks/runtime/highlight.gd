extends Node

## Highlight action: outline / glow / tint on 3D objects, e.g. the hotspot
## under the mouse in a point-and-click game.
##
## The effect is put on every mesh inside the target as its Material Overlay
## (the mesh's own materials are not touched), and the old overlay is put back
## when the highlight goes off.
##
## "While Active" highlights stay on only while their chain keeps asking; one
## LBHighlight node (added to the root when first needed) turns them off a
## moment after the chain stops, e.g. when the mouse leaves the object.
##
## Generated scripts use this file as:
##     const LBHighlight = preload("res://addons/logic_bricks/runtime/highlight.gd")
##     LBHighlight.while_active(target, {"style": "outline", "color": Color.YELLOW, "width": 3.0})
##     LBHighlight.turn_on(target, options) / LBHighlight.turn_off(target)

const LBTargets = preload("res://addons/logic_bricks/runtime/targets.gd")
const NODE_NAME := "LBHighlight"
const SAVED_META := "_lb_highlight_saved"     # on each mesh: its own overlay
const ON_META := "_lb_highlight_on"           # on the target: options key
const ACTIVE_MSEC := 100

const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform float width = 3.0;   // pixels on screen
uniform bool pulse = false;
// The mesh's middle (set per mesh). Pushing out from the middle instead of
// along the normals keeps the outline closed on hard-edged meshes like boxes.
instance uniform vec3 lb_center = vec3(0.0);
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 out_dir = VERTEX - lb_center;
	vec3 grow = length(out_dir) > 0.0001 ? normalize(normalize(out_dir) + NORMAL * 0.35) : NORMAL;
	vec3 view_normal = normalize(mat3(MODELVIEW_MATRIX) * grow);
	vec2 offset = (PROJECTION_MATRIX * vec4(view_normal, 0.0)).xy;
	if (length(offset) > 0.0001) {
		offset = normalize(offset);
	}
	float w = width * (pulse ? (0.75 + 0.25 * sin(TIME * 6.0)) : 1.0);
	clip.xy += offset * w * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = color.rgb;
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.3, 1.0);
uniform float strength = 1.0;
uniform float rim = 2.0;      // higher = thinner rim
uniform float fill = 0.0;     // 0 = rim only, 1 = whole surface lit
uniform bool pulse = false;
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim);
	float amount = mix(edge, 1.0, fill) * strength;
	if (pulse) {
		amount *= 0.6 + 0.4 * sin(TIME * 6.0);
	}
	ALBEDO = color.rgb * amount;
}
"""

static var _outline_shader: Shader
static var _glow_shader: Shader
static var _materials: Dictionary = {}   # options key -> Material

var active: Dictionary = {}              # target instance id -> {ref, msec}


static func _manager(tree: SceneTree) -> Node:
	var found := tree.root.get_node_or_null(NODE_NAME)
	if found == null and tree.root.has_meta("_lb_highlight_pending"):
		var pending = tree.root.get_meta("_lb_highlight_pending")
		if is_instance_valid(pending):
			found = pending
	if found == null:
		found = new()
		found.name = NODE_NAME
		found.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(found)
		tree.root.set_meta("_lb_highlight_pending", found)
	return found


## Keep the target highlighted while this is called every frame.
static func while_active(target: Node, opts: Dictionary) -> void:
	if target == null or not target.is_inside_tree():
		return
	if target.has_meta("_lb_highlight_manual"):
		return  # an On action owns it
	turn_on(target, opts)
	var m := _manager(target.get_tree())
	m.active[target.get_instance_id()] = {"ref": weakref(target), "msec": Time.get_ticks_msec()}


## manual = turned on by an "On" action: stays on until an "Off" action, even
## if a While Active highlight on the same object stops.
static func turn_on(target: Node, opts: Dictionary, manual: bool = false) -> void:
	if target == null:
		return
	if manual and target.is_inside_tree():
		var m := target.get_tree().root.get_node_or_null(NODE_NAME)
		if m:
			m.active.erase(target.get_instance_id())
		target.set_meta("_lb_highlight_manual", true)
	var key := str(opts)
	if target.get_meta(ON_META, "") == key:
		return  # already on with these settings
	var material := _material(opts)
	for mesh in meshes(target):
		if not mesh.has_meta(SAVED_META):
			mesh.set_meta(SAVED_META, mesh.material_overlay if mesh.material_overlay else false)
		mesh.set_instance_shader_parameter("lb_center", mesh.get_aabb().get_center())
		mesh.material_overlay = material
	target.set_meta(ON_META, key)


static func turn_off(target: Node) -> void:
	if target == null:
		return
	for mesh in meshes(target):
		if mesh.has_meta(SAVED_META):
			var saved = mesh.get_meta(SAVED_META)
			mesh.material_overlay = saved if saved is Material else null
			mesh.remove_meta(SAVED_META)
	if target.has_meta(ON_META):
		target.remove_meta(ON_META)
	if target.has_meta("_lb_highlight_manual"):
		target.remove_meta("_lb_highlight_manual")
	if target.is_inside_tree():
		var m := target.get_tree().root.get_node_or_null(NODE_NAME)
		if m:
			m.active.erase(target.get_instance_id())


static func find_in_scene(from: Node, node_name: String) -> Node:
	return LBTargets.search(from, node_name)


static func is_on(target: Node) -> bool:
	return target != null and target.has_meta(ON_META)


## Every mesh-like node inside the target (the target too). Skips meshes inside
## nested scenes that are highlighted on their own.
static func meshes(target: Node) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	_collect(target, found)
	return found


static func _collect(node: Node, into: Array[GeometryInstance3D]) -> void:
	if node is GeometryInstance3D and not node is Label3D and not node is GPUParticles3D and not node is CPUParticles3D:
		into.append(node)
	for child in node.get_children():
		_collect(child, into)


static func _material(opts: Dictionary) -> Material:
	var key := str(opts)
	if _materials.has(key):
		return _materials[key]
	if _outline_shader == null:
		_outline_shader = Shader.new()
		_outline_shader.code = OUTLINE_SHADER
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW_SHADER
	var color: Color = opts.get("color", Color(1.0, 0.85, 0.3))
	var pulse := bool(opts.get("pulse", false))
	var style := str(opts.get("style", "outline"))
	var outline := ShaderMaterial.new()
	outline.shader = _outline_shader
	outline.set_shader_parameter("color", color)
	outline.set_shader_parameter("width", float(opts.get("width", 3.0)))
	outline.set_shader_parameter("pulse", pulse)
	var glow := ShaderMaterial.new()
	glow.shader = _glow_shader
	glow.set_shader_parameter("color", color)
	glow.set_shader_parameter("strength", float(opts.get("strength", 1.0)))
	glow.set_shader_parameter("pulse", pulse)
	var material: Material
	match style:
		"glow":
			material = glow
		"tint":
			glow.set_shader_parameter("fill", 1.0)
			glow.set_shader_parameter("strength", float(opts.get("strength", 1.0)) * 0.35)
			material = glow
		"outline_+_glow", "outline_and_glow":
			outline.next_pass = glow
			material = outline
		_:
			material = outline
	_materials[key] = material
	return material


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for id in active.keys():
		var entry: Dictionary = active[id]
		var target = entry.ref.get_ref()
		if target == null:
			active.erase(id)
		elif now - int(entry.msec) > ACTIVE_MSEC:
			active.erase(id)
			turn_off(target)
