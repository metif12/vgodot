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

// S1 verified composite types get large, unstable comptime ids.
const composite_id = 251668994

struct Pair {
	a int
	b int
}

// composite_code models the large, unstable id V generates for a struct.
// The compiler warning that 251668994 is not a VTypeCode member is expected:
// it is precisely the unsupported case choose_path must route to dynamic_call.
fn composite_code() VTypeCode {
	return unsafe { VTypeCode(composite_id) }
}

fn assert_missing(table &ApiTable, class string, method string) {
	if row := table.find(class, method) {
		assert false, 'unexpected row found: ${row.class}.${row.method}'
	}
}

fn test_verified_type_codes() {
	assert int(VTypeCode.voidptr) == 2
	assert int(VTypeCode.i8) == 5
	assert int(VTypeCode.i16) == 6
	assert int(VTypeCode.int) == 8
	assert int(VTypeCode.i64) == 9
	assert int(VTypeCode.u8) == 11
	assert int(VTypeCode.u16) == 12
	assert int(VTypeCode.u64) == 14
	assert int(VTypeCode.f32) == 16
	assert int(VTypeCode.f64) == 17
	assert int(VTypeCode.bool) == 19
	assert int(VTypeCode.string) == 21
	assert int(VTypeCode.unknown) == 0
}

fn test_code_of() {
	assert code_of[voidptr]() == .voidptr
	assert code_of[i8]() == .i8
	assert code_of[i16]() == .i16
	assert code_of[int]() == .int
	assert code_of[i64]() == .i64
	assert code_of[u8]() == .u8
	assert code_of[u16]() == .u16
	assert code_of[u64]() == .u64
	assert code_of[f32]() == .f32
	assert code_of[f64]() == .f64
	assert code_of[bool]() == .bool
	assert code_of[string]() == .string
	assert code_of[Pair]() == .unknown
}

fn test_is_primitive() {
	for code in [VTypeCode.voidptr, .i8, .i16, .int, .i64, .u8, .u16, .u64, .f32, .f64, .bool,
		.string] {
		assert is_primitive(code)
	}
	assert !is_primitive(.unknown)
	assert !is_primitive(composite_code())
}

fn test_table_add_find() {
	mut table := ApiTable{}
	table.add(MethodRow{
		class:           'Node'
		method:          'get_name'
		hash:            0x1234
		arg_codes:       []
		ret_code:        .string
		is_vararg:       false
		ptrcall_enabled: true
	})
	table.add(MethodRow{
		class:           'Node'
		method:          'print'
		hash:            0x5678
		arg_codes:       [composite_code()]
		ret_code:        .unknown
		is_vararg:       true
		ptrcall_enabled: true
	})

	found := table.find('Node', 'get_name') or {
		panic('expected Node.get_name in table')
	}
	assert found.hash == u64(0x1234)
	assert found.ret_code == .string
	assert !found.is_vararg
	assert table.rows.len == 2
	assert_missing(&table, 'Node', 'missing')
	assert_missing(&table, 'Sprite2D', 'get_name')
}

fn test_choose_ptrcall() {
	row := MethodRow{
		class:           'Node2D'
		method:          'set_position'
		hash:            0x99
		arg_codes:       [VTypeCode.int, .f64, .string]
		ret_code:        .bool
		is_vararg:       false
		ptrcall_enabled: true
	}
	assert choose_path(&row) == .ptrcall

	void_row := MethodRow{
		class:           'Node'
		method:          'queue_free'
		hash:            0x100
		arg_codes:       []
		ret_code:        .unknown
		is_vararg:       false
		ptrcall_enabled: true
	}
	assert choose_path(&void_row) == .ptrcall
}

fn test_choose_dynamic_for_bad_arg() {
	row := MethodRow{
		class:           'Node'
		method:          'set_meta'
		hash:            0x200
		arg_codes:       [VTypeCode.int, composite_code()]
		ret_code:        .unknown
		is_vararg:       false
		ptrcall_enabled: true
	}
	assert choose_path(&row) == .dynamic_call
}

fn test_choose_dynamic_for_bad_ret() {
	row := MethodRow{
		class:           'Node'
		method:          'custom'
		hash:            0x300
		arg_codes:       [VTypeCode.int]
		ret_code:        composite_code()
		is_vararg:       false
		ptrcall_enabled: true
	}
	assert choose_path(&row) == .dynamic_call
}

fn test_choose_dynamic_when_ptrcall_disabled() {
	row := MethodRow{
		class:           'Node'
		method:          'disabled'
		hash:            0x400
		arg_codes:       [VTypeCode.int]
		ret_code:        .int
		is_vararg:       false
		ptrcall_enabled: false
	}
	assert choose_path(&row) == .dynamic_call
}

fn test_vararg_always_wins() {
	row := MethodRow{
		class:           'Node'
		method:          'print'
		hash:            0x500
		arg_codes:       [composite_code(), composite_code()]
		ret_code:        .int
		is_vararg:       true
		ptrcall_enabled: false
	}
	assert choose_path(&row) == .vararg_call
}
