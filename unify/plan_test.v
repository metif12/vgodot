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

// vfmt off
@[NodeClass('Node2D')]
@[Tool]
@[Abstract]
@[Icon('res://icon.svg')]
struct PlanDemo {
	base                            int
	@[Export] speed                 f64
	@[ExportRange(min: 0, max: 10)] count int
	@[ExportEnum(values: 'idle,run')] mode string
	changed                         VSignal[int]
}

@[Rpc]
fn (d &PlanDemo) ping() {}

@[SignalOn('Button', 'pressed')]
fn (d &PlanDemo) on_pressed() {}
// vfmt on

fn (d &PlanDemo) move(a int, b f64, c string) string {
	_ = a
	_ = b
	return c
}

fn test_plan_reads_class_attributes() {
	p := plan[PlanDemo]()
	assert p.base == 'Node2D'
	assert p.tool
	assert p.abstract
	assert p.icon == 'res://icon.svg'
	assert p.name == 'PlanDemo'
	assert p.full_name.ends_with('PlanDemo')
}

fn test_plan_exported_props_and_hints() {
	p := plan[PlanDemo]()
	assert p.props.len == 3
	for prop in p.props {
		match prop.name {
			'speed' {
				assert prop.typ == 'f64'
				assert prop.exported
				assert prop.hint == ''
				assert prop.hint_string == ''
			}
			'count' {
				assert prop.typ == 'int'
				assert prop.exported
				assert prop.hint == 'range'
				assert prop.hint_string == '0,10'
			}
			'mode' {
				assert prop.typ == 'string'
				assert prop.exported
				assert prop.hint == 'enum'
				assert prop.hint_string == 'idle,run'
			}
			else {
				assert false
			}
		}
	}
}

fn test_plan_signals() {
	p := plan[PlanDemo]()
	assert p.signals.len == 1
	assert p.signals[0].name == 'changed'
	assert p.signals[0].args.len == 1
	assert p.signals[0].args[0].typ == 'int'
	assert p.signals[0].args[0].code == int(VTypeCode.int)
}

fn test_plan_three_argument_method() {
	p := plan[PlanDemo]()
	assert p.methods.len == 3
	for method in p.methods {
		if method.name == 'move' {
			assert method.args.len == 3
			assert method.args[0].name == 'a'
			assert method.args[0].typ == 'int'
			assert method.args[0].code == 8
			assert method.args[1].name == 'b'
			assert method.args[1].typ == 'f64'
			assert method.args[1].code == 17
			assert method.args[2].name == 'c'
			assert method.args[2].typ == 'string'
			assert method.args[2].code == 21
			assert method.ret == 'string'
			assert method.rpc == false
			assert method.supported
		}
	}
	assert 'move' in p.method_names
	assert 'ping' in p.method_names
	assert 'on_pressed' in p.method_names
}

fn test_plan_rpc_and_signal_links() {
	p := plan[PlanDemo]()
	assert p.rpcs.len == 1
	assert p.rpcs[0] == 'ping'
	assert p.links.len == 1
	assert p.links[0].method == 'on_pressed'
	assert p.links[0].node == 'Button'
	assert p.links[0].signal == 'pressed'
	for method in p.methods {
		if method.name == 'ping' {
			assert method.rpc
			assert method.args.len == 0
		}
	}
}

fn test_vtype_name_mapping() {
	assert vtype_name(2) == 'voidptr'
	assert vtype_name(8) == 'int'
	assert vtype_name(17) == 'f64'
	assert vtype_name(21) == 'string'
	assert vtype_name(999) == ''
}
