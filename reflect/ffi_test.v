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

fn must_variant_type(code VTypeCode) GDExtensionVariantType {
	return code_to_variant_type(code) or {
		panic('expected a variant type for code ${int(code)}')
	}
}

fn test_primitive_codes_map_to_variant_types() {
	assert must_variant_type(.bool) == GDExtensionVariantType.type_bool
	assert must_variant_type(.int) == GDExtensionVariantType.type_int
	assert must_variant_type(.i64) == GDExtensionVariantType.type_int
	assert must_variant_type(.f32) == GDExtensionVariantType.type_float
	assert must_variant_type(.f64) == GDExtensionVariantType.type_float
	assert must_variant_type(.string) == GDExtensionVariantType.type_string
	assert must_variant_type(.voidptr) == GDExtensionVariantType.type_object
}

fn test_unsupported_code_returns_none() {
	assert code_to_variant_type(.unknown) == none
}

fn test_bind_key_includes_hash() {
	a := bind_key('Node', 'get_name', u64(1))
	b := bind_key('Node', 'get_name', u64(2))
	assert a != b
	assert a == 'Node::get_name::1'
}

fn test_ptrcall_without_interface_reports_error() {
	mut table := ApiTable{}
	table.add(MethodRow{
		class:           'Node'
		method:          'sample'
		hash:            u64(123)
		ptrcall_enabled: true
	})
	mut failed := false
	ptrcall_method(&table, unsafe { nil }, 'Node', 'sample', [], unsafe { nil }) or {
		failed = true
	}
	assert failed
}

fn test_unknown_method_reports_error() {
	table := ApiTable{}
	mut failed := false
	ptrcall_method(&table, unsafe { nil }, 'Missing', 'method', [], unsafe { nil }) or {
		failed = true
	}
	assert failed
}

fn test_bind_cache_can_be_cleared() {
	reflect_binds['stale'] = unsafe { nil }
	clear_bind_cache()
	assert 'stale' !in reflect_binds
}
