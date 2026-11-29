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

// MigrateFn converts state JSON written at one script version into state JSON
// understood by the current version of that script or class.
pub type MigrateFn = fn (int, string) !string

// migration_registry holds user migrations keyed by script/class name.
// Names are registered verbatim, so callers should use the same key that
// `register[T]()` uses for the script (usually the lowercased type name).
__global migration_registry = map[string]MigrateFn{}

// register_migration installs the migration callback for `name`.
pub fn register_migration(name string, f MigrateFn) {
	if name == '' {
		return
	}
	migration_registry[name] = f
}

// default_migration copies state unchanged. It is the migrator used when
// the stored version already matches the current version.
pub fn default_migration(_old_version int, data string) !string {
	return data
}

// apply_migration converts `data` from `from_version` to `to_version`.
// When the versions match, the default migrator returns the data unchanged.
// Otherwise the migration registered for `name` is called; if none exists,
// an error is returned instead of silently loading incompatible state.
pub fn apply_migration(name string, from_version int, to_version int, data string) !string {
	if from_version == to_version {
		return default_migration(from_version, data)
	}
	if f := migration_registry[name] {
		return f(from_version, data)
	}
	return error('no migration registered for ${name}: cannot convert state from version ${from_version} to ${to_version}')
}
