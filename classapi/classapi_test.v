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

struct ClassApiProbe {
mut:
	value int
}

fn (p &ClassApiProbe) ready() {}

fn (p &ClassApiProbe) process(_delta f64) {}

fn (p &ClassApiProbe) helper(_value int) {}

fn test_classapi_class_name_derivation() {
	assert derive_class_name[ClassApiProbe]('') == 'ClassApiProbe'
	assert derive_class_name[ClassApiProbe]('Custom') == 'Custom'
	assert derive_class_name[ClassApiProbe]('') != 'Custom'
}

fn test_classapi_virtual_name_mapping() {
	assert godot_virtual_name('ready') == '_ready'
	assert godot_virtual_name('_ready') == '_ready'
	assert godot_virtual_name('process') == '_process'
	assert godot_virtual_name('physics_process') == '_physics_process'
	assert godot_virtual_name('input') == '_input'
	assert godot_virtual_name('notification') == '_notification'
	assert godot_virtual_name('helper') == ''
	assert godot_virtual_name('') == ''
	assert v_virtual_name('_process') == 'process'
	assert v_virtual_name('process') == ''
	assert v_virtual_name('_') == ''
}

fn test_classapi_collect_virtuals_without_godot() {
	info := new_class_info('ClassApiProbe', 'Node')
	defer {
		dispose_class_info(info)
	}
	collect_virtuals[ClassApiProbe](info)
	assert info.class_name == 'ClassApiProbe'
	assert info.base_name == 'Node'
	assert info.virtual_records.len == 2
	assert info.virtuals.len == 2
	assert '_ready' in info.virtuals
	assert '_process' in info.virtuals
	assert !('_helper' in info.virtuals)
	rec := unsafe { &VirtualRecord(info.virtuals['_process']) }
	assert rec.method_name == 'process'
	assert rec.godot_name == '_process'
	assert rec.argc == 1
	assert rec.codes.len == 1
	assert rec.kinds.len == 1
	assert rec.kinds[0] == kind_f64
	assert rec.ret == ret_none
}

fn test_classapi_property_and_call_path_helpers() {
	assert property_hint('range') == 1
	assert property_hint('enum') == 2
	assert property_hint('') == 0
	assert property_usage() == u32(4102)
	assert allows_ptrcall(false)
	assert !allows_ptrcall(true)
	assert method_flags(false, false) == u32(GDExtensionClassMethodFlags.gdextension_method_flag_normal)
	assert method_flags(true, false) & u32(GDExtensionClassMethodFlags.gdextension_method_flag_vararg) != 0
	assert method_flags(false, true) & u32(GDExtensionClassMethodFlags.gdextension_method_flag_const) != 0
	empty_name := StringName{}
	minfo := method_info_for(&empty_name, true, false)
	assert minfo.method_flags & u32(GDExtensionClassMethodFlags.gdextension_method_flag_vararg) != 0
}
