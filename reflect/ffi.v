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

// Phase 2 FFI wiring. The compact ApiTable (api_table.v) plus the verified
// call-path selection (dispatch.v) are connected to the real GDExtension
// interface functions loaded from Godot.

__global (
	reflect_binds = map[string]voidptr{}
)

// clears the method-bind cache. Call when a library is reloaded.
pub fn clear_bind_cache() {
	reflect_binds = map[string]voidptr{}
}

// code_to_variant_type maps a pinned V comptime type code to the Godot
// Variant type used by the dynamic call path. Composite types are unsupported.
pub fn code_to_variant_type(code VTypeCode) ?GDExtensionVariantType {
	return match code {
		.bool { GDExtensionVariantType.type_bool }
		.int, .i8, .i16, .i64, .u8, .u16, .u64 { GDExtensionVariantType.type_int }
		.f32, .f64 { GDExtensionVariantType.type_float }
		.string { GDExtensionVariantType.type_string }
		.voidptr { GDExtensionVariantType.type_object }
		else { none }
	}
}

// bind_key identifies a cached method bind. The hash is part of the key so a
// Godot version change can never reuse a bind from another version.
fn bind_key(class string, method string, hash u64) string {
	return '${class}::${method}::${hash}'
}

// method_bind resolves and caches classdb_get_method_bind results.
fn method_bind(class string, method string, hash u64) ?voidptr {
	if gdf == unsafe { nil } || gdf.classdb_get_method_bind == unsafe { nil } {
		return none
	}
	key := bind_key(class, method, hash)
	if cached := reflect_binds[key] {
		return cached
	}
	class_name := StringName.new(class)
	defer {
		class_name.deinit()
	}
	method_name := StringName.new(method)
	defer {
		method_name.deinit()
	}
	bind := gdf.classdb_get_method_bind(&class_name, &method_name, i64(hash))
	if bind == unsafe { nil } {
		return none
	}
	reflect_binds[key] = bind
	return bind
}

// ptrcall_method calls a non-vararg method through the typed fast path.
// args contains pointers to values of the exact declared types.
pub fn ptrcall_method(table &ApiTable, object voidptr, class string, method string, args []voidptr, ret voidptr) ! {
	row := table.find(class, method) or {
		return error('unknown method ${class}.${method}')
	}
	if choose_path(row) != .ptrcall {
		return error('${class}.${method} cannot use ptrcall')
	}
	if gdf == unsafe { nil } || gdf.object_method_bind_ptrcall == unsafe { nil } {
		return error('GDExtension interface not loaded')
	}
	bind := method_bind(class, method, row.hash) or {
		return error('method bind unavailable for ${class}.${method}')
	}
	mut arg_ptr := &GDExtensionConstTypePtr(unsafe { nil })
	if args.len > 0 {
		arg_ptr = unsafe { &args[0] }
	}
	gdf.object_method_bind_ptrcall(bind, object, arg_ptr, ret)
}

// call_method_dynamic marshals typed arguments into Variants and uses Godot's
// dynamic call path. It is required for varargs and for composite argument
// types. The caller owns `ret` and every entry of `args`.
pub fn call_method_dynamic(table &ApiTable, object voidptr, class string, method string, args []voidptr, ret voidptr) !GDExtensionCallError {
	row := table.find(class, method) or {
		return error('unknown method ${class}.${method}')
	}
	if gdf == unsafe { nil } || gdf.object_method_bind_call == unsafe { nil } {
		return error('GDExtension interface not loaded')
	}
	bind := method_bind(class, method, row.hash) or {
		return error('method bind unavailable for ${class}.${method}')
	}
	mut variants := []Variant{cap: args.len}
	defer {
		for mut item in variants {
			item.deinit()
		}
	}
	for i, arg in args {
		code := if i < row.arg_codes.len { row.arg_codes[i] } else { VTypeCode.unknown }
		variant_type := code_to_variant_type(code) or {
			return error('unsupported argument type for ${class}.${method} at index ${i}')
		}
		constructor := gdf.get_variant_from_type_constructor(variant_type)
		mut value := Variant{}
		constructor(GDExtensionUninitializedVariantPtr(&value), arg)
		variants << value
	}
	variant_args := unsafe { &&Variant(if variants.len > 0 { voidptr(&variants[0]) } else { nil }) }
	mut call_error := GDExtensionCallError{}
	gdf.object_method_bind_call(bind, object, variant_args, i64(variants.len), ret, &call_error)
	return call_error
}

// call_auto selects the path from the row and returns true when Godot reported
// no call error. It is the convenience entry point for generic callers.
pub fn call_auto(table &ApiTable, object voidptr, class string, method string, args []voidptr, ret voidptr) !bool {
	row := table.find(class, method) or {
		return error('unknown method ${class}.${method}')
	}
	if choose_path(row) == .ptrcall {
		ptrcall_method(table, object, class, method, args, ret)!
		return true
	}
	call_error := call_method_dynamic(table, object, class, method, args, ret)!
	return call_error.error == .gdextension_call_ok
}
