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

// The tests use a non-nil sentinel pointer but never dereference it. With no
// Godot interface loaded, validate_object falls back to the local pointer
// guard, so every assertion here is exercised without a running engine.
fn safety_sentinel() voidptr {
	return voidptr(0x5a5a)
}

fn test_safety_validate_object_pointers() {
	assert !validate_object(unsafe { nil })
	if gdf == unsafe { nil } {
		assert validate_object(safety_sentinel())
	}
}

fn test_safety_godot_ref_valid_and_get() {
	r := godot_ref[Object](safety_sentinel())
	assert r.is_valid()
	assert r.last_error().is_ok()
	obj := r.get() or { panic('expected a live object') }
	assert obj.ptr == safety_sentinel()
}

fn test_safety_godot_ref_invalid_and_release() {
	missing := godot_ref[Object](unsafe { nil })
	assert !missing.is_valid()
	if _ := missing.get() {
		assert false
	}
	assert missing.last_error().code == .null_pointer

	mut held := godot_ref[Object](safety_sentinel())
	assert held.is_valid()
	held.release()
	assert !held.is_valid()
	if _ := held.get() {
		assert false
	}
	assert held.last_error().code == .released_ref
	held.release()
	assert !held.is_valid()
}

fn test_safety_temp_name_cleanup_state_machine() {
	mut name := new_temp_name('Node')
	assert name.is_live()
	if value := name.get() {
		_ = value
	} else {
		assert false
	}
	name.cleanup()
	assert !name.is_live()
	if _ := name.get() {
		assert false
	}
	name.cleanup()
	assert !name.is_live()
}

fn test_safety_temp_string_and_variant_cleanup() {
	mut text := new_temp_string('hello')
	assert text.is_live()
	if value := text.get() {
		_ = value
	} else {
		assert false
	}
	text.cleanup()
	assert !text.is_live()
	text.cleanup()
	assert !text.is_live()

	mut variant := new_temp_variant(Variant{})
	assert variant.is_live()
	variant.cleanup()
	assert !variant.is_live()
	if _ := variant.get() {
		assert false
	}
}

fn test_safety_error_descriptions() {
	assert describe(safety_error(.ok, '')) == 'no error'
	assert describe(safety_error(.null_pointer, '')) == 'object pointer is null'
	assert describe(safety_error(.null_pointer, 'spawn')) == 'object pointer is null: spawn'
	assert describe(safety_error(.released_ref, '')) == 'reference was released'
	assert describe(safety_error(.released_ref, '')) != describe(safety_error(.invalid_instance, ''))
	assert !safety_error(.null_pointer, '').is_ok()
	assert safety_error(.ok, '').is_ok()
}

fn test_safety_safe_call_guard() {
	identity := fn (obj Object) Object {
		return obj
	}
	called := false
	result := safe_call[Object](safety_sentinel(), identity) or { panic('call was rejected') }
	assert result.ptr == safety_sentinel()
	assert !called

	mut rejected := false
	_ = safe_call[Object](unsafe { nil }, identity) or {
		rejected = true
		Object{}
	}
	assert rejected
}
