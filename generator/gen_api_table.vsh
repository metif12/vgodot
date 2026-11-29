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

// Generates reflect/api_table_data.v from one or more Godot extension_api.json
// dumps. Usage:
//
//   v-fda generator/gen_api_table.vsh [dump.json ...] [-o output.v]
//   v-fda fmt -w reflect/api_table_data.v
//
// With no arguments the dump at the repository root is used. Missing 4.5/4.6
// versions are emitted as documented stubs that delegate to the newest dump.
// Run fmt -w twice: vfmt needs two passes to reach a stable format.
module main

import generator { parse_dump, render }
import os

fn main() {
	mut dumps := []string{}
	mut output := ''
	mut i := 1
	for i < os.args.len {
		arg := os.args[i]
		if arg == '-o' {
			i++
			if i >= os.args.len {
				panic('-o needs an output path')
			}
			output = os.args[i]
		} else if arg.starts_with('-') {
			panic('Unknown option: ${arg}')
		} else {
			dumps << arg
		}
		i++
	}
	if dumps.len == 0 {
		root := os.real_path(os.join_path(@VMODROOT, '..'))
		dumps << os.join_path(root, 'extension_api.json')
	}
	if output == '' {
		output = os.real_path(os.join_path(@VMODROOT, '..', 'reflect', 'api_table_data.v'))
	}

	mut parsed := []generator.ParsedDump{}
	for path in dumps {
		dump_path := os.abs_path(path)
		body := os.read_file(dump_path) or { panic('Cannot read ${dump_path}: ${err}') }
		entry := parse_dump(body, dump_path)
		println('Loaded ${entry.version} from ${dump_path}: ${entry.rows.len} rows')
		parsed << entry
	}

	body := render(parsed)
	os.write_file(os.abs_path(output), body) or { panic('Cannot write ${output}: ${err}') }
	println('Wrote ${output} (${body.len} bytes)')
}
