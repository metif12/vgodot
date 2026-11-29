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

struct VirtualProbe {
mut:
	value   int
	delta   f64
	event   voidptr
	handled string
}

fn (mut p VirtualProbe) ready() {
	p.value = 11
	p.handled = 'ready'
}

fn (mut p VirtualProbe) process(step f64) {
	p.delta = step
	p.value += int(step * 100)
	p.handled = 'process'
}

fn (mut p VirtualProbe) input(event voidptr) {
	p.event = event
	p.handled = 'input'
}

fn (mut p VirtualProbe) notification(what i64) {
	p.value += int(what)
	p.handled = 'notification'
}

fn (p &VirtualProbe) helper(_value int) int {
	return p.value
}

struct ReturnProbe {
mut:
	seen bool
}

fn (mut p ReturnProbe) ready() bool {
	p.seen = true
	return true
}

fn new_probe_info[T](class_name string) &NativeClassInfo {
	info := new_class_info(class_name, 'Node')
	collect_virtuals[T](info)
	return info
}

fn dispatch_probe(rec &VirtualRecord, instance voidptr, args voidptr, ret voidptr) {
	classapi_dispatch_record = rec
	defer {
		classapi_dispatch_record = unsafe { nil }
	}
	native_virtual_dispatch[VirtualProbe](Call{
		instance: instance
		args:     args
		ret:      ret
	})
}

fn probe_record(info &NativeClassInfo, godot_name string) &VirtualRecord {
	return unsafe { &VirtualRecord(info.virtuals[godot_name]) }
}

fn test_classapi_virtual_thunk_installed() {
	info := new_probe_info[VirtualProbe]('VirtualProbe')
	defer {
		dispose_class_info(info)
	}
	assert info.virtual_records.len == 4
	for name in ['_ready', '_process', '_input', '_notification'] {
		rec := probe_record(info, name)
		assert rec.handler != unsafe { nil }
		assert rec.godot_name == name
	}
	ready_rec := probe_record(info, '_ready')
	assert ready_rec.method_name == 'ready'
	assert ready_rec.argc == 0
	assert ready_rec.ret == ret_none
	process_rec := probe_record(info, '_process')
	assert process_rec.argc == 1
	assert process_rec.kinds.len == 1
	assert process_rec.kinds[0] == kind_f64
	input_rec := probe_record(info, '_input')
	assert input_rec.kinds[0] == kind_object
	notification_rec := probe_record(info, '_notification')
	assert notification_rec.kinds[0] == kind_i64
}

fn test_classapi_dispatch_ready_updates_state() {
	info := new_probe_info[VirtualProbe]('VirtualProbe')
	defer {
		dispose_class_info(info)
	}
	state := unsafe { &VirtualProbe(alloc_state[VirtualProbe]()) }
	defer {
		heap_free(voidptr(state))
	}
	mut ret := i64(7)
	dispatch_probe(probe_record(info, '_ready'), voidptr(state), unsafe { nil }, voidptr(&ret))
	assert state.value == 11
	assert state.handled == 'ready'
}

fn test_classapi_dispatch_process_decodes_f64() {
	info := new_probe_info[VirtualProbe]('VirtualProbe')
	defer {
		dispose_class_info(info)
	}
	state := unsafe { &VirtualProbe(alloc_state[VirtualProbe]()) }
	defer {
		heap_free(voidptr(state))
	}
	delta := f64(2.5)
	ptrs := [voidptr(&delta)]
	mut ret := i64(0)
	dispatch_probe(probe_record(info, '_process'), voidptr(state), voidptr(ptrs.data), voidptr(&ret))
	assert state.delta == 2.5
	assert state.value == 250
	assert state.handled == 'process'
}

fn test_classapi_dispatch_input_decodes_object() {
	info := new_probe_info[VirtualProbe]('VirtualProbe')
	defer {
		dispose_class_info(info)
	}
	state := unsafe { &VirtualProbe(alloc_state[VirtualProbe]()) }
	defer {
		heap_free(voidptr(state))
	}
	marker := int(9)
	event := voidptr(&marker)
	ptrs := [voidptr(&event)]
	mut ret := i64(0)
	dispatch_probe(probe_record(info, '_input'), voidptr(state), voidptr(ptrs.data), voidptr(&ret))
	assert state.event == event
	assert state.handled == 'input'
}

fn test_classapi_dispatch_notification_decodes_i64() {
	info := new_probe_info[VirtualProbe]('VirtualProbe')
	defer {
		dispose_class_info(info)
	}
	state := unsafe { &VirtualProbe(alloc_state[VirtualProbe]()) }
	defer {
		heap_free(voidptr(state))
	}
	what := i64(5)
	ptrs := [voidptr(&what)]
	mut ret := i64(0)
	dispatch_probe(probe_record(info, '_notification'), voidptr(state), voidptr(ptrs.data), voidptr(&ret))
	assert state.value == 5
	assert state.handled == 'notification'
}

fn test_classapi_virtual_call_entry_point() {
	info := new_probe_info[VirtualProbe]('VirtualProbe')
	defer {
		dispose_class_info(info)
	}
	state := unsafe { &VirtualProbe(alloc_state[VirtualProbe]()) }
	defer {
		heap_free(voidptr(state))
	}
	mut ret := i64(0)
	rec := probe_record(info, '_ready')
	virtual_call(voidptr(state), unsafe { nil }, voidptr(rec), unsafe { nil }, voidptr(&ret))
	assert state.value == 11
	assert state.handled == 'ready'
	assert classapi_dispatch_record == unsafe { nil }
}

fn test_classapi_dispatch_captures_return() {
	info := new_probe_info[ReturnProbe]('ReturnProbe')
	defer {
		dispose_class_info(info)
	}
	state := unsafe { &ReturnProbe(alloc_state[ReturnProbe]()) }
	defer {
		heap_free(voidptr(state))
	}
	rec := probe_record(info, '_ready')
	assert rec.ret == ret_bool
	mut ret := u8(0)
	classapi_dispatch_record = rec
	defer {
		classapi_dispatch_record = unsafe { nil }
	}
	fnptr := unsafe { CallHandler(rec.handler) }
	fnptr(Call{ instance: voidptr(state), args: unsafe { nil }, ret: voidptr(&ret) })
	assert state.seen
	assert ret == 1
}
