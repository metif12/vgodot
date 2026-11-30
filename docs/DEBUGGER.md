# Debugger spike (S3)

Answered 2026-11-30 by static inspection only. No build, no Godot run and no
runtime assertion were made for this spike.

Labels: **verified** = read from the pinned dumps or vgodot source;
**proposal** = design suggestion; **unknown** = needs a runtime experiment.

Sources (at repo root unless noted):

- `extension_api.json` - Godot 4.7.2 class/method dump with docs.
- `gdextension_interface.json` - 179 C interface functions (`interface` array).
- `bridge/method_table.v`, `bridge/classes.v`, `bridge/language.v`,
  `bridge/variant_io.v`, `extension/_EngineDebugger.v`.

## 1. Debug virtuals: dump vs implementation

All 11 methods below are in `ScriptLanguageExtension`
(`extension_api.json:291218`); each has `is_virtual: true` and
`is_required: true`. "V line" refers to `bridge/method_table.v`.
Here `i32` means `int` with `"meta": "int32"` in the dump.

| Virtual | Dump line | Verified signature | V line | Handler |
|---|---|---|---|---|
| `_debug_get_error` | 291979 | `() -> String` | 70 | none |
| `_debug_get_stack_level_count` | 291992 | `() -> i32` | 71 | none |
| `_debug_get_stack_level_line` | 292006 | `(i32) -> i32` | 72 | none |
| `_debug_get_stack_level_function` | 292027 | `(i32) -> String` | 73 | none |
| `_debug_get_stack_level_source` | 292047 | `(i32) -> String` | 74 | none |
| `_debug_get_stack_level_locals` | 292067 | `(i32,i32,i32) -> Dictionary` | 75 | none |
| `_debug_get_stack_level_members` | 292097 | `(i32,i32,i32) -> Dictionary` | 76 | none |
| `_debug_get_stack_level_instance` | 292127 | `(i32) -> void*` | 77 | none |
| `_debug_get_globals` | 292147 | `(i32,i32) -> Dictionary` | 78 | none |
| `_debug_parse_stack_level_expression` | 292172 | `(i32,String,i32,i32) -> String` | 79 | none |
| `_debug_get_current_stack_info` | 292206 | `() -> Array[Dictionary]` | 80 | none |

Argument names (verified from the dump, omitted from the table for width):

- `level` for line, function, source, instance and locals/members.
- `max_subitems`, `max_depth` after `level` for locals and members.
- `max_subitems`, `max_depth` for globals.
- `level`, `expression`, `max_subitems`, `max_depth` for parse expression.

"none" means the `MethodSpec` has no handler: `call_virtual` in
`bridge/classes.v:206-221` calls `write_stub` with the declared return kind.
The result is an empty string, `0`, an empty `Dictionary`/`Array` or a null
pointer (`bridge/method_table.v:17-33`). No virtual returns real state today.

Other verified observations:

- `VLanguage` is registered as a `ScriptLanguageExtension` subclass
  (`bridge/classes.v:35`); the language object pointer is created and kept at
  `godot_host.api.language` (`bridge/init.v:45`).
- Dump has 60 `ScriptLanguageExtension` methods; the table has 59 language
  specs. The one absent name is `_preferred_file_name_casing`
  (dump line 291803). It is unrelated to debugging.
- `virtual_data` in `bridge/classes.v:194-204` resolves virtuals by StringName
  pointer (keys are kept alive by `keep_name`), not by the dump method hash.
- `write_number` writes a full `i64` (`bridge/variant_io.v:23-27`) while the
  dump declares `int32` for count/line. Low bytes are correct on little-endian;
  this is a latent ABI risk worth a dedicated test (**proposal**).
- No `_debug*` virtual exists on `ScriptExtension`, `ScriptLanguage` or any
  script-instance class in the dump (verified by grep for `"_debug`).

## 2. Other hooks the dump exposes

Engine-side debugger control is present as engine classes, not as C interface
functions. The generated wrapper in `extension/_EngineDebugger.v` already
calls them via `global_get_singleton` and cached method binds:

| Hook | Dump | Wrapper line |
|---|---|---|
| `EngineDebugger.is_active()` | 118421 | 46 |
| `EngineDebugger.line_poll()` | 118601 | 165 |
| `EngineDebugger.debug(can_continue, is_error_breakpoint)` | 118629 | 190 |
| `EngineDebugger.script_debug(language, ...)` | 118650 | 207 |
| `EngineDebugger.set/get_lines_left`, `set/get_depth` | 118675-118731 | 218-246 |
| `EngineDebugger.is_breakpoint(line, source)` | 118733 | 250 |
| `EngineDebugger.is_skipping_breakpoints()` | 118756 | 263 |
| `EngineDebugger.insert/remove/clear_breakpoints` | 118768-118815 | 271-296 |
| `ScriptEditor.get_breakpoints()` | 290252 | editor class |
| `EditorDebuggerPlugin._get_breakpoints()` | 112724 | editor virtual |

