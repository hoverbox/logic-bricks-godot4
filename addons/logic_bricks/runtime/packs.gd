## Loads brick pack runtime helpers for generated code.
##
## Pack bricks never preload() files from their pack: if the pack is missing,
## a preload stops the whole generated script from loading. Generated code
## calls runtime() instead, which returns null (and prints one error) when the
## file is not there, so only the chains that use the pack stop working.
##
## Part of the pack Stable API. Do not change the signature without bumping
## BrickRegistry.PACK_API_VERSION.

static var _reported: Dictionary = {}


static func runtime(path: String, pack_name: String) -> Script:
	if ResourceLoader.exists(path):
		var script := load(path) as Script
		if script != null:
			return script
	if not _reported.has(path):
		_reported[path] = true
		push_error("Logic Bricks: this script uses the %s brick pack, but %s is missing. Install or enable the pack, then press Apply Code." % [pack_name, path])
	return null
