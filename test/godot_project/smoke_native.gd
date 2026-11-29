extends SceneTree

# Run with a library built using -d vgodot_demo_class.
# Proves that a V struct registered via register_native_class is visible in
# ClassDB and can be instantiated by Godot.

func _init() -> void:
	var marker := "VGODOT_NATIVE_SMOKE"
	if not ClassDB.class_exists("VGodotDemo"):
		print(marker + " FAIL class missing")
		quit(1)
		return
	var obj: Object = ClassDB.instantiate("VGodotDemo")
	if obj == null:
		print(marker + " FAIL instantiate")
		quit(1)
		return
	print(marker + " PASS " + obj.get_class())
	obj.free()
	quit(0)
