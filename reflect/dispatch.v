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

// CallPath is chosen once at registration time, never per call (DESIGN.md).
pub enum CallPath {
	ptrcall
	dynamic_call
	vararg_call
}

// choose_path is pure: it reads only the row and decides how to invoke it.
// Precedence: vararg wins unconditionally, then unsupported types force the
// dynamic Variant path, otherwise ptrcall is used.
//
// TODO(godot ffi): connect the three paths to the real interface (names taken
// from extension/interface.v and the wrappers in runtime/):
//   - ptrcall: gdf.classdb_get_method_bind(&classname, &fnname, i64(hash))
//              then gdf.object_method_bind_ptrcall(bind, instance, arg_ptr, ret_ptr)
//   - dynamic: gdf.get_variant_from_type_constructor(variant_type) builds each
//              Variant argument, then gdf.object_method_bind_call(bind,
//              instance, variant_args, argc, ret_ptr, &err) with a filled
//              GDExtensionCallError
//   - vararg:  the same gdf.object_method_bind_call path; ptrcall is illegal
//              for varargs (gdext-v#19)
// Bind pointers are cached by runtime/runtime.v:class_method_bind.
pub fn choose_path(row &MethodRow) CallPath {
	if row.is_vararg {
		return .vararg_call
	}
	if !ptrcall_supported(row) {
		return .dynamic_call
	}
	return .ptrcall
}

// ptrcall_supported checks that every argument and the return value has a
// known C layout. A .unknown ret_code means "no return value", which ptrcall
// represents with a nil ret pointer (see runtime/call.v:call_none).
fn ptrcall_supported(row &MethodRow) bool {
	if !row.ptrcall_enabled {
		return false
	}
	for code in row.arg_codes {
		if !is_primitive(code) {
			return false
		}
	}
	return row.ret_code == .unknown || is_primitive(row.ret_code)
}
