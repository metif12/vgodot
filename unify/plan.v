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

// VTypeCode is defined once in reflect/type_codes.v. This file uses that enum
// for the pinned numeric parameter codes verified in spikes/README.md (S1).
// Composite and Godot types have generated ids and are deliberately absent;
// they are recognised with `$if x is T` checks on fields and return types.

// vtype_name maps a verified primitive type code to its V spelling.
// An empty string means the code is not a pinned primitive.
pub fn vtype_name(code int) string {
	return match code {
		int(VTypeCode.voidptr) { 'voidptr' }
		int(VTypeCode.i8) { 'i8' }
		int(VTypeCode.i16) { 'i16' }
		int(VTypeCode.int) { 'int' }
		int(VTypeCode.i64) { 'i64' }
		int(VTypeCode.u8) { 'u8' }
		int(VTypeCode.u16) { 'u16' }
		int(VTypeCode.u64) { 'u64' }
		int(VTypeCode.f32) { 'f32' }
		int(VTypeCode.f64) { 'f64' }
		int(VTypeCode.bool) { 'bool' }
		int(VTypeCode.string) { 'string' }
		else { '' }
	}
}

// PlanArg is one argument of a method or signal. `code` is the raw numeric
// code from method.params; it is zero for signal arguments derived from a
// VSignal[T] field. `typ` is the mapped name, empty for non-primitive params.
pub struct PlanArg {
	name string
	typ  string
	code int
}

// PlanMethod is a method with fully introspected parameters. `supported` is
// true when every parameter mapped to a primitive type name; the script
// backend uses it to decide whether it can register the method with the
// existing runtime decoder, while a native backend can still use the record.
pub struct PlanMethod {
	name      string
	args      []PlanArg
	ret       string
	rpc       bool
	supported bool
}

// PlanProp is an exported field with its inspector hint.
pub struct PlanProp {
	name        string
	typ         string
	hint        string
	hint_string string
	exported    bool
}

// PlanSignal is a VSignal[T] field with its single argument.
pub struct PlanSignal {
	name string
	args []PlanArg
}

// PlanLink is a SignalOn method-to-node-signal connection.
pub struct PlanLink {
	method string
	node   string
	signal string
}

// ClassPlan is the single compile-time description of a script class.
// It carries enough data for the script backend (base, method_names, props,
// signals, links, rpcs) and for a future native-class backend (full method
// records with parameter codes, ret, class flags and icon).
pub struct ClassPlan {
	name         string
	full_name    string
	base         string
	icon         string
	tool         bool
	abstract     bool
	rpcs         []string
	methods      []PlanMethod
	method_names []string
	props        []PlanProp
	signals      []PlanSignal
	links        []PlanLink
}

fn plan_arg(name string, code int) PlanArg {
	return PlanArg{
		name: name
		typ:  vtype_name(code)
		code: code
	}
}

fn signal_arg(typ string) PlanArg {
	mut code := 0
	match typ {
		'bool' { code = int(VTypeCode.bool) }
		'int' { code = int(VTypeCode.int) }
		'i64' { code = int(VTypeCode.i64) }
		'f32' { code = int(VTypeCode.f32) }
		'f64' { code = int(VTypeCode.f64) }
		'string' { code = int(VTypeCode.string) }
		else { code = int(VTypeCode.unknown) }
	}
	return PlanArg{
		name: ''
		typ:  typ
		code: code
	}
}

fn plan_signal_of(name string, typ string) PlanSignal {
	return PlanSignal{
		name: name
		args: [signal_arg(typ)]
	}
}

