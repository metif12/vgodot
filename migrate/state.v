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

// The pinned V 0.5.2 compiler removed the old cJSON based `json` module and
// ships its replacement as `json2`. The alias keeps the code reading as the
// `json` module while using the compiler that is actually available.
import json2 as json

// State is the versioned envelope written with a saved scene.
// `data` is JSON text produced by `encode_state`, not an already decoded value.
//
// A save/load cycle looks like this:
//
//   payload := encode_state(fields)!
//   raw := encode_state(State{version: 2, data: payload})!
//   from := state_version(raw)
//   envelope := decode_state[State](raw)!
//   fields := decode_state[Fields](envelope.data)!
pub struct State {
pub:
	version int
	data    string
}

// VersionProbe decodes just the version field. Unknown fields, including the
// potentially large `data` payload, are ignored by the decoder.
struct VersionProbe {
	version int
}

// encode_state serialises any value to JSON text.
pub fn encode_state[T](value T) !string {
	return json.encode[T](value)
}

// decode_state parses JSON text previously produced by encode_state.
pub fn decode_state[T](raw string) !T {
	return json.decode[T](raw)
}

// state_version reads only the version field of an encoded State.
// It returns -1 for text that is not a JSON object carrying a version field.
pub fn state_version(raw string) int {
	if raw.len == 0 || !raw.contains('"version"') {
		return -1
	}
	probe := json.decode[VersionProbe](raw) or { return -1 }
	return probe.version
}
