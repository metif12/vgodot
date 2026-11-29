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

// VirtualRecord describes one Godot virtual method found on a V struct.
pub struct VirtualRecord {
mut:
	method_name string
	godot_name  string
	argc        int
	codes       []int = []int{}
	kinds       []int = []int{}
	ret         int
	handler     voidptr
}

// godot_virtual_name maps a V method name to the leading-underscore name Godot
// uses in ClassDB. The sets are the ones already verified in guest/meta.v.
pub fn godot_virtual_name(method string) string {
	if method == '' {
		return ''
	}
	if method.starts_with('_') {
		return method
	}
	if virtual_zero(method) || virtual_delta(method) || virtual_input(method) || method == 'notification' {
		return '_${method}'
	}
	return ''
}

// v_virtual_name is the inverse mapping, used by dispatch and by tests.
pub fn v_virtual_name(godot_name string) string {
	if !godot_name.starts_with('_') || godot_name.len < 2 {
		return ''
	}
	plain := godot_name[1..]
	if godot_virtual_name(plain) == godot_name {
		return plain
	}
	return ''
}

// collect_virtuals records the virtual methods of T in info. Comptime facts
// are from spikes/README.md: `$for method in T.methods`, `$for param in
// method.params` (numeric type codes) and `$if method.args[i].typ is T`.
// `$for arg in method.args` is rejected by V 0.5.2 and is not used here.
pub fn collect_virtuals[T](info &NativeClassInfo) {
	$for method in T.methods {
		name := godot_virtual_name(method.name)
		// No `continue` inside `$for`: V 0.5.2 emits a raw C `continue` there,
		// which fails to compile because the comptime loop is unrolled.
		if name != '' {
			mut rec := VirtualRecord{
				method_name: method.name
				godot_name:  name
				ret:         ret_none
			}
			$for param in method.params {
				rec.codes << param.typ
			}
			$if method.args.len == 0 {
				rec.argc = 0
			}
			$if method.args.len == 1 {
				rec.argc = 1
				$if method.args[0].typ is bool {
					rec.kinds << kind_bool
				}
				$if method.args[0].typ is int {
					rec.kinds << kind_int
				}
				$if method.args[0].typ is i64 {
					rec.kinds << kind_i64
				}
				$if method.args[0].typ is f32 {
					rec.kinds << kind_f32
				}
				$if method.args[0].typ is f64 {
					rec.kinds << kind_f64
				}
				$if method.args[0].typ is string {
					rec.kinds << kind_string
				}
				$if method.args[0].typ is voidptr {
					rec.kinds << kind_object
				}
			}
			$if method.args.len == 2 {
				rec.argc = 2
			}
			$if method.return_type is bool {
				rec.ret = ret_bool
			}
			$if method.return_type is int {
				rec.ret = ret_number
			}
			$if method.return_type is i64 {
				rec.ret = ret_number
			}
			$if method.return_type is f32 {
				rec.ret = ret_number
			}
			$if method.return_type is f64 {
				rec.ret = ret_number
			}
			$if method.return_type is string {
				rec.ret = ret_string
			}
			// TODO(phase3): generate a typed thunk per method signature and
			// store its address in rec.handler. V cannot take the address of a
			// method selected by comptime name, so this needs a generated table.
			held := unsafe { &VirtualRecord(heap_alloc(int(sizeof(VirtualRecord)))) }
			unsafe {
				*held = rec
			}
			info.virtuals[name] = voidptr(held)
			info.virtual_records << held
		}
	}
}

// virtual_data is registered as get_virtual_call_data_func. It resolves the
// StringName Godot passes to the record built by collect_virtuals.
fn classapi_virtual_data(userdata voidptr, name voidptr, _hash u32) voidptr {
	if userdata == unsafe { nil } || name == unsafe { nil } {
		return unsafe { nil }
	}
	info := unsafe { &NativeClassInfo(userdata) }
	return info.virtuals[read_name(name)] or { unsafe { nil } }
}

// virtual_call is registered as call_virtual_with_data_func. The call shape is
// the same one used by bridge/classes.v for the ScriptLanguage layer.
fn virtual_call(instance voidptr, _name voidptr, method_data voidptr, args voidptr, ret voidptr) {
	attach_gc_thread()
	if method_data == unsafe { nil } {
		return
	}
	rec := unsafe { &VirtualRecord(method_data) }
	if rec.handler == unsafe { nil } {
		write_stub(ret, rec.ret)
		return
	}
	call := Call{
		instance: instance
		args:     args
		ret:      ret
	}
	handler := unsafe { CallHandler(rec.handler) }
	handler(call)
}
