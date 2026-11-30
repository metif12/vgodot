# Roadmap

Last updated: 2026-11-30. Scope decision: **all ideas, including COULD items, are in v1**.

## Documentation

Start with [README.md](../README.md), then [Setup guide](docs/SETUP.md),
[API reference](docs/API.md), [Testing](docs/TESTING.md) and
[Releasing](docs/RELEASING.md).

## Spikes (Phase 0, before implementation)

| # | Question | Method | Fallback |
|---|---|---|---|
| S1 | Does V 0.5.2 expose `method.args` at comptime for generic argument marshalling? | `spikes/comptime_args` run with V 0.5.2 and pinned commit `fda4e4b` | **Answered 2026-11-29:** `$for arg in method.args` is rejected; `$if method.args[i].typ is T` works; `$for param in method.params` works with numeric type codes. Use a hybrid: numeric codes for primitives, `$if ... is T` for Godot/composite types |
| S2 | Can the generated API surface be replaced by a compact table? | Count non-generated references; prototype `reflect/api_table.v` | Hybrid: keep typed wrappers, use the table for varargs and rare methods. Generation produced **1077** `extension/_*.v` files, confirming the problem |
| S3 | Does the ScriptLanguage extension API expose the hooks needed for `migrate()` and debugger stepping? | Inspect `gdextension_interface.json` + prototype | Answered 2026-11-30: stack hooks are available, breakpoints need guest-side instrumentation; see [debugger spike](docs/DEBUGGER.md) |

## Phases

| Phase | Work | Gate | Estimate | Status |
|---|---|---|---|---|
| 0 | Spikes, pinned fork, module rename, `vgodot init`, license preservation | Upstream example runs; scaffold works; spikes answered | 2 weeks | mostly done (see findings) |
| 1 | `unify/`: attributes consumed by both script and native-class modes | The same `@[godot.NodeClass('Area2D')]` works in both modes | 3 weeks | scaffold created; integration pending |
| 2 | `reflect/`, three call paths, multi-version hash tables | One `.so` works on 4.5/4.6/4.7 | 4 weeks | prototype created; FFI wiring pending |
| 3 | `classapi/` + `safety/`: registration, virtuals, signals, props, guards | Freed-object call errors instead of crashing; signals in Inspector | 4 weeks | native class + virtual dispatch verified in Godot runtime; signals/props still pending |
| 4 | `migrate/`, `build.lock`, CI with ownership/regeneration/no-op/headless Godot, Windows + macOS | CI green on 3 platforms x 3 Godot versions | 4 weeks | `migrate/`, lockfile and workflows added; validation pending |
| 5 | Debugger (if S3 positive), generated docs, release | A demo game runs in both modes | 2-3 weeks | not started |

## Phase 0 findings (2026-11-29)

- Generation with Godot 4.7.2 produced **1077** `extension/_*.v` files.
- Comptime argument reflection: `$for arg in method.args` is rejected; use `$for param in method.params` plus `$if method.args[i].typ is T`.
- Windows C compile fixes applied: `FreeLibrary` returns `bool` (matches V stdlib), `GetModuleHandleExA` takes `voidptr`, generator wraps mutable-array element addresses in `unsafe`.
- The default Windows C compiler path hung for 35+ minutes; use `-cc clang` for all builds and tests.
- Test command: `$env:VJOBS='2'; $env:GODOT_EXTENSION_API='<repo>/extension_api.json'; v-fda -cc clang -enable-globals -d godot_4_7 test .`
- `bridge/crash_test.v` was POSIX-only; its `fork`/`waitpid` test is now guarded by `$if linux || macos`.
- Integration collisions found and resolved: duplicated `VTypeCode`, `ClassPlan`, `signal_of`, `keep_name`, `virtual_data` declarations from parallel scaffolds were renamed.
- **Full suite: 25 passed / 25 total** with `VJOBS=2`, `GODOT_EXTENSION_API=<repo>/extension_api.json`, `-cc clang`.
- Phase 2 added `reflect/ffi.v` (typed/dynamic/vararg calls) and `reflect/api_table_data.v` with real method hashes from Godot 4.5.2 (15889 rows), 4.6.3 (16349) and 4.7.2 (16822).
- Headless integration scaffold exists; `godot --script res://smoke.gd` exits 0.
- Cold-editor crash (0xC0000005, [issue #8](https://github.com/metif12/vgodot/issues/8)) was traced to `is_exposed: 1` on the four internal host classes. Setting them internal makes a cold `--editor --quit` exit 0; proper `CreationInfo6` exposure remains future work.
- **Full suite after the fix: 25 passed / 25 total** (commit `8fc165b`).
- Phase 3 verified in a real engine: `smoke_native.gd` passes (`VGodotDemo` instantiated from ClassDB), and a cold editor start still exits 0 after making ClassDB exposure editor-aware. Commit `375725a`.
- **Full suite after Phase 3: 26 passed / 26 total.** Remaining: signals/property Inspector fidelity and Phase 4 cross-platform CI.
- 2026-11-30 follow-up: unified registration, version selection, thread-safe dispatch, CI and release docs were implemented by parallel agents. Enabling new property/signal registration crashed Godot 4.7.2 during native class registration ([issue #9](https://github.com/metif12/vgodot/issues/9)); those two registration files were reverted to the stable version to keep the engine path green. Issues 1-7 were closed as the corresponding milestones were delivered.
- CI now defines the verified full-suite, regeneration no-op and advisory
  ownership jobs in `.github/workflows/vgodot-next.yml`. They have never run on
  GitHub; see [docs/TESTING.md](docs/TESTING.md) and
  [docs/RELEASING.md](docs/RELEASING.md).

Total estimate: 5-6 months full-time. Feature flags (`-d vgodot_reflect_table`, `-d vgodot_migrate`, ...) keep unfinished pieces isolated.

## Dependencies

- Godot 4.5/4.6/4.7 binaries for API dumps and headless tests (not present in the current environment yet).
- V 0.5.2 at commit `fda4e4b` (local V 0.5.2 available for pure-V spikes).
- Upstream may keep moving; merge policy and pin are tracked in `build.lock`.
