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

// property_hint maps an @[ExportRange] / @[ExportEnum] hint name onto the
// PropertyHint codes already used by bridge/instance_props.v.
pub fn property_hint(name string) u32 {
	return hint_code(name)
}

// property_usage is PROPERTY_USAGE_DEFAULT | PROPERTY_USAGE_SCRIPT_VARIABLE,
// the usage mask used by the inherited script property list.
pub fn property_usage() u32 {
	return u32(4102)
}

// register_properties registers every exported PropRecord of the plan with
// classdb_register_extension_class_property. Setter/getter are nil here:
// TODO(phase3) wire native struct fields to set_func/get_func.
pub fn register_properties(info &NativeClassInfo) int {
	if info == unsafe { nil } || gdf == unsafe { nil } {
		return 0
	}
	register := gdf.classdb_register_extension_class_property
	if register == unsafe { nil } {
		return 0
	}
	class_name := StringName.new(info.class_name)
	defer {
		drop_name(&class_name)
	}
	mut count := 0
	for prop in info.props {
		if !prop.exported {
			continue
		}
		mut prop_name := StringName.new(prop.name)
		mut pinfo := GDExtensionPropertyInfo{
			type_: variant_type_of(prop.typ)
			name:  &prop_name
			hint:  property_hint(prop.hint)
			usage: property_usage()
		}
		if prop.hint_string != '' {
			hint_text := String.new(prop.hint_string)
			pinfo.hint_string = &hint_text
			register(gdf.clp, &class_name, &pinfo, unsafe { nil }, unsafe { nil })
			hint_text.deinit()
		} else {
			register(gdf.clp, &class_name, &pinfo, unsafe { nil }, unsafe { nil })
		}
		drop_name(&prop_name)
		count++
	}
	return count
	// TODO(phase3): class_name-based object properties (Node, custom classes)
	// need GDExtensionPropertyInfo.class_name, not type_object alone.
}
