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

// S1: comptime argument introspection in V 0.5.2.
// Result: `$for arg in method.args` is rejected. `$for param in method.params`
// works and exposes `param.name` and numeric `param.typ` codes.
// `$if method.args[i].typ is T` also works in a comptime expression.

struct Pair {
	a int
	b int
}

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

fn (d &Demo) three(a int, b f64, c string) string {
	return c
}

fn (d &Demo) kinds(p1 bool, p2 i8, p3 u8, p4 i16, p5 u16, p6 i64, p7 u64, p8 f32, p9 voidptr, p10 Pair) {
}

fn inspect[T]() {
	$for method in T.methods {
		println('method ${method.name}, params=${method.params.len}, args=${method.args.len}')
		$for param in method.params {
			println('  param ${param.name}: ${param.typ}')
		}
	}
}

pub fn main() {
	inspect[Demo]()
}
