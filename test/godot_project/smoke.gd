extends SceneTree

# Minimal headless smoke test. Run with:
#   godot --headless --path test/godot_project --script res://smoke.gd
# The marker lines are what the integration proof greps for.

func _initialize() -> void:
	var node_ok: bool = ClassDB.class_exists("Node")
	print("VGODOT_SMOKE class_exists(Node)=", node_ok)
	if not node_ok:
		printerr("VGODOT_SMOKE FAIL")
		quit(1)
		return
	print("VGODOT_SMOKE PASS")
	quit(0)
