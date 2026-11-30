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

fn ver_set_46(version &GDExtensionGodotVersion2) {
	unsafe {
		version.major = 4
		version.minor = 6
	}
}

fn ver_set_47(version &GDExtensionGodotVersion2) {
	unsafe {
		version.major = 4
		version.minor = 7
	}
}

fn ver_set_unknown(version &GDExtensionGodotVersion2) {
	unsafe {
		version.major = 9
		version.minor = 9
	}
}

fn ver_set_45_legacy(version &GDExtensionGodotVersion) {
	unsafe {
		version.major = 4
		version.minor = 5
	}
}

fn ver_fake_interface(version2 GDExtensionInterfaceGetGodotVersion2, version1 GDExtensionInterfaceGetGodotVersion) &GDExt {
	mut fns := &GDExtensionInterfaceFunctions{
		gpaddr:             unsafe { nil }
		clp:                unsafe { nil }
		get_godot_version:  version1
		get_godot_version2: version2
	}
	return &GDExt{ GDExtensionInterfaceFunctions: fns }
}

fn test_normalize_version_maps_supported_minors() {
	assert normalize_version(4, 5) == '4.5'
	assert normalize_version(4, 6) == '4.6'
	assert normalize_version(4, 7) == '4.7'
}

fn test_normalize_version_falls_back_for_unsupported_versions() {
	assert normalize_version(4, 4) == '4.7'
	assert normalize_version(4, 8) == '4.7'
	assert normalize_version(5, 0) == '4.7'
}

fn test_engine_version_prefers_get_godot_version2() {
	old := gdf
	defer {
		gdf = old
	}
	gdf = ver_fake_interface(ver_set_46, ver_set_45_legacy)
	assert engine_version() == '4.6'
}

fn test_engine_version_uses_legacy_when_version2_missing() {
	old := gdf
	defer {
		gdf = old
	}
	gdf = ver_fake_interface(unsafe { nil }, ver_set_45_legacy)
	assert engine_version() == '4.5'
}

fn test_active_rows_select_and_cache_version() {
	old := gdf
	defer {
		gdf = old
	}
	reset_api_version_cache()
	defer {
		reset_api_version_cache()
	}
	gdf = ver_fake_interface(ver_set_46, unsafe { nil })
	assert active_api_rows().len == api_rows_4_6().len
	assert active_api_rows().len != api_rows_4_7().len

	// A changed engine version must not replace the cached table.
	gdf = ver_fake_interface(ver_set_47, unsafe { nil })
	assert active_api_rows().len == api_rows_4_6().len

	reset_api_version_cache()
	assert active_api_rows().len == api_rows_4_7().len
}

fn test_active_rows_fall_back_on_unknown_version() {
	old := gdf
	defer {
		gdf = old
	}
	reset_api_version_cache()
	defer {
		reset_api_version_cache()
	}
	gdf = ver_fake_interface(ver_set_unknown, unsafe { nil })
	assert engine_version() == '4.7'
	assert active_api_rows().len == api_rows_4_7().len
}

fn test_nil_interface_is_safe() {
	old := gdf
	defer {
		gdf = old
	}
	reset_api_version_cache()
	defer {
		reset_api_version_cache()
	}
	gdf = unsafe { nil }
	assert engine_version() == '4.7'
	assert active_api_rows().len == api_rows_4_7().len

	gdf = ver_fake_interface(unsafe { nil }, unsafe { nil })
	assert engine_version() == '4.7'
}
