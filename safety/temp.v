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

// TempName owns a Godot StringName until cleanup(). The intended use is
// `mut t := new_temp_name('x'); defer { t.cleanup() }`, which removes the
// manual `deinit()` call from every Godot invocation.
pub struct TempName {
mut:
	value StringName
	live  bool
}

// TempString owns a Godot String until cleanup().
pub struct TempString {
mut:
	value String
	live  bool
}

// TempVariant owns a Godot Variant until cleanup().
pub struct TempVariant {
mut:
	value Variant
	live  bool
}

// new_temp_name builds a temporary StringName. Before setup() no interface
// call is made, so the value stays zeroed and only the state machine is live.
pub fn new_temp_name(text string) TempName {
	mut t := TempName{ live: true }
	if gdf != unsafe { nil } {
		t.value = StringName.new(text)
	}
	return t
}

// new_temp_string builds a temporary Godot String.
pub fn new_temp_string(text string) TempString {
	mut t := TempString{ live: true }
	if gdf != unsafe { nil } {
		t.value = String.new(text)
	}
	return t
}

// new_temp_variant takes ownership of value; the caller must not deinit it.
pub fn new_temp_variant(value Variant) TempVariant {
	return TempVariant{
		value: value
		live:  true
	}
}

pub fn (t &TempName) is_live() bool {
	return t.live
}

pub fn (t &TempName) get() ?&StringName {
	if !t.live {
		return none
	}
	return &t.value
}

pub fn (mut t TempName) cleanup() {
	if !t.live {
		return
	}
	safety_drop_temp(&t.value)
	t.live = false
}

pub fn (t &TempString) is_live() bool {
	return t.live
}

pub fn (t &TempString) get() ?&String {
	if !t.live {
		return none
	}
	return &t.value
}

pub fn (mut t TempString) cleanup() {
	if !t.live {
		return
	}
	safety_drop_temp(&t.value)
	t.live = false
}

pub fn (t &TempVariant) is_live() bool {
	return t.live
}

pub fn (t &TempVariant) get() ?&Variant {
	if !t.live {
		return none
	}
	return &t.value
}

pub fn (mut t TempVariant) cleanup() {
	if !t.live {
		return
	}
	safety_drop_temp(&t.value)
	t.live = false
}

// safety_drop_temp destroys a Godot temporary through the wrappers the module
// already owns: drop_name for StringName (classapi/class_info.v), deinit for
// String and Variant (generated in extension/). It is a no-op before setup(),
// so defer blocks are safe even on a path that never reaches Godot.
// The name is deliberately distinct from classapi's drop_name.
pub fn safety_drop_temp[T](temp &T) {
	if gdf == unsafe { nil } {
		return
	}
	$if T is StringName {
		drop_name(temp)
	} $else $if T is String {
		temp.deinit()
	} $else $if T is Variant {
		temp.deinit()
	} $else {
		// TODO(phase3): add a destructor branch when another temporary type
		// gains a generated deinit().
	}
}
