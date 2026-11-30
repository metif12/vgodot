// Copyright 2026 Timofey Brukhanchik
// Copyright 2026 metif12
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

module vgodot

// NativeClassInfo is the classapi plan for one native class. It is deliberately
// not named ClassInfo: bridge/types.v already defines the raw 160-byte ABI
// mirror used by the inherited ScriptLanguage registration path.
pub struct NativeClassInfo {
pub mut:
	class_name string
	base_name  string
	// creation is the verified GDExtensionClassCreationInfo2 layout from
	// extension/interface.v. The runtime currently loads
	// classdb_register_extension_class5, so abi_info() converts these flags
	// into the raw ClassInfo mirror before calling it.
	creation        GDExtensionClassCreationInfo2
	methods         []MethodRecord
	props           []PropRecord
	signals         []SignalRecord
	virtuals        map[string]voidptr
	virtual_records []&VirtualRecord
	kept_names      []&StringName
	bound           bool
}

// NativeClassPlan is the plan consumed by props.v and signals.v.
// The name avoids colliding with unify.ClassPlan, which is a different shape.
pub type NativeClassPlan = NativeClassInfo

// derive_class_name prefers an explicit name and falls back to the V type
// name, matching guest/register.v (`T.name.all_after_last('.')`).
pub fn derive_class_name[T](override string) string {
	if override != '' {
		return override
	}
	return T.name.all_after_last('.')
}

// new_class_info allocates a plan with owned slices and a heap-stable address:
// the address is passed to Godot as class_userdata.
pub fn new_class_info(class_name string, base_name string) &NativeClassInfo {
	held := unsafe { &NativeClassInfo(heap_alloc(int(sizeof(NativeClassInfo)))) }
	unsafe {
		*held = NativeClassInfo{
			class_name: class_name
			base_name:  base_name
			creation:   GDExtensionClassCreationInfo2{
				// A cold Godot 4.7.2 editor crashes while first-scanning an
				// exposed extension class (same root cause as issue #8).
				// Keep native classes internal in the editor; game/runtime
				// processes expose them so GDScript can instantiate them.
				is_exposed: if editor_open() { 0 } else { 1 }
			}
			virtuals:   map[string]voidptr{}
		}
	}
	return held
}

// abi_info maps the typed creation info onto the raw ClassInfo mirror used by
// godot_host.api.register_class (classdb_register_extension_class5).
pub fn abi_info(info &NativeClassInfo, create voidptr, free voidptr, vdata voidptr, vcall voidptr) ClassInfo {
	return ClassInfo{
		is_virtual:                  info.creation.is_virtual
		is_abstract:                 info.creation.is_abstract
		// Keep the editor-aware value from new_class_info (issue #8): a cold
		// editor must not see an exposed extension class while first-scanning.
		is_exposed:                  info.creation.is_exposed
		create_instance_func:        create
		free_instance_func:          free
		get_virtual_call_data_func:  vdata
		call_virtual_with_data_func: vcall
		class_userdata:              voidptr(info)
	}
	// TODO(phase4): set/get, property-list, notification, to-string hooks and
	// icon_path/is_runtime need CreationInfo4+ and register_class6; the raw
	// class5 mirror must leave those slots nil. Mapping garbage pointers here
	// crashed Godot 4.7.2 during native class registration.
}

// keep_name builds a StringName whose lifetime is tied to the class plan.
// StringName.new uses the verified helper in runtime/variant.v.
pub fn classapi_keep_name(info &NativeClassInfo, text string) &StringName {
	name := StringName.new(text)
	held := unsafe { &StringName(heap_alloc(int(sizeof(StringName)))) }
	unsafe {
		*held = name
		info.kept_names << held
	}
	return held
}

// drop_name releases a temporary StringName. The generated deinit() needs a
// live interface, so this is a no-op before setup().
pub fn drop_name(name &StringName) {
	if name == unsafe { nil } || gdf == unsafe { nil } {
		return
	}
	name.deinit()
}

// release_names tears down every StringName kept by the plan.
pub fn release_names(info &NativeClassInfo) {
	for name in info.kept_names {
		drop_name(name)
		heap_free(voidptr(name))
	}
	unsafe {
		info.kept_names = []&StringName{}
	}
}

// dispose_class_info frees a plan that was never handed to Godot, or one that
// was already unregistered. It makes no interface calls.
pub fn dispose_class_info(info &NativeClassInfo) {
	if info == unsafe { nil } {
		return
	}
	unsafe {
		info.virtuals = map[string]voidptr{}
	}
	for rec in info.virtual_records {
		unsafe {
			rec.codes = []int{}
			rec.kinds = []int{}
		}
		heap_free(voidptr(rec))
	}
	unsafe {
		info.virtual_records = []&VirtualRecord{}
	}
	release_names(info)
	heap_free(voidptr(info))
}
