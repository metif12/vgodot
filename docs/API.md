# API reference

Public surface of the `vgodot` module, grouped by directory. Signatures are
stable within a phase; items marked `prototype` have no engine FFI wired yet.

## `unify` - one compile-time plan

- `pub struct ClassPlan` - name, base, flags, methods, fields, props, signals,
  links and RPC names for one V struct.
- `pub fn plan[T]() ClassPlan` - reads `T.attributes`, `T.methods` and
  `T.fields` with `$for`/`$if`. This is the single source of truth used by the
  script backend and by unit tests.
- `pub enum VTypeCode` - numeric comptime type codes verified in
  [spikes/README.md](../spikes/README.md): `voidptr=2`, `i8=5`, `i16=6`,
  `int=8`, `i64=9`, `u8=11`, `u16=12`, `u64=14`, `f32=16`, `f64=17`,
  `bool=19`, `string=21`, `unknown=0` for composites.
- `pub fn plan_prop_records(p ClassPlan) []PropRecord` - converts exported
  fields to the shared record shape.
- `pub fn plan_signal_records(p ClassPlan) []SignalRecord` - converts signals.
- `pub fn plan_method_records(p ClassPlan) []MethodRecord` - converts methods.
- `pub fn plan_owns_field(p ClassPlan, name string) bool` - ownership query
  used by the native-class lifetime code.

## `reflect` - method tables and call paths

- `pub struct MethodRow` - class, method, `hash u64`, `arg_codes`, `ret_code`,
  `is_vararg`, `ptrcall_enabled`.
- `pub struct ApiTable` with `add(row)` and `find(class, method) ?&MethodRow`.
- `pub enum VTypeCode`, `pub fn code_of[T]() VTypeCode`,
  `pub fn is_primitive(code) bool`.
- `pub enum CallPath` and `pub fn choose_path(row &MethodRow) CallPath` -
  `vararg -> vararg_call`, unsupported/ptrcall-disabled -> `dynamic_call`,
  otherwise `ptrcall`.
- `pub fn code_to_variant_type(code) ?GDExtensionVariantType`.
- `pub fn ptrcall_method(table, object, class, method, args, ret) !` - typed
  fast path via `classdb_get_method_bind` and `object_method_bind_ptrcall`.
- `pub fn call_method_dynamic(...) !GDExtensionCallError` - Variant path via
  `object_method_bind_call`; required for varargs and composite types.
- `pub fn call_auto(...) !bool` - chooses the path from the row.
- `pub fn clear_bind_cache()` - drop cached method binds after a reload.
- `api_rows_4_5()`, `api_rows_4_6()`, `api_rows_4_7()`, `api_rows(version)` -
  generated hash tables from real Godot dumps (15889 / 16349 / 16822 rows).
- `pub fn engine_version() string`, `pub fn active_api_rows() []MethodRow`,
  `pub fn reset_api_version_cache()` - runtime version detection through
  `get_godot_version2` with a legacy fallback and a 4.7 safety fallback.

## `classapi` - native classes

- `pub fn register_native_class[T](class_name, base_name string)
  &NativeClassInfo` - register a V struct as a native class. The live path
  keeps the stable registration shape; see [issue #9](https://github.com/metif12/vgodot/issues/9).
- `pub struct NativeClassInfo` - class/base name, creation info, methods,
  props, signals, virtuals and kept StringNames.
- `pub fn derive_class_name[T](override string) string`.
- `pub fn abi_info(info, create, free, vdata, vcall) ClassInfo` - maps the
  plan onto the raw 160-byte ABI mirror. Extra hooks are left nil; a class5
  mirror with garbage hook pointers crashed Godot 4.7.2.
- `pub fn collect_virtuals[T](info &NativeClassInfo)` - comptime scan of
  virtual methods; stores typed thunks in the virtual map.
- `pub fn godot_virtual_name(method string) string` and `v_virtual_name(...)`.
- `pub fn register_properties(info &NativeClassInfo) int` - legacy property
  registration with nil accessors.
- `pub fn register_signals(info &NativeClassInfo) int` - signal registration.
- `pub fn clear_native_fields[T](instance voidptr)` - clears V-owned strings
  and slices before `heap_free`.

## `safety` - lifetime helpers

- `pub struct GodotRef[T]` - typed Godot object reference with `is_valid()`,
  `get() ?T`, `last_error()` and `release()`.
- `new_temp_name`, `new_temp_string`, `new_temp_variant` - temporary handles
  with idempotent `cleanup()`.
- `pub fn validate_object(ptr voidptr) bool` and `pub fn safe_call[T](...)`.
- `pub struct SafetyError` and `pub fn describe(err SafetyError) string`.

## `migrate` - state evolution

- `pub fn encode_state[T](value T) !string` and `decode_state[T](raw) !T`.
- `pub fn state_version(raw string) int` - reads the envelope version without
  decoding the payload; returns -1 for invalid input.
- `pub type MigrateFn = fn (int, string) !string`.
- `register_migration(name, fn)` and `apply_migration(name, from, to, data)`.

## `cmd/vgodot` - CLI

Run with `v run cmd/vgodot <command>`:

- `init <name>` - scaffold a project with `v.mod`, `.gdextension`, a build
  script and a sample class.
- `doctor` - v-doctor style report on V, clang, Godot, repository layout,
  generated bindings and `build.lock`. Exits 1 on failures, 0 on warnings.
- `setup` (alias `tui`) - line-based cross-platform setup assistant with a
  menu for doctor, API dump, generation, build and focused tests.
  `setup --yes` runs all steps with detected defaults, non-interactively.

The CLI uses only V's standard library; no shell scripts are involved.

Doctor helper API (in `cmd/vgodot/doctor.v`):

- `pub enum CheckStatus` - `ok`, `warn`, `fail`.
- `pub struct Check` - name, status, detail and fix hint.
- `pub fn parse_lock(text string) map[string]string`.
- `pub fn summarize(checks []Check) (int, int)` - failures, warnings.
- `pub fn doctor_checks(repo string) []Check`.
- `pub fn print_doctor(repo string) (int, int)`.
