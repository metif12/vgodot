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

// SafetyCode is the small, binding-owned vocabulary for guard failures. It is
// intentionally not the generated GDError enum in extension/_gen_enums.v:
// those are Godot's engine codes, these are local guard outcomes.
pub enum SafetyCode {
	ok
	null_pointer
	released_ref
	invalid_instance
	interface_unavailable
	refcount_failed
	temp_double_release
	unsupported_temp
}

// SafetyError is a structured guard failure with optional context text.
pub struct SafetyError {
pub:
	code    SafetyCode
	context string
}

// safety_error builds a SafetyError. The prefix keeps it clear of any future
// engine-error helper in the generated tree.
pub fn safety_error(code SafetyCode, context string) SafetyError {
	return SafetyError{
		code:    code
		context: context
	}
}

pub fn (e SafetyError) is_ok() bool {
	return e.code == .ok
}

// describe renders an error for logging or for a Result's message.
pub fn describe(err SafetyError) string {
	base := match err.code {
		.ok { 'no error' }
		.null_pointer { 'object pointer is null' }
		.released_ref { 'reference was released' }
		.invalid_instance { 'Godot rejected the object instance' }
		.interface_unavailable { 'GDExtension interface is not loaded' }
		.refcount_failed { 'reference count operation failed' }
		.temp_double_release { 'temporary was already released' }
		.unsupported_temp { 'temporary type has no destructor' }
	}
	if err.context == '' {
		return base
	}
	return '${base}: ${err.context}'
}

// validate_object checks a raw object pointer. With the interface loaded it
// calls Godot's is_instance_valid utility (extension/_gen_functions.v:1805),
// which is the canonical "has not been deleted" check. Before setup() it falls
// back to the local pointer guard so pure tests and early startup stay safe.
pub fn validate_object(ptr voidptr) bool {
	if ptr == unsafe { nil } {
		return false
	}
	if gdf == unsafe { nil } {
		return true
	}
	return is_instance_valid(Object{ ptr: ptr })
}

// safe_call is a placeholder for the guarded call path described in DESIGN.md.
// TODO(phase3): fill a GDExtensionCallError from the ptrcall/dynamic_call path
// and map its error field into SafetyCode instead of relying only on
// validate_object; varargs must always take the dynamic path (gdext-v#19).
pub fn safe_call[T](ptr voidptr, body fn (T) T) !T {
	if !validate_object(ptr) {
		return error(describe(safety_error(.invalid_instance, '')))
	}
	return body(object_as[T](ptr))
}
