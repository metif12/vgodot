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

// GodotRef ties a V value to a Godot Object pointer. `live` is the local
// validity guard; `retained` records a RefCounted.reference() that must be
// balanced by unreference() when the wrapper is released.
pub struct GodotRef[T] {
	ptr      voidptr = unsafe { nil }
	live     bool
	retained bool
}

// godot_ref wraps ptr. A nil pointer produces an invalid ref. When T is a
// RefCounted, the pointer is retained through the generated reference() method
// (extension/_RefCounted.v); other classes rely on instance-binding callbacks.
pub fn godot_ref[T](ptr voidptr) GodotRef[T] {
	mut r := GodotRef[T]{
		ptr:  ptr
		live: ptr != unsafe { nil }
	}
	if r.live {
		r.retained = safety_retain[T](ptr)
	}
	return r
}

// is_valid reports whether the ref still guards an object. With the interface
// loaded this also asks Godot through validate_object(); before setup() only
// the local guard is checked, which keeps pure tests and early startup safe.
pub fn (r GodotRef[T]) is_valid() bool {
	if !r.live || r.ptr == unsafe { nil } {
		return false
	}
	return validate_object(r.ptr)
}

// get returns the wrapped pointer viewed as T, or none when the guard failed.
// V 0.5 splits Option from Result, so the structured reason lives in
// last_error() instead of being carried by this Option.
pub fn (r GodotRef[T]) get() ?T {
	if !r.is_valid() {
		return none
	}
	return object_as[T](r.ptr)
}

// last_error returns the structured reason why get() would return none.
pub fn (r GodotRef[T]) last_error() SafetyError {
	// A nil pointer is the more specific reason: godot_ref() marks it !live too.
	if r.ptr == unsafe { nil } {
		return safety_error(.null_pointer, '')
	}
	if !r.live {
		return safety_error(.released_ref, '')
	}
	if !validate_object(r.ptr) {
		return safety_error(.invalid_instance, '')
	}
	return safety_error(.ok, '')
}

// release drops the local guard and balances a RefCounted reference. It is
// idempotent: a second call does not unreference twice.
// TODO(phase3): hook release() into the instance-binding reference/free
// callbacks (bridge/binding.v) so scope exit is automatic rather than explicit.
pub fn (mut r GodotRef[T]) release() {
	if r.ptr != unsafe { nil } && r.retained {
		safety_release[T](r.ptr)
	}
	r.retained = false
	r.live = false
}

fn safety_retain[T](ptr voidptr) bool {
	$if T is RefCounted {
		if gdf != unsafe { nil } && ptr != unsafe { nil } {
			mut held := object_as[RefCounted](ptr)
			return held.reference()
		}
	} $else {
		// TODO(phase3): plain Objects use binding.reference_callback rather
		// than the RefCounted.reference() method bind.
	}
	return false
}

fn safety_release[T](ptr voidptr) bool {
	$if T is RefCounted {
		if gdf != unsafe { nil } && ptr != unsafe { nil } {
			mut held := object_as[RefCounted](ptr)
			return held.unreference()
		}
	} $else {
		// TODO(phase3): mirror binding.free_callback for plain Objects.
	}
	return false
}
