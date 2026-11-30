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

// Builds the host library used by smoke_inspector.gd. The build flags mirror
// build_demo.vsh so the demo native class is registered at startup.
fn run(cmd string) ! {
	res := os.execute(cmd)
	if res.exit_code != 0 {
		return error('command failed: ${cmd}\n${res.output}')
	}
}

pub fn main() {
	suffix := if os.user_os() == 'windows' {
		'dll'
	} else if os.user_os() == 'macos' {
		'dylib'
	} else {
		'so'
	}
	root := @VMODROOT
	out := '${root}/test/godot_project/lib/libvgodot.${suffix}'
	cmd := '${@VEXE} -cc clang -shared -enable-globals -d godot_4_7 -d vgodot_demo_class -o ${out} ${root}'
	run(cmd) or {
		panic(err.msg())
	}
	println('built ${out} with vgodot_demo_class (inspector smoke)')
}
