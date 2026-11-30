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

// Native classes get their own instance-binding callbacks. The shared
// `binding` in runtime/api_loader.v interprets its data as a ScriptResource;
// passing a native T through it would read fields at the wrong offsets. The
// classapi callbacks have the same shape but never reinterpret T.
__global (
	classapi_binding = BindingCallbacks{}
)

type BindingCreateCallback = fn (voidptr, voidptr) voidptr

type BindingFreeCallback = fn (voidptr, voidptr, voidptr)

type BindingReferenceCallback = fn (voidptr, voidptr, u8) u8

// prepare_classapi_binding installs the callbacks used as the binding token
// for native class instances. It is idempotent so a test can install an
// observer callback after setup.
pub fn prepare_classapi_binding() {
	classapi_binding.create_callback = voidptr(classapi_binding_create)
	classapi_binding.free_callback = voidptr(classapi_binding_free)
	classapi_binding.reference_callback = voidptr(classapi_binding_reference)
}

fn classapi_binding_create(_token voidptr, _object voidptr) voidptr {
	attach_gc_thread()
	// object_set_instance already stores the T pointer; no second copy is
	// needed as binding data, so return the same nil a no-op create would.
	return unsafe { nil }
}

fn classapi_binding_free(_token voidptr, _object voidptr, _instance voidptr) {
	attach_gc_thread()
	// class_free[T] owns the instance memory. This callback is the hook where
	// binding-owned resources would be released; today there are none. TODO:
	// route GodotRef release through it once the safety hooks land.
}

fn classapi_binding_reference(_token voidptr, _binding voidptr, _reference u8) u8 {
	return 1
}

// dispatch_classapi_binding_free routes destruction through the same callback
// chain a Godot-side binding free would use. It is called while the instance
// is still alive so observers can read the cleared fields.
fn dispatch_classapi_binding_free(instance voidptr) {
	callback := classapi_binding.free_callback
	if callback == unsafe { nil } {
		return
	}
	on_free := unsafe { BindingFreeCallback(callback) }
	on_free(unsafe { nil }, unsafe { nil }, instance)
}

// clear_native_fields releases V-owned values held by T before the instance
// memory is handed back. The set of owned fields comes from plan[T](), which
// is the single source of truth for every class in the module. Typed field
// access uses `$(field.name)` because V 0.5.2 does not accept `obj.field`
// inside `$for field in T.fields`.
pub fn clear_native_fields[T](instance voidptr) {
	if instance == unsafe { nil } {
		return
	}
	p := plan[T]()
	mut obj := unsafe { &T(instance) }
	$for field in T.fields {
		if plan_owns_field(p, field.name) {
			$if field.typ is string {
				unsafe {
					obj.$(field.name) = ''
				}
			} $else $if field.typ is []string {
				for i in 0 .. obj.$(field.name).len {
					unsafe {
						obj.$(field.name)[i] = ''
					}
				}
				unsafe {
					obj.$(field.name) = []string{}
				}
			} $else $if field.typ is []bool {
				unsafe {
					obj.$(field.name) = []bool{}
				}
			} $else $if field.typ is []int {
				unsafe {
					obj.$(field.name) = []int{}
				}
			} $else $if field.typ is []i64 {
				unsafe {
					obj.$(field.name) = []i64{}
				}
			} $else $if field.typ is []f32 {
				unsafe {
					obj.$(field.name) = []f32{}
				}
			} $else $if field.typ is []f64 {
				unsafe {
					obj.$(field.name) = []f64{}
				}
			} $else $if field.typ is []voidptr {
				unsafe {
					obj.$(field.name) = []voidptr{}
				}
			}
			// TODO(phase4): nested slices and slices of structs holding
			// strings need recursive cleanup; the plan records their type
			// text but no element-level destructor is available yet.
		}
	}
}
