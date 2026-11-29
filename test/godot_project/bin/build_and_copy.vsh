#!/usr/bin/env -S v run

// Copyright 2026 Timofey Brukhanchik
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

// Builds the vgodot host library with the pinned V toolchain and stages a copy
// into test/godot_project/lib, where lib/godot.gdextension points Godot at it.
//
// Run from anywhere:
//   v run test/godot_project/bin/build_and_copy.vsh

module main

import os

fn host_library_name() string {
	$if windows {
		return 'libvgodot.dll'
	} $else $if macos {
		return 'libvgodot.dylib'
	} $else {
		return 'libvgodot.so'
	}
}

fn main() {
	module_root := os.real_path(@VMODROOT)
	os.chdir(module_root) or { panic(err) }

	name := host_library_name()
	lib_dir := os.join_path(module_root, 'test', 'godot_project', 'lib')
	os.mkdir_all(lib_dir) or { panic(err) }
	dest := os.join_path(lib_dir, name)

	// Stage outside the repo, then copy so the source tree stays clean.
	stage_dir := os.vtmp_dir()
	staged := os.join_path(stage_dir, name)

	args := [@VEXE, '-cc', 'clang', '-shared', '-enable-globals', '-d', 'godot_4_7', '-o', staged, '.']
	println('building host library: ${args.join(' ')}')
	res := os.exec(args)
	if res.exit_code != 0 {
		panic('v build failed (exit ${res.exit_code}):\n${res.output}')
	}

	os.cp(staged, dest) or { panic('failed to copy ${staged} to ${dest}: ${err}') }
	println('wrote ${dest}')
}
