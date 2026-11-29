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

// This struct exists only in `-d vgodot_demo_class` builds. It is a minimal
// native class used by the headless Godot integration test to prove that
// register_native_class plus virtual dispatch work in a real engine.
$if vgodot_demo_class ? {
	struct VGodotDemo {
	mut:
		ticks int
	}

	fn (mut d VGodotDemo) ready() {
		log_line('VGodotDemo ready')
	}

	fn (mut d VGodotDemo) process(_delta f64) {
		d.ticks++
	}
}
