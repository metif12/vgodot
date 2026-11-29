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

// VTypeCode pins the numeric codes reported by V 0.5.2 comptime reflection
// (`$for param in method.params { println(param.typ) }`). Every value below
// was verified in S1 (spikes/README.md) with both the 29ca0f2 release and the
// pinned fda4e4b compiler. Composite types receive large generated ids
// (e.g. 251668994), so they must never be stored here: use `$if T is T` at
// comptime for those instead.
pub enum VTypeCode {
	unknown = 0 // sentinel: not a verified primitive code
	voidptr = 2
	i8      = 5
	i16     = 6
	int     = 8
	i64     = 9
	u8      = 11
	u16     = 12
	u64     = 14
	f32     = 16
	f64     = 17
	bool    = 19
	string  = 21
}

// code_of maps a V type to its pinned comptime code.
// Composite/struct types return .unknown because their ids are not stable.
pub fn code_of[T]() VTypeCode {
	$if T is voidptr {
		return .voidptr
	} $else $if T is i8 {
		return .i8
	} $else $if T is i16 {
		return .i16
	} $else $if T is int {
		return .int
	} $else $if T is i64 {
		return .i64
	} $else $if T is u8 {
		return .u8
	} $else $if T is u16 {
		return .u16
	} $else $if T is u64 {
		return .u64
	} $else $if T is f32 {
		return .f32
	} $else $if T is f64 {
		return .f64
	} $else $if T is bool {
		return .bool
	} $else $if T is string {
		return .string
	} $else {
		return .unknown
	}
}

// is_primitive reports whether code is one of the verified primitive codes.
pub fn is_primitive(code VTypeCode) bool {
	return code == .voidptr || code == .i8 || code == .i16 || code == .int
		|| code == .i64 || code == .u8 || code == .u16 || code == .u64
		|| code == .f32 || code == .f64 || code == .bool || code == .string
}
