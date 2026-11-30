#!/usr/bin/env -S v run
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

// Focused set touching every subsystem changed in Phase 3/4.
const focused = [
	'reflect/version_test.v',
	'reflect/reflect_test.v',
	'reflect/ffi_test.v',
	'unify/plan_test.v',
	'classapi/classapi_test.v',
	'classapi/virtual_test.v',
	'safety/safety_test.v',
	'migrate/migrate_test.v',
	'bridge/entry_test.v',
	'generator/src/convert_test.v',
	'generator/src/generator_api_test.v',
	'generator/src/generator_interface_test.v',
	'generator/src/helpers_test.v',
	'generator/src/operators_test.v',
]

fn usage() {
	println('usage: v run bin/run_tests.vsh [focused|all|one:<test.v>]')
	println('  focused - 14 tests covering all subsystems (default)')
	println('  all     - full module suite')
	println('  one:    - a single test file, e.g. one:reflect/version_test.v')
	println('Environment: VEXE=<v executable>, VREPO=<repository root>')
}

fn compiler() string {
	from_env := os.getenv('VEXE')
	return if from_env != '' { from_env } else { @VEXE }
}

fn repository() string {
	from_env := os.getenv('VREPO')
	return if from_env != '' { from_env } else { os.getwd() }
}

fn main() {
	mode := if os.args.len > 1 { os.args[1] } else { 'focused' }
	is_one := mode.starts_with('one:')
	if mode != 'focused' && mode != 'all' && !is_one {
		usage()
		exit(1)
	}
	if is_one && mode.len <= 4 {
		usage()
		exit(1)
	}
	repo := repository()
	os.chdir(repo) or {
		eprintln('cannot enter repository: ${repo}')
		exit(1)
	}
	// One job at a time keeps peak memory low on every platform. There is no
	// OS-specific watchdog; sequential compilation is the portable cap.
	os.setenv('VJOBS', '1', true)
	os.setenv('GODOT_EXTENSION_API', os.join_path(repo, 'extension_api.json'), true)

	mut prefix := [compiler(), '-cc', 'clang', '-enable-globals', '-d', 'godot_4_7']
	mut failed := 0
	if mode == 'all' {
		mut args := prefix.clone()
		args << 'test'
		args << '.'
		code := os.system_args(args)
		if code != 0 {
			failed++
		}
		println('full suite exit=${code}')
	} else {
		selected := if is_one { [mode[4..]] } else { focused }
		for test in selected {
			mut args := prefix.clone()
			args << test
			code := os.system_args(args)
			if code != 0 {
				failed++
				println('FAIL ${test} exit=${code}')
			} else {
				println('ok ${test}')
			}
		}
	}
	println('failed=${failed}')
	if failed > 0 {
		exit(1)
	}
}
