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

// The generated tables cover Godot 4.5 through 4.7. Anything else uses the
// newest table available at generation time.
const fallback_version = '4.7'

__global (
	active_version_cache = ''
	active_rows_cache    = []MethodRow{}
)

// normalize_version maps an engine major/minor pair onto a generated table
// key. Versions outside the generated range fall back to fallback_version.
pub fn normalize_version(major u32, minor u32) string {
	if major == 4 && minor >= 5 && minor <= 7 {
		return '4.${minor}'
	}
	return fallback_version
}

// engine_version reads the running Godot version from the loaded GDExtension
// interface. get_godot_version2 is preferred; the deprecated
// get_godot_version is used when version2 is unavailable. Before setup, or
// when neither entry point is loaded, the fallback key is returned.
pub fn engine_version() string {
	if gdf == unsafe { nil } {
		return fallback_version
	}
	if gdf.get_godot_version2 != unsafe { nil } {
		mut version := GDExtensionGodotVersion2{}
		gdf.get_godot_version2(&version)
		return normalize_version(version.major, version.minor)
	}
	if gdf.get_godot_version != unsafe { nil } {
		mut version := GDExtensionGodotVersion{}
		gdf.get_godot_version(&version)
		return normalize_version(version.major, version.minor)
	}
	return fallback_version
}

// active_api_rows returns the method table matching the running engine. The
// selection is made once and cached; call reset_api_version_cache to re-read
// it (e.g. after reloading the extension or in tests).
pub fn active_api_rows() []MethodRow {
	if active_version_cache == '' {
		active_version_cache = engine_version()
		active_rows_cache = api_rows(active_version_cache)
	}
	return active_rows_cache
}

// reset_api_version_cache clears the cached version and rows.
pub fn reset_api_version_cache() {
	active_version_cache = ''
	active_rows_cache = []MethodRow{}
}
