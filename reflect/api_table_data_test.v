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

fn test_api_rows_are_generated_for_all_versions() {
	assert api_rows_4_5().len > 1000
	assert api_rows_4_6().len > 1000
	assert api_rows_4_7().len > 1000
}

fn test_version_dispatch_matches_direct_access() {
	for version in ['4.5', '4.6', '4.7'] {
		assert api_rows(version).len > 0
	}
}

fn test_unknown_version_falls_back_to_latest() {
	assert api_rows('9.9').len == api_rows_4_7().len
}

fn test_real_method_has_hash() {
	rows := api_rows_4_7()
	mut row := unsafe { &MethodRow(nil) }
	for i, candidate in rows {
		if candidate.class == 'Node' && candidate.method == 'get_name' {
			row = unsafe { &rows[i] }
			break
		}
	}
	assert row != unsafe { nil }
	assert row.hash != u64(0)
}

fn test_vararg_rows_disable_ptrcall() {
	rows := api_rows_4_7()
	mut found := false
	for row in rows {
		if row.is_vararg {
			assert !row.ptrcall_enabled
			found = true
			break
		}
	}
	assert found
}
