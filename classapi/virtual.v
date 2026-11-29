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

// classapi_dispatch_record is the phase-3 handoff between the Godot callback
// virtual_call (which owns method_data) and the generic thunk. `Call` is the
// older bridge shape and has no name field, so the record itself carries the
// runtime method name, argument kinds and return kind. virtual_call sets this
// for the duration of one callback; the thunk never owns it.
// TODO(phase4): make the handoff per-callback instead of module-global so
// re-entrant virtuals from different Godot worker threads cannot interleave.
__global (
	classapi_dispatch_record &VirtualRecord = unsafe { nil }
)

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

// VirtualArg is a decoded Godot argument. The thunk reads one of these fields
// according to the comptime type of the matching V method parameter.
struct VirtualArg {
mut:
	kind int
	b    bool
	i    i64
	f    f64
	s    string
	o    voidptr
}

// VirtualResult is the value produced by a virtual method, normalised so the
// thunk can write it into Godot's return slot through one helper.
struct VirtualResult {
mut:
	kind int
	b    bool
	i    i64
	s    string
}

// capture_virtual_result infers the V method's return type and records it.
// Using a generic here keeps the per-signature dispatch branches short: every
// branch is just `capture_virtual_result(mut result, obj.$method(args...))`.
fn capture_virtual_result[T](mut result VirtualResult, value T) {
	$if T is bool {
		result.kind = ret_bool
		result.b = value
	} $else $if T is int {
		result.kind = ret_number
		result.i = i64(value)
	} $else $if T is i64 {
		result.kind = ret_number
		result.i = value
	} $else $if T is f32 {
		result.kind = ret_number
		result.i = i64(value)
	} $else $if T is f64 {
		result.kind = ret_number
		result.i = i64(value)
	} $else $if T is string {
		result.kind = ret_string
		result.s = value
	} $else $if T is voidptr {
		result.kind = ret_pointer
	} $else {
		result.kind = ret_none
	}
}

// write_virtual_result writes a captured value, or falls back to write_stub
// for void and unsupported returns.
fn write_virtual_result(dest voidptr, result VirtualResult, fallback int) {
	if dest == unsafe { nil } {
		return
	}
	match result.kind {
		ret_bool { write_bool(dest, result.b) }
		ret_number { write_number(dest, result.i) }
		ret_string {
			if godot_host.api.string_new != unsafe { nil } {
				write_string(dest, result.s)
			} else {
				zero(dest, 8)
			}
		}
		ret_pointer { write_pointer(dest, unsafe { nil }) }
		else { write_stub(dest, fallback) }
	}
}

// decode_virtual_arg reads one Godot argument pointer using the kind recorded
// by collect_virtuals, with the numeric comptime code as a fallback.
fn decode_virtual_arg(value voidptr, kind int, code int) VirtualArg {
	mut a := VirtualArg{ kind: kind }
	if value == unsafe { nil } {
		return a
	}
	unsafe {
		match kind {
			kind_bool { a.b = (&u8(value))[0] != 0 }
			kind_int { a.i = i64((&int(value))[0]) }
			kind_i64 { a.i = (&i64(value))[0] }
			kind_f32 { a.f = f64((&f32(value))[0]) }
			kind_f64 { a.f = (&f64(value))[0] }
			kind_object { a.o = (&voidptr(value))[0] }
			kind_string {
				if godot_host.api.string_read != unsafe { nil } {
					a.s = read_gd_string(value)
				}
			}
			else {
				match code {
					2 { a.o = (&voidptr(value))[0] }
					5 { a.b = (&u8(value))[0] != 0 }
					8 { a.i = i64((&int(value))[0]) }
					9 { a.i = (&i64(value))[0] }
					16 { a.f = f64((&f32(value))[0]) }
					17 { a.f = (&f64(value))[0] }
					21 {
						if godot_host.api.string_read != unsafe { nil } {
							a.s = read_gd_string(value)
						}
					}
					else {}
				}
			}
		}
	}
	return a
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
			// One generic thunk handles every virtual of T. The runtime method
			// name is supplied by virtual_call through classapi_dispatch_record,
			// so the comptime loop below can select the matching `$method`.
			rec.handler = voidptr(native_virtual_dispatch[T])
			held := unsafe { &VirtualRecord(heap_alloc(int(sizeof(VirtualRecord)))) }
			unsafe {
				*held = rec
			}
			info.virtuals[name] = voidptr(held)
			info.virtual_records << held
		}
	}
}

