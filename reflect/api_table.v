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

// MethodRow is one compact registry entry. It replaces a generated typed
// wrapper per method (DESIGN.md: "No giant generated tree").
// hash comes from extension_api.json and is later handed to
// classdb_get_method_bind together with the StringName of class and method.
// A .unknown ret_code means "no return value".
pub struct MethodRow {
pub:
	class           string
	method          string
	hash            u64
	arg_codes       []VTypeCode
	ret_code        VTypeCode
	is_vararg       bool
	ptrcall_enabled bool
}

// ApiTable is a small in-memory prototype registry with no Godot FFI
// dependency. The engine side is wired up later via extension/interface.v.
pub struct ApiTable {
pub mut:
	rows []MethodRow
}

pub fn (mut table ApiTable) add(row MethodRow) {
	table.rows << row
}

// find returns a borrowed row, valid until the table is next modified.
// The key is (class, method) because method names are not unique across
// Godot classes.
pub fn (table &ApiTable) find(class string, method string) ?&MethodRow {
	for i, row in table.rows {
		if row.class == class && row.method == method {
			return &table.rows[i]
		}
	}
	return none
}
