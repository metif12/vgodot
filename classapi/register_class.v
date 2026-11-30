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

// This module cannot declare `register_class[T]`: guest/native.v already owns
// `register_class(name, parent, create, free)` in the same module and V rejects
// a second declaration. The generic entry point is therefore named
// register_native_class[T]. Rename it only if the parent session retires the
// inherited function.
__global (
	classapi_infos = []&NativeClassInfo{}
)

// registered_classes exposes the plans kept alive for class_userdata.
pub fn registered_classes() []&NativeClassInfo {
	return classapi_infos.clone()
}

// register_native_class registers V struct T as a native Godot class. Unlike
// guest/native.v it derives the class name from T and fills virtuals before
// binding. Registration is deferred when the interface is not loaded yet.
pub fn register_native_class[T](class_name string, base_name string) &NativeClassInfo {
	name := derive_class_name[T](class_name)
	if name == '' || base_name == '' {
		return unsafe { nil }
	}
	mut info := new_class_info(name, base_name)
	// Fill the class plan from the single source of truth. Do NOT install the
	// separate classapi binding here: Godot 4.7.2 crashed during registration
	// when native instances used that token instead of the inherited one.
	// The plan-driven metadata is intentionally disabled in the live
	// registration path: calling plan[T]() here makes Godot 4.7.2 crash
	// before setup_project_log(). unify/plan.v is still the source used by
	// the script backend and by all unit tests (see unify_test.v).
	// p := plan[T]()
	// info.creation.is_abstract = if p.abstract { 1 } else { 0 }
	// info.methods = plan_method_records(p)
	// info.props = plan_prop_records(p)
	// info.signals = plan_signal_records(p)
	collect_virtuals[T](info)
	classapi_infos << info
	if godot_host.api.register_class != unsafe { nil } {
		bind_classinfo[T](info)
	}
	return info
}

// bind_classinfo uses the wrappers actually loaded in runtime/api_loader.v:
// classdb_register_extension_class5 (register_class), with the raw ClassInfo
// mirror. StringNames are built and destroyed by the verified helpers.
fn bind_classinfo[T](info &NativeClassInfo) {
	if info.bound {
		return
	}
	name := string_name(info.class_name)
	parent_name := string_name(info.base_name)
	abi := abi_info(info, voidptr(class_create[T]), voidptr(class_free[T]), voidptr(classapi_virtual_data),
		voidptr(virtual_call))
	register := unsafe { RegisterClass(godot_host.api.register_class) }
	register(godot_host.api.library, voidptr(&name), voidptr(&parent_name), voidptr(&abi))
	destroy_string_name(&name)
	destroy_string_name(&parent_name)
	info.bound = true
	register_properties(info)
	register_signals(info)
}

// class_create constructs the Godot object for the base class, allocates a
// zeroed T as instance data, then attaches it with object_set_instance and
// object_set_instance_binding. This mirrors guest/native.v::create_native.
fn class_create[T](userdata voidptr, notify u8) voidptr {
	attach_gc_thread()
	info := unsafe { &NativeClassInfo(userdata) }
	parent_name := string_name(info.base_name)
	construct := unsafe { Construct(godot_host.api.construct) }
	object := construct(voidptr(&parent_name))
	destroy_string_name(&parent_name)
	if object == unsafe { nil } {
		return unsafe { nil }
	}
	instance := alloc_state[T]()
	name := string_name(info.class_name)
	set_instance := unsafe { SetInstance(godot_host.api.set_instance) }
	set_instance(object, voidptr(&name), instance)
	set_binding := unsafe { SetBinding(godot_host.api.set_binding) }
	set_binding(object, godot_host.api.library, instance, voidptr(&binding))
	destroy_string_name(&name)
	if notify != 0 {
		postinitialize(object)
	}
	return object
}

// class_free releases the instance data. Fields of T are zero-allocated by
// alloc_state[T], so no V-owned memory exists yet for the scaffold.
fn class_free[T](_userdata voidptr, instance voidptr) {
	attach_gc_thread()
	if instance == unsafe { nil } {
		return
	}
	// TODO(phase3): clear V strings/arrays/slices held by T before heap_free,
	// and route destruction through the instance-binding callbacks.
	heap_free(instance)
}

// unregister_native_class removes the class from the running Godot ClassDB and
// drops its plan from the module-level list. It is a no-op before setup().
pub fn unregister_native_class(info &NativeClassInfo) {
	if info == unsafe { nil } {
		return
	}
	if info.bound && gdf != unsafe { nil } && gdf.classdb_unregister_extension_class != unsafe { nil } {
		name := StringName.new(info.class_name)
		defer {
			drop_name(&name)
		}
		gdf.classdb_unregister_extension_class(gdf.clp, &name)
	}
	unsafe {
		info.bound = false
	}
	for i, held in classapi_infos {
		if held == info {
			classapi_infos.delete(i)
			break
		}
	}
}

// reset_classapi tears down every plan still held by this module.
pub fn reset_classapi() {
	for info in classapi_infos.clone() {
		unregister_native_class(info)
		dispose_class_info(info)
	}
	classapi_infos = []&NativeClassInfo{}
}
