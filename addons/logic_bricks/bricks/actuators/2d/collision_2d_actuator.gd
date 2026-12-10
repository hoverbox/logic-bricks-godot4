@tool
extends "res://addons/logic_bricks/core/logic_brick.gd"


func get_brick_info()->Dictionary: return {"class":"Collision2DActuator","name":"Collisions","type":"actuator","category":"Physics","domain":"2d","menu_order":430}
func _init()->void: super._init(); brick_type=BrickType.ACTUATOR; brick_name="Collisions"
func _initialize_properties()->void: properties={"action":"disable_shape","target_node":"CollisionShape2D","layer_value":1,"bit_enabled":true}
func get_property_definitions()->Array: return [{"name":"action","type":TYPE_STRING,"hint":PROPERTY_HINT_ENUM,"hint_string":"Disable Shape,Enable Shape,Set Layer Bit,Set Mask Bit,Enable Monitoring,Disable Monitoring","default":"disable_shape"},{"name":"target_node", "required": true, "required_label": "a collision target node name","type":TYPE_STRING,"default":"CollisionShape2D","node_reference":true,"node_picker_scope":"scene","accepted_node_types":["CollisionShape2D","CollisionPolygon2D","CollisionObject2D","Area2D"]},{"name":"layer_value","type":TYPE_INT,"hint":PROPERTY_HINT_RANGE,"hint_string":"1,32,1","default":1},{"name":"bit_enabled","type":TYPE_BOOL,"default":true}]
func get_tooltip_definitions() -> Dictionary:
	return {
		"_description": "Enables, disables, or edits 2D collision settings on a target node.",
		"action": "Choose which collision setting to change.",
		"target_node": "CollisionShape2D, CollisionPolygon2D, CollisionObject2D, or Area2D node name.",
		"layer_value": "Collision layer or mask bit from 1 to 32.",
		"bit_enabled": "Turn the selected layer or mask bit on or off.",
	}

func generate_code(node:Node,chain_name:String)->Dictionary:
	var a=str(properties.get("action","disable_shape")).to_lower().replace(" ","_")
	var n=str(properties.get("target_node","CollisionShape2D"))  # escaped once, below
	var bit=_int_num("layer_value",1)
	var en=str(bool(properties.get("bit_enabled",true))).to_lower()
	var q := _gd_string(n)
	# Own node/children first, then this object's scene instance, then the level,
	# so each copy of an enemy changes its OWN CollisionShape2D.
	var l: Array[String] = [
		"var _c2: Node = _lb_find_target(\"%s\")" % q,
		"if _c2:"]
	match a:
		"disable_shape", "enable_shape":
			l.append("\tif _c2 is CollisionShape2D or _c2 is CollisionPolygon2D: _c2.set_deferred(\"disabled\", %s)" % ("true" if a == "disable_shape" else "false"))
			l.append("\telse: push_warning(\"Collisions: '%s' is not a CollisionShape2D or CollisionPolygon2D\")" % _gd_string(n))
		"set_layer_bit", "set_mask_bit":
			l.append("\tvar _c2_bit = int(%s)" % bit)
			l.append("\tif _c2_bit < 1 or _c2_bit > 32:")
			l.append("\t\tpush_warning(\"Collisions: layer number must be 1 to 32 (got \" + str(_c2_bit) + \")\")")
			l.append("\telif _c2 is CollisionObject2D:")
			l.append("\t\t_c2.set_collision_%s_value(_c2_bit, %s)" % ["layer" if a == "set_layer_bit" else "mask", en])
			l.append("\telse: push_warning(\"Collisions: '%s' is not a physics body or area\")" % _gd_string(n))
		"enable_monitoring", "disable_monitoring":
			l.append("\tif _c2 is Area2D: _c2.set_deferred(\"monitoring\", %s)" % ("true" if a == "enable_monitoring" else "false"))
			l.append("\telse: push_warning(\"Collisions: '%s' is not an Area2D\")" % _gd_string(n))
	l += ["else:","\tpush_warning(\"Collisions: target not found\")"]
	return {"actuator_code":"\n".join(l)}
