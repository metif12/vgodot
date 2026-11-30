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

struct Setup {
mut:
	repo   string
	v      string
	godot  string
	loaded bool
}

// ask returns none on EOF so a non-interactive session cannot loop forever.
fn ask(prompt string, default string) ?string {
	text := if default != '' { '${prompt} [${default}]: ' } else { '${prompt}: ' }
	answer := os.input_opt(text) or { return none }
	clean := answer.trim_space()
	return if clean == '' { default } else { clean }
}

fn run_step(label string, args []string) bool {
	println('')
	println('==> ${label}')
	println('    ${args.join(' ')}')
	res := os.system_args(args)
	if res != 0 {
		println('    failed (exit ${res})')
		return false
	}
	println('    done')
	return true
}

fn show_menu() {
	println('')
	println('1  doctor - check the toolchain')
	println('2  dump Godot API into the repository')
	println('3  generate bindings')
	println('4  build the host library')
	println('5  run focused tests')
	println('6  run everything in order')
	println('0  exit')
}

fn dump_api(setup &Setup) bool {
	if setup.godot == '' {
		println('Godot executable is not set; choose 1 to see the doctor hint.')
		return false
	}
	proj := os.join_path(setup.repo, 'test', 'godot_project')
	if os.system_args([setup.godot, '--headless', '--editor', '--path', proj,
		'--dump-extension-api-with-docs', '--quit']) != 0 {
		return false
	}
	if os.system_args([setup.godot, '--headless', '--quit', '--dump-gdextension-interface-json']) != 0 {
		return false
	}
	src := os.join_path(proj, 'extension_api.json')
	if os.exists(src) {
		os.cp(src, os.join_path(setup.repo, 'extension_api.json')) or {
			println('copy failed: ${err}')
			return false
		}
	}
	return true
}

fn generate_bindings(setup &Setup) bool {
	if !run_step('generate Godot class bindings', [setup.v, 'run', os.join_path(setup.repo,
		'generator', 'gen_api.vsh')]) {
		return false
	}
	return run_step('generate the C interface', [setup.v, 'run', os.join_path(setup.repo,
		'generator', 'gen_interface.vsh')])
}

fn build_library(setup &Setup) bool {
	mut suffix := 'so'
	if os.user_os() == 'windows' {
		suffix = 'dll'
	} else if os.user_os() == 'macos' {
		suffix = 'dylib'
	}
	out := os.join_path(setup.repo, 'test', 'godot_project', 'lib', 'libvgodot.${suffix}')
	return run_step('build host library', [setup.v, '-cc', 'clang', '-shared',
		'-enable-globals', '-d', 'godot_4_7', '-o', out, setup.repo])
}

fn run_tests(setup &Setup) bool {
	os.chdir(setup.repo) or {
		println('cannot enter repository: ${err}')
		return false
	}
	os.setenv('VEXE', setup.v, true)
	os.setenv('VJOBS', '1', true)
	return run_step('focused test suite', [setup.v, 'run', os.join_path(setup.repo, 'bin',
		'run_tests.vsh'), 'focused'])
}

fn perform(choice string, setup &Setup) bool {
	match choice {
		'1' {
			failures, warnings := print_doctor(setup.repo)
			println('doctor finished: ${failures} failure(s), ${warnings} warning(s)')
			return true
		}
		'2' {
			return dump_api(setup)
		}
		'3' {
			return generate_bindings(setup)
		}
		'4' {
			return build_library(setup)
		}
		'5' {
			return run_tests(setup)
		}
		'6' {
			if !dump_api(setup) {
				return false
			}
			if !generate_bindings(setup) {
				return false
			}
			if !build_library(setup) {
				return false
			}
			return run_tests(setup)
		}
		'0' {
			return false
		}
		else {
			println('unknown choice: ${choice}')
			return true
		}
	}
}

// tui runs an interactive, line-based setup assistant. It uses only V's
// standard library, so it works identically on Linux, macOS and Windows.
pub fn tui(repo string, assume_defaults bool) ! {
	mut setup := Setup{
		repo: repo
		v:    os.getenv('VEXE')
		godot: os.getenv('GODOT')
	}
	if setup.v == '' {
		setup.v = @VEXE
	}
	println('vgodot setup')
	println('============')
	println('repository: ${repo}')
	println('')
	if assume_defaults {
		println('using detected defaults (non-interactive)')
	} else {
		setup.v = ask('V executable', setup.v) or {
			println('\ninput closed; using detected defaults')
			setup.v
		}
		setup.godot = ask('Godot executable (optional)', setup.godot) or {
			println('\ninput closed; continuing without Godot')
			setup.godot
		}
	}
	for {
		show_menu()
		mut choice := '6'
		if !assume_defaults {
			answer := os.input_opt('choice: ') or {
				println('\ninput closed; exiting setup')
				break
			}
			choice = answer.trim_space()
		}
		keep_going := perform(choice, setup)
		if !keep_going || assume_defaults {
			break
		}
	}
	println('setup finished')
}
