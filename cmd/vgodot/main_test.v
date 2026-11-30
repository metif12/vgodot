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

module main

import os

fn scratch_dir(label string) string {
	dir := os.join_path(os.vtmp_dir(), 'vgodot_init_' + label)
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	return dir
}

fn test_parse_lock_ignores_comments_and_blank_lines() {
	text := '# comment\n\nV_COMMIT=abc123\nGODOT_TARGETS=4.5,4.6\n'
	parsed := parse_lock(text)
	assert parsed['V_COMMIT'] == 'abc123'
	assert parsed['GODOT_TARGETS'] == '4.5,4.6'
	assert 'comment' !in parsed
}

fn test_summarize_counts_failures_and_warnings() {
	checks := [
		Check{name: 'a', status: .ok},
		Check{name: 'b', status: .warn},
		Check{name: 'c', status: .fail},
		Check{name: 'd', status: .fail},
	]
	failures, warnings := summarize(checks)
	assert failures == 2
	assert warnings == 1
}

fn test_doctor_reports_repository_layout() {
	root := os.vtmp_dir()
	checks := doctor_checks(root)
	assert checks.len > 0
	mut found_lock := false
	for check in checks {
		if check.name == 'build.lock' {
			found_lock = true
			assert check.status == .fail
		}
	}
	assert found_lock
}

fn test_valid_name_accepts_plain_names() {
	assert valid_name('Paddle')
	assert valid_name('my_game')
	assert valid_name('Player2')
	assert valid_name('a')
}

fn test_valid_name_rejects_paths_and_empty_names() {
	assert !valid_name('')
	assert !valid_name('2bad')
	assert !valid_name('../escape')
	assert !valid_name('a/b')
	assert !valid_name('with-dash')
	assert !valid_name('with.dot')
	assert !valid_name('has space')
}

fn test_project_files_expose_the_four_expected_paths() {
	files := project_files('Player')
	assert files.len == 4
	assert 'v.mod' in files
	assert '.gdextension' in files
	assert 'bin/build.vsh' in files
	assert 'src/Player.v' in files
}

fn test_generated_vmod_content() {
	content := project_files('Player')['v.mod']
	assert content.starts_with('Module {\n')
	assert content.contains("\tname: 'Player'\n")
	assert content.contains("\tlicense: 'Apache-2.0'\n")
	assert content.contains('\tdependencies: []\n')
	assert content.ends_with('}\n')
}

fn test_generated_gdextension_content() {
	content := project_files('Player')['.gdextension']
	assert content.contains('[configuration]\n')
	assert content.contains('entry_symbol = "vgodot_library_init"\n')
	assert content.contains('compatibility_minimum = 4.5\n')
	assert content.contains('[libraries]\n')
	assert content.contains('linux.64 = "bin/libPlayer.so"')
	assert content.contains('windows.64 = "bin/libPlayer.dll"')
	assert content.contains('macos.64 = "bin/libPlayer.dylib"')
}

fn test_generated_build_script_content() {
	content := project_files('Player')['bin/build.vsh']
	assert content.starts_with('#!/usr/bin/env -S v run\n')
	assert content.contains('// Copyright 2026 Timofey Brukhanchik')
	assert content.contains('// Copyright 2026 metif12')
	assert content.contains('// limitations under the License.')
	assert content.contains("lib := 'bin/libPlayer.' + suffix")
	assert content.contains("cmd := 'v -cc clang -shared -enable-globals -d godot_4_7 -o ' + lib + ' .'")
	// Generation must leave no V interpolation markers behind.
	assert !content.contains('$' + '{')
}

fn test_generated_sample_class_content() {
	content := project_files('Player')['src/Player.v']
	assert content.contains("@[godot.NodeClass('Node2D')]")
	assert content.contains('pub struct Player {')
	assert content.contains('@[godot.Export]')
	assert content.contains('speed f32 = 400.0')
	assert content.contains('pub fn (mut self Player) ready()')
	assert content.contains("println('Player ready')")
	assert !content.contains('$' + '{')
}

fn test_scaffold_writes_real_files_into_temp_dir() {
	parent := scratch_dir('scaffold')
	defer {
		os.rmdir_all(parent) or {}
	}
	dir := os.join_path(parent, 'Paddle')
	scaffold(dir, 'Paddle') or { panic(err) }

	expected := project_files('Paddle')
	for path, want in expected {
		full := os.join_path(dir, path)
		assert os.exists(full), 'missing generated file: ${full}'
		got := os.read_file(full) or { panic(err) }
		assert got == want, 'content mismatch in ${path}'
	}
	// No extra files beyond the four the tool promises.
	assert os.exists(os.join_path(dir, 'v.mod'))
	assert !os.exists(os.join_path(dir, 'README.md'))
}

fn test_scaffold_refuses_to_overwrite_existing_directory() {
	parent := scratch_dir('existing')
	defer {
		os.rmdir_all(parent) or {}
	}
	dir := os.join_path(parent, 'Paddle')
	os.mkdir(dir) or { panic(err) }
	mut refused := false
	scaffold(dir, 'Paddle') or {
		refused = true
	}
	assert refused, 'scaffold must refuse an existing directory'
	assert os.is_dir_empty(dir)
}