// plan builds the compile-time plan for T. It reads struct attributes,
// methods (including every method.params entry), and fields. Argument
// metadata comes from `$for param in method.params`, so any arity works
// without the old 0/1/2 enumeration.
pub fn plan[T]() ClassPlan {
	mut base := ''
	mut tool := false
	mut abst := false
	mut icon := ''
	$for attr in T.attributes {
		$if attr is NodeClass {
			base = attr.name
		}
		$if attr is Tool {
			tool = true
		}
		$if attr is Abstract {
			abst = true
		}
		$if attr is Icon {
			icon = attr.path
		}
	}

	mut methods := []PlanMethod{}
	mut method_names := []string{}
	mut rpcs := []string{}
	mut links := []PlanLink{}
	$for method in T.methods {
		mut ret := ''
		$if method.return_type is voidptr {
			ret = 'voidptr'
		}
		$if method.return_type is i8 {
			ret = 'i8'
		}
		$if method.return_type is i16 {
			ret = 'i16'
		}
		$if method.return_type is int {
			ret = 'int'
		}
		$if method.return_type is i64 {
			ret = 'i64'
		}
		$if method.return_type is u8 {
			ret = 'u8'
		}
		$if method.return_type is u16 {
			ret = 'u16'
		}
		$if method.return_type is u64 {
			ret = 'u64'
		}
		$if method.return_type is f32 {
			ret = 'f32'
		}
		$if method.return_type is f64 {
			ret = 'f64'
		}
		$if method.return_type is bool {
			ret = 'bool'
		}
		$if method.return_type is string {
			ret = 'string'
		}
		$if method.return_type is Vector2 {
			ret = 'Vector2'
		}
		$if method.return_type is Object {
			ret = 'Object'
		}
		$if method.return_type is Node {
			ret = 'Node'
		}

		mut args := []PlanArg{}
		$for param in method.params {
			args << plan_arg(param.name, param.typ)
		}
		mut supported := true
		for arg in args {
			if arg.typ == '' {
				supported = false
				break
			}
		}
		mut rec := PlanMethod{
			name:      method.name
			args:      args
			ret:       ret
			supported: supported
		}
		$for attr in method.attributes {
			$if attr is SignalOn {
				links << PlanLink{
					method: method.name
					node:   attr.node
					signal: attr.name
				}
			}
			$if attr is Rpc {
				rec.rpc = true
				rpcs << method.name
			}
		}
		methods << rec
		if supported {
			method_names << method.name
		}
	}

	mut props := []PlanProp{}
	mut signals := []PlanSignal{}
	$for field in T.fields {
		if field.name != 'base' {
			mut typ := ''
			$if field.typ is voidptr {
				typ = 'voidptr'
			}
			$if field.typ is i8 {
				typ = 'i8'
			}
			$if field.typ is i16 {
				typ = 'i16'
			}
			$if field.typ is int {
				typ = 'int'
			}
			$if field.typ is i64 {
				typ = 'i64'
			}
			$if field.typ is u8 {
				typ = 'u8'
			}
			$if field.typ is u16 {
				typ = 'u16'
			}
			$if field.typ is u64 {
				typ = 'u64'
			}
			$if field.typ is f32 {
				typ = 'f32'
			}
			$if field.typ is f64 {
				typ = 'f64'
			}
			$if field.typ is bool {
				typ = 'bool'
			}
			$if field.typ is string {
				typ = 'string'
			}
			$if field.typ is Vector2 {
				typ = 'Vector2'
			}
			$if field.typ is Object {
				typ = 'Object'
			}
			$if field.typ is Node {
				typ = 'Node'
			}

			mut prop := PlanProp{
				name: field.name
				typ:  typ
			}
			$for attr in field.attributes {
				$if attr is Export {
					prop.exported = true
				}
				$if attr is ExportRange {
					prop.exported = true
					prop.hint = 'range'
					prop.hint_string = '${attr.min},${attr.max}'
				}
				$if attr is ExportEnum {
					prop.exported = true
					prop.hint = 'enum'
					prop.hint_string = attr.values
				}
			}
			if prop.exported {
				props << prop
			}

			$if field.typ is VSignal[bool] {
				signals << plan_signal_of(field.name, 'bool')
			}
			$if field.typ is VSignal[int] {
				signals << plan_signal_of(field.name, 'int')
			}
			$if field.typ is VSignal[i64] {
				signals << plan_signal_of(field.name, 'i64')
			}
			$if field.typ is VSignal[f32] {
				signals << plan_signal_of(field.name, 'f32')
			}
			$if field.typ is VSignal[f64] {
				signals << plan_signal_of(field.name, 'f64')
			}
			$if field.typ is VSignal[string] {
				signals << plan_signal_of(field.name, 'string')
			}
			$if field.typ is VSignal[Vector2] {
				signals << plan_signal_of(field.name, 'Vector2')
			}
			$if field.typ is VSignal[Object] {
				signals << plan_signal_of(field.name, 'Object')
			}
		}
	}

	return ClassPlan{
		name:         T.name.all_after_last('.')
		full_name:    T.name
		base:         base
		icon:         icon
		tool:         tool
		abstract:     abst
		rpcs:         rpcs
		methods:      methods
		method_names: method_names
		props:        props
		signals:      signals
		links:        links
	}
}
