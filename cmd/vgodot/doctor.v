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

pub enum CheckStatus {
	ok
	warn
	fail
}

pub struct Check {
pub:
	name   string
	status CheckStatus
	detail string
	fix    string
}

// parse_lock reads KEY=value lines, ignoring comments and blank lines.
pub fn parse_lock(text string) map[string]string {
	mut out := map[string]string{}
	for raw in text.split_into_lines() {
		line := raw.trim_space()
		if line.len == 0 || line.starts_with('#') {
			continue
		}
		pos := line.index('=') or { continue }
		out[line[..pos].trim_space()] = line[pos + 1..].trim_space()
	}
	return out
}

// summarize counts failures and warnings. Failures should make doctor exit 1.
pub fn summarize(checks []Check) (int, int) {
	mut failures := 0
	mut warnings := 0
	for check in checks {
		match check.status {
			.fail {
				failures++
			}
			.warn {
				warnings++
			}
			else {}
		}
	}
	return failures, warnings
}

fn run_tool(args []string) os.Result {
	return os.exec(args)
}

fn check_v() Check {
	res := run_tool([@VEXE, 'version'])
	if res.exit_code != 0 {
		return Check{
			name:   'V compiler'
			status: .fail
			detail: 'cannot run ${@VEXE} version'
			fix:    'install V 0.5.2 and put it on PATH, or set VEXE'
		}
	}
	text := res.output.trim_space()
	if !text.contains('0.5.2') {
		return Check{
			name:   'V compiler'
			status: .warn
			detail: text.replace('\n', ' ')
			fix:    'the pinned toolchain is V 0.5.2 at commit fda4e4b'
		}
	}
	return Check{
		name:   'V compiler'
		status: .ok
		detail: text.replace('\n', ' ')
		fix:    ''
	}
}

fn check_compiler() Check {
	for candidate in ['clang', 'gcc', 'cc'] {
		path := os.find_abs_path_of_executable(candidate) or { '' }
		if path != '' {
			return Check{
				name:   'C compiler'
				status: .ok
				detail: path
				fix:    ''
			}
		}
	}
	return Check{
		name:   'C compiler'
		status: .fail
		detail: 'no clang, gcc or cc found on PATH'
		fix:    'install clang; the build scripts pass -cc clang'
	}
}

fn godot_candidates() []string {
	mut names := ['godot', 'godot4', 'godot-4', 'godot-stable']
	if env := os.getenv_opt('GODOT') {
		if env != '' {
			names.insert(0, env)
		}
	}
	return names
}

fn check_godot() Check {
	for candidate in godot_candidates() {
		if candidate.contains('/') || candidate.contains('\\') {
			if os.exists(candidate) {
				return Check{
					name:   'Godot editor'
					status: .ok
					detail: candidate
					fix:    ''
				}
			}
			continue
		}
		path := os.find_abs_path_of_executable(candidate) or { '' }
		if path != '' {
			return Check{
				name:   'Godot editor'
				status: .ok
				detail: path
				fix:    ''
			}
		}
	}
	return Check{
		name:   'Godot editor'
		status: .warn
		detail: 'no Godot executable found on PATH'
		fix:    'install Godot 4.5+ or set GODOT to its executable'
	}
}

fn check_layout(repo string) []Check {
	mut checks := []Check{}
	required := ['v.mod', 'build.lock', 'generator/gen_api.vsh', 'extension/interface.v',
		'bin/run_tests.vsh', 'cmd/vgodot/main.v']
	for rel in required {
		path := os.join_path(repo, rel)
		if os.exists(path) {
			checks << Check{
				name:   rel
				status: .ok
				detail: 'present'
				fix:    ''
			}
		} else {
			checks << Check{
				name:   rel
				status: .fail
				detail: 'missing'
				fix:    'clone the full repository; this file is tracked on develop'
			}
		}
	}
	generated := os.walk_ext(os.join_path(repo, 'extension'), '.v').filter(fn (p string) bool {
		return os.base(p).starts_with('_')
	}).len
	if generated > 100 {
		checks << Check{
			name:   'generated bindings'
			status: .ok
			detail: '${generated} files'
			fix:    ''
		}
	} else {
		checks << Check{
			name:   'generated bindings'
			status: .warn
			detail: '${generated} files'
			fix:    'run the API dump then v run generator/gen_api.vsh'
		}
	}
	return checks
}

fn check_lock(repo string) Check {
	path := os.join_path(repo, 'build.lock')
	if !os.exists(path) {
		return Check{
			name:   'build.lock'
			status: .fail
			detail: 'missing'
			fix:    'restore build.lock from the repository'
		}
	}
	lockfile := parse_lock(os.read_file(path) or { '' })
	if 'V_COMMIT' in lockfile && 'GODOT_TARGETS' in lockfile {
		return Check{
			name:   'build.lock'
			status: .ok
			detail: 'V ${lockfile['V_COMMIT'][..7]}, Godot ${lockfile['GODOT_TARGETS']}'
			fix:    ''
		}
	}
	return Check{
		name:   'build.lock'
		status: .warn
		detail: 'keys missing'
		fix:    'see docs/RELEASING.md for the lock format'
	}
}

// doctor_checks performs all read-only checks for the given repository root.
pub fn doctor_checks(repo string) []Check {
	mut checks := [check_v(), check_compiler(), check_godot()]
	checks << check_layout(repo)
	checks << check_lock(repo)
	return checks
}

// print_doctor prints a v-doctor style report and returns failures and warnings.
pub fn print_doctor(repo string) (int, int) {
	checks := doctor_checks(repo)
	println('vgodot doctor - repository: ${repo}')
	println('')
	for check in checks {
		mark := match check.status {
			.ok {
				'OK  '
			}
			.warn {
				'WARN'
			}
			.fail {
				'FAIL'
			}
		}
		println('[${mark}] ${check.name}: ${check.detail}')
		if check.fix != '' && check.status != .ok {
			println('        fix: ${check.fix}')
		}
	}
	failures, warnings := summarize(checks)
	println('')
	println('summary: ${failures} failure(s), ${warnings} warning(s)')
	return failures, warnings
}
