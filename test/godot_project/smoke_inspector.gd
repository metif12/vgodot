# Copyright 2026 Timofey Brukhanchik
# Copyright 2026 metif12
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

extends SceneTree

# Run with a library built using -d vgodot_demo_class:
#   godot --headless --path test/godot_project --script res://smoke_inspector.gd
#
# Proves that the native class can be instantiated and that Godot exposes the
# Inspector-facing queries (get_property_list / get_signal_list / has_signal).
# The current demo struct in bridge/demo_class.v has no @[Export] fields and no
# VSignal fields, so an exported property/signal is reported as a GAP rather
# than asserted. Once the demo gains them, the PASS branch checks them.

const MARKER := "VGODOT_INSPECTOR"
const EXPECTED_PROPERTY := "ticks"
const EXPECTED_SIGNAL := "changed"

func _initialize() -> void:
	if not ClassDB.class_exists("VGodotDemo"):
		print(MARKER + " FAIL class_missing")
		quit(1)
		return
	var obj: Object = ClassDB.instantiate("VGodotDemo")
	if obj == null:
		print(MARKER + " FAIL instantiate")
		quit(1)
		return

	var properties: Array = obj.get_property_list()
	var signals: Array = obj.get_signal_list()
	if properties == null or signals == null:
		print(MARKER + " FAIL inspector_queries")
		obj.free()
		quit(1)
		return

	var property_names: Array = []
	for item in properties:
		property_names.append(String(item.get("name", "")))
	var signal_names: Array = []
	for item in signals:
		signal_names.append(String(item.get("name", "")))

	var has_property := property_names.has(EXPECTED_PROPERTY)
	var has_signal := obj.has_signal(EXPECTED_SIGNAL) or signal_names.has(EXPECTED_SIGNAL)

	print(MARKER + " class=" + obj.get_class())
	print(MARKER + " properties=" + str(properties.size()) + " " + str(property_names))
	print(MARKER + " signals=" + str(signals.size()) + " " + str(signal_names))
	if has_property and has_signal:
		print(MARKER + " PASS exported=" + EXPECTED_PROPERTY + " signal=" + EXPECTED_SIGNAL)
	else:
		print(MARKER + " GAP exported=" + EXPECTED_PROPERTY + "=" + str(has_property) + \
			" signal=" + EXPECTED_SIGNAL + "=" + str(has_signal))
	obj.free()
	quit(0)
