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

// S1b: does `method.args` work in a comptime expression ($if) even though
// `$for arg in method.args` is rejected?

struct Demo {
mut:
	name string
}

fn (d &Demo) zero() int {
	return 0
}

fn (d &Demo) one(a int) int {
	return a
}

fn inspect[T]() {
	$for method in T.methods {
		$if method.args.len == 0 {
			println('${method.name}: no args')
		} $else {
			println('${method.name}: ${method.args.len} args')
			$if method.args[0].typ is int {
				println('  first arg is int')
			}
		}
	}
}

pub fn main() {
	inspect[Demo]()
}
