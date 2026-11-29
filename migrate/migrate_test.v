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

struct MigrateFields {
	hp    int
	label string
	ready bool
}

struct MigrateOld {
	hp int
}

struct MigrateNew {
	hp    int
	level int
}

fn test_migrate_encode_decode_roundtrip() {
	original := MigrateFields{
		hp:    7
		label: 'guard'
		ready: true
	}
	raw := encode_state(original)!
	assert raw.contains('"hp":7')
	assert raw.contains('"label":"guard"')
	restored := decode_state[MigrateFields](raw)!
	assert restored.hp == 7
	assert restored.label == 'guard'
	assert restored.ready
	changed := MigrateFields{
		hp: 8
	}
	changed_raw := encode_state(changed)!
	changed_back := decode_state[MigrateFields](changed_raw)!
	assert changed_back.hp == 8
}

fn test_migrate_state_envelope_roundtrip() {
	payload := encode_state(MigrateFields{
		hp:    3
		label: 'vessel'
		ready: false
	})!
	raw := encode_state(State{
		version: 4
		data:    payload
	})!
	assert state_version(raw) == 4
	envelope := decode_state[State](raw)!
	assert envelope.version == 4
	assert envelope.data == payload
	inner := decode_state[MigrateFields](envelope.data)!
	assert inner.hp == 3
}

fn test_migrate_state_version_detection() {
	assert state_version('{"version":9,"data":"{}"}') == 9
	assert state_version('{"data":"{}","version":11}') == 11
	assert state_version('{"version":0,"data":""}') == 0
	assert state_version('{"data":"{}"}') == -1
	assert state_version('{not json') == -1
	assert state_version('') == -1
}

fn test_migrate_matching_version_passthrough() {
	data := '{"hp":5}'
	assert apply_migration('MigrateProbeSame', 2, 2, data)! == data
	assert default_migration(2, data)! == data
}

fn test_migrate_missing_migration_error() {
	mut saw_error := false
	apply_migration('MigrateProbeMissing', 1, 2, '{"hp":5}') or {
		saw_error = true
		assert err.msg().contains('no migration registered')
		assert err.msg().contains('MigrateProbeMissing')
	}
	assert saw_error
}

fn test_migrate_custom_migration_applied() {
	register_migration('MigrateProbeCustom', fn (old_version int, old_json string) !string {
		if old_version != 1 {
			return error('unexpected version ${old_version}')
		}
		old := decode_state[MigrateOld](old_json) or { return error('bad old state') }
		return encode_state(MigrateNew{
			hp:    old.hp
			level: old.hp * 2
		})
	})
	defer {
		migration_registry.delete('MigrateProbeCustom')
	}
	result := apply_migration('MigrateProbeCustom', 1, 2, '{"hp":6}')!
	upgraded := decode_state[MigrateNew](result)!
	assert upgraded.hp == 6
	assert upgraded.level == 12
	assert apply_migration('MigrateProbeCustom', 2, 2, result)! == result
}
