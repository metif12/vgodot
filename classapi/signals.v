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

// method_flags builds GDExtensionClassMethodInfo.method_flags. Varargs must
// go through `call`, never `ptrcall` (gdext-v#19, docs/DESIGN.md).
pub fn method_flags(vararg bool, is_const bool) u32 {
	mut flags := u32(GDExtensionClassMethodFlags.gdextension_method_flag_normal)
	if is_const {
		flags |= u32(GDExtensionClassMethodFlags.gdextension_method_flag_const)
	}
	if vararg {
		flags |= u32(GDExtensionClassMethodFlags.gdextension_method_flag_vararg)
	}
	return flags
}

// allows_ptrcall is the registration-time choice for a method's call path.
pub fn allows_ptrcall(vararg bool) bool {
	return !vararg
}

// method_info_for builds the method info used by signal registration. A
// vararg method deliberately has no ptrcall_func.
pub fn method_info_for(name &StringName, vararg bool, is_const bool) GDExtensionClassMethodInfo {
	mut info := GDExtensionClassMethodInfo{
		name:         unsafe { name }
		method_flags: method_flags(vararg, is_const)
	}
	if allows_ptrcall(vararg) {
		info.ptrcall_func = signal_ptrcall
	}
	return info
}

// register_signals registers each signal with
// classdb_register_extension_class_signal. Godot's Inspector only lists a
// signal that is also registered as a method with both call and ptrcall funcs,
// so register_signal_method runs immediately after each signal registration.
pub fn register_signals(info &NativeClassInfo) int {
	if info == unsafe { nil } || gdf == unsafe { nil } {
		return 0
	}
	register := gdf.classdb_register_extension_class_signal
	if register == unsafe { nil } {
		return 0
	}
	class_name := StringName.new(info.class_name)
	defer {
		drop_name(&class_name)
	}
	mut count := 0
	for sig in info.signals {
		signal_name := StringName.new(sig.name)
		// Heap-stable names: a growing slice would invalidate earlier
		// &StringName pointers stored in arg_info.
		mut names := []&StringName{}
		mut arg_info := []GDExtensionPropertyInfo{}
		for arg in sig.args {
			label := if arg.name == '' { 'arg' } else { arg.name }
			held := unsafe { &StringName(heap_alloc(int(sizeof(StringName)))) }
			unsafe {
				*held = StringName.new(label)
			}
			names << held
			arg_info << GDExtensionPropertyInfo{
				type_: variant_type_of(arg.typ)
				name:  held
			}
		}
		args_ptr := if arg_info.len > 0 {
			unsafe { &arg_info[0] }
		} else {
			&GDExtensionPropertyInfo(unsafe { nil })
		}
		register(gdf.clp, &class_name, &signal_name, args_ptr, i64(arg_info.len))
		register_signal_method(&class_name, sig)
		for name in names {
			drop_name(name)
			heap_free(voidptr(name))
		}
		drop_name(&signal_name)
		count++
	}
	return count
}

fn register_signal_method(class_name &StringName, sig SignalRecord) {
	method_reg := gdf.classdb_register_extension_class_method
	if method_reg == unsafe { nil } {
		return
	}
	name := StringName.new(sig.name)
	defer {
		drop_name(&name)
	}
	mut minfo := method_info_for(&name, false, false)
	minfo.call_func = signal_call
	minfo.ptrcall_func = signal_ptrcall
	minfo.argument_count = u32(sig.args.len)
	method_reg(gdf.clp, class_name, &minfo)
	// TODO(phase3): build argument_info/arguments_metadata arrays for typed
	// signals so the Inspector shows argument names and types.
}

// signal_call is the varargs-safe entry point. It fills a successful error and
// TODO(phase3): emits the signal through the object's Signal API.
fn signal_call(_userdata voidptr, _instance voidptr, _args &&Variant, _count i64, _ret &Variant,
	err &GDExtensionCallError) {
	if err != unsafe { nil } {
		unsafe {
			*err = GDExtensionCallError{
				error: GDExtensionCallErrorType.gdextension_call_ok
			}
		}
	}
}

fn signal_ptrcall(_userdata voidptr, _instance voidptr, _args &GDExtensionConstTypePtr, _ret voidptr) {
	// TODO(phase3): emit the signal from the typed path. Signals themselves are
	// never varargs, so ptrcall is safe here; other vararg methods must leave
	// ptrcall_func nil (see allows_ptrcall).
}