C interface (`gdextension_interface.json`): the only debug-named functions are
`print_error`, `print_error_with_message`, `print_warning`,
`print_warning_with_message`, `print_script_error` and
`print_script_error_with_message` (since 4.1). They log to the built-in
debugger and terminal; none pauses execution. A full listing of all 179
interface names shows no `debug*`, `breakpoint*`, `step*`, `ScriptDebugger*` or
VM trap/break function. This is a verified negative result.

`ScriptLanguageExtensionProfilingInfo` exists as a native struct
(`extension_api.json:380754`) with signature/call_count/total_time/self_time.
It supports the profiling virtuals, not breakpoints.

No `ScriptEditorExtension` class exists in the dump (verified by grep), so a
custom-language editor is not offered a first-class breakpoint gutter hook.

## 3. Feasibility verdict

### Stack inspection: feasible (with real work)

**Verified:** the engine has all 11 query hooks and vgodot registers all 11.
The missing piece is state: the bridge has no frame stack and no handlers.
**Proposal:** maintain a bounded frame stack in the V host (source path,
function name, line, instance pointer), push/pop it at instrumented V function
boundaries, and map the 11 virtuals onto it. Locals/members/globals also need
V-to-Variant conversion; `reflect/ffi.v` already has the Variant constructors
needed for the reverse direction. **Verdict:** practical for file/function/line
and instance reporting; dictionaries and expression evaluation are a second
step. **Unknown:** whether the editor calls these hooks reliably for a
non-GDScript language - needs one headless remote-debug smoke test.

### Breakpoints and stepping: not feasible from hooks alone

**Verified:** the engine can be asked to pause via
`EngineDebugger.script_debug(language, ...)`, breakpoint state can be queried
with `is_breakpoint`, and `line_poll`/`lines_left`/`depth` exist for stepping.
The language object pointer is already available. **Verified negative:** there
is no C interface call to inject a trap into compiled V code, and no extension
virtual that the engine calls to ask "should I stop at this line?". The engine
only pulls stack information after a pause; it cannot create the pause for us.
**Proposal:** breakpoints require cooperative checks inserted into V-generated
code (or an interpreter mode) at statement boundaries. At each check, call
`is_active`/`is_breakpoint`, then `script_debug` to pause. Step over/into/out
maps to `set_lines_left`/`set_depth` plus per-statement polls. This is a
compiler/runtime change, not a bridge-only change. **Verdict:** full debugger
stepping should stay deferred (as the ROADMAP fallback says) unless guest-side
instrumentation is funded. Stack display alone is in reach for v1.

### S3 answer

Partial positive: the ScriptLanguage extension surface exposes all stack
inspection hooks, but it does not expose a way to break into compiled V code.
Store state as JSON in a Godot Resource (the existing fallback) is unaffected.
Mark S3 as "stack hooks yes, breakpoints need guest instrumentation; defer
full debugger".

## 4. Minimal implementation plan (proposal)

Effort assumes one engineer already familiar with this repo; no full builds or
integration runs were part of this spike.

| Phase | Work | Effort |
|---|---|---|
| 0 | Add handler assertions for the 11 spec rows; register the missing | 0.5 day |
|   | `_preferred_file_name_casing`; add an int32-return regression test. | |
| 1 | Frame model in `bridge/`: bounded stack, source/function/line/instance, | 2-3 days |
|   | clear on `_thread_enter`/`_thread_exit`; handlers for error, count, | |
|   | line, function, source, instance and current stack info. | |
| 2 | Locals/members/globals dictionaries from V values; implement | 3-5 days |
|   | `parse_stack_level_expression` with a small safe evaluator. | |
| 3 | Guest instrumentation: emit statement-boundary probes in generated V | 1-2 weeks |
|   | code; query `EngineDebugger.is_breakpoint`; call `script_debug`; | |
|   | implement lines-left/depth stepping. Gate behind a build define. | |
| 4 | Editor side: plugin using `_get_breakpoints`/message capture to show | 3-5 days |
|   | V frames and breakpoints (no `ScriptEditorExtension` exists). | |
| 5 | Verification: headless `--remote-debug` smoke, one test per virtual, | 2-3 days |
|   | repeat on Godot 4.5/4.6/4.7; confirm stack renders in the editor. | |

A stack-only v1 slice is phases 0-2 and roughly 1 week. Full breakpoint and
step support is phases 0-5 and roughly 3-4 weeks, dominated by phase 3.

Exit criteria for phase 1: an intentionally paused V script shows its file,
function and line in the Godot debugger stack panel, and unit tests prove each
handler returns non-stub values (disable a handler and watch its test fail).
