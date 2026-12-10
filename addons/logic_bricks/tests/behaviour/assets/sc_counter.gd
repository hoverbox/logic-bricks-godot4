extends RefCounted
## Script Controller test script: counts runs on the node.
func run(node: Node) -> void:
	node.set("n", int(node.get("n")) + 1)