// native_virtual_dispatch is the single typed thunk for T. V 0.5.2 lets a
// comptime method variable be called with `obj.$method(...)` inside
// `$for method in T.methods`; the runtime `if` selects the method recorded by
// virtual_call. Arguments are decoded with the recorded kinds/codes, and the
// result is normalised by capture_virtual_result before being written back.
pub fn native_virtual_dispatch[T](call Call) {
	rec := classapi_dispatch_record
	if rec == unsafe { nil } {
		write_stub(call.ret, ret_none)
		return
	}
	if call.instance == unsafe { nil } {
		write_stub(call.ret, rec.ret)
		return
	}
	mut a0 := VirtualArg{}
	mut a1 := VirtualArg{}
	if call.args != unsafe { nil } {
		if rec.argc > 0 && rec.kinds.len > 0 {
			code0 := if rec.codes.len > 0 { rec.codes[0] } else { 0 }
			a0 = decode_virtual_arg(arg(call.args, 0), rec.kinds[0], code0)
		}
		if rec.argc > 1 && rec.kinds.len > 1 {
			code1 := if rec.codes.len > 1 { rec.codes[1] } else { 0 }
			a1 = decode_virtual_arg(arg(call.args, 1), rec.kinds[1], code1)
		}
	}
	mut obj := unsafe { &T(call.instance) }
	mut result := VirtualResult{ kind: rec.ret }

	$for method in T.methods {
		if rec.method_name == method.name {
			$if method.args.len == 0 {
				$if method.return_type is void {
					obj.$method()
				} $else {
					capture_virtual_result(mut result, obj.$method())
				}
			}
			$if method.args.len == 1 {
				$if method.args[0].typ is bool {
					$if method.return_type is void {
						obj.$method(a0.b)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.b))
					}
				}
				$if method.args[0].typ is int {
					$if method.return_type is void {
						obj.$method(int(a0.i))
					} $else {
						capture_virtual_result(mut result, obj.$method(int(a0.i)))
					}
				}
				$if method.args[0].typ is i64 {
					$if method.return_type is void {
						obj.$method(a0.i)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.i))
					}
				}
				$if method.args[0].typ is f32 {
					$if method.return_type is void {
						obj.$method(f32(a0.f))
					} $else {
						capture_virtual_result(mut result, obj.$method(f32(a0.f)))
					}
				}
				$if method.args[0].typ is f64 {
					$if method.return_type is void {
						obj.$method(a0.f)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.f))
					}
				}
				$if method.args[0].typ is string {
					$if method.return_type is void {
						obj.$method(a0.s)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.s))
					}
				}
				$if method.args[0].typ is voidptr {
					$if method.return_type is void {
						obj.$method(a0.o)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.o))
					}
				}
			}
			$if method.args.len == 2 {
				$if method.args[0].typ is bool && method.args[1].typ is bool {
					$if method.return_type is void {
						obj.$method(a0.b, a1.b)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.b, a1.b))
					}
				}
				$if method.args[0].typ is int && method.args[1].typ is int {
					$if method.return_type is void {
						obj.$method(int(a0.i), int(a1.i))
					} $else {
						capture_virtual_result(mut result, obj.$method(int(a0.i), int(a1.i)))
					}
				}
				$if method.args[0].typ is i64 && method.args[1].typ is i64 {
					$if method.return_type is void {
						obj.$method(a0.i, a1.i)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.i, a1.i))
					}
				}
				$if method.args[0].typ is f32 && method.args[1].typ is f32 {
					$if method.return_type is void {
						obj.$method(f32(a0.f), f32(a1.f))
					} $else {
						capture_virtual_result(mut result, obj.$method(f32(a0.f), f32(a1.f)))
					}
				}
				$if method.args[0].typ is f64 && method.args[1].typ is f64 {
					$if method.return_type is void {
						obj.$method(a0.f, a1.f)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.f, a1.f))
					}
				}
				$if method.args[0].typ is string && method.args[1].typ is int {
					$if method.return_type is void {
						obj.$method(a0.s, int(a1.i))
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.s, int(a1.i)))
					}
				}
				$if method.args[0].typ is voidptr && method.args[1].typ is i64 {
					$if method.return_type is void {
						obj.$method(a0.o, a1.i)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.o, a1.i))
					}
				}
				$if method.args[0].typ is voidptr && method.args[1].typ is voidptr {
					$if method.return_type is void {
						obj.$method(a0.o, a1.o)
					} $else {
						capture_virtual_result(mut result, obj.$method(a0.o, a1.o))
					}
				}
				// TODO(phase4): widen the two-argument matrix to every primitive
				// pair once a virtual with that signature is actually needed.
			}
		}
	}
	write_virtual_result(call.ret, result, rec.ret)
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
// the same one used by bridge/classes.v for the ScriptLanguage layer. It hands
// the record to the thunk via classapi_dispatch_record; the Godot callback
// signature itself is unchanged.
fn virtual_call(instance voidptr, _name voidptr, method_data voidptr, args voidptr, ret voidptr) {
	attach_gc_thread()
	if method_data == unsafe { nil } {
		write_stub(ret, ret_none)
		return
	}
	rec := unsafe { &VirtualRecord(method_data) }
	if rec.handler == unsafe { nil } {
		write_stub(ret, rec.ret)
		return
	}
	classapi_dispatch_record = rec
	defer {
		classapi_dispatch_record = unsafe { nil }
	}
	call := Call{
		instance: instance
		args:     args
		ret:      ret
	}
	handler := unsafe { CallHandler(rec.handler) }
	handler(call)
}
