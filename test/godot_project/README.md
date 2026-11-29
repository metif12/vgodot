# vgodot headless integration project

Minimal Godot 4.7 project used to prove that the V host library can be built,
loaded by Godot as a GDExtension, and driven from a headless script.

## Layout

| Path | Purpose |
| --- | --- |
| `project.godot` | Engine config (`gl_compatibility`, no main scene). |
| `lib/godot.gdextension` | Declares `godot_v_init` as the entry symbol and maps each platform to `libvgodot`. |
| `lib/libvgodot.*` | Built host library (generated, not committed). |
| `bin/build_and_copy.vsh` | Builds the library with the pinned V toolchain and copies it into `lib/`. |
| `smoke.gd` | `SceneTree` script that checks `ClassDB.class_exists("Node")` and prints a marker. |

## Toolchain

- V: pinned commit `fda4e4b` (`v-fda.exe`, V 0.5.2). See `build.lock`.
- C compiler: `clang` (tcc is deliberately avoided; Godot rejects its libraries).
- Godot: 4.7.2-stable win64 (or 4.5+/4.6+ for the CI matrix).
- Define `-d godot_4_7` matches the generated API in `extension_api.json`.

## Reproduce

Run all commands from the repository root.

### 1. Build and stage the library

With the `.vsh` wrapper (OS-aware: `.dll` / `.so` / `.dylib`, uses `@VEXE`):

```sh
v run test/godot_project/bin/build_and_copy.vsh
```

Or the underlying command directly (Windows example):

```sh
v-fda -cc clang -shared -enable-globals -d godot_4_7 \
  -o test/godot_project/lib/libvgodot.dll .
```

On Linux replace the output with `test/godot_project/lib/libvgodot.so`; on macOS
with `.../libvgodot.dylib`.

### 2. Confirm the extension initializes (editor scan)

```sh
godot --headless --path test/godot_project --editor --quit
```

The extension writes its own trail to `test/godot_project/godot_v.log`:

```
godot-v: logging active; crash reports and errors append to this file
```

See "Current status" below for the observed result on Windows.

### 3. Run the GDScript smoke test

```sh
godot --headless --path test/godot_project --script res://smoke.gd
```

Expected markers on stdout:

```
VGODOT_SMOKE class_exists(Node)=true
VGODOT_SMOKE PASS
```

### Capturing a log on Windows (PowerShell)

```powershell
$log = Join-Path $env:TEMP 'opencode/godot_headless.log'
& godot --headless --path test/godot_project --editor --quit 2>&1 |
  Tee-Object -FilePath $log
"EXITCODE=$LASTEXITCODE"
```

## Current status (Phase 2/4 proof, Windows / Godot 4.7.2)

`godot_v_init` **did run**: the persistent log contains the "logging active"
line and Godot reported the extension's own `game v.mod not found ...` error.
The headless editor then crashed with an access violation. Exact excerpt from
`%TEMP%/opencode/godot_headless_editor.log`:

```
ERROR: game v.mod not found at D:\MyProjects\vgodot\test\godot_project\v.mod
   at: push_error (core/variant/variant_utility.cpp:1023)
...
Unhandled Exception 0xc0000005 at 7ff6ad64d042
print_backtrace_skipping_top_frames is not implemented
EXITCODE=-1073741819  (0xC0000005)
```

This is recorded as a finding for the owning Phase 3/4 work; the extension
source is intentionally left unchanged by this proof.

The `--script` smoke run succeeded (exit code `0`) and printed both
`VGODOT_SMOKE class_exists(Node)=true` and `VGODOT_SMOKE PASS`. At shutdown it
emitted Godot `ERROR: BUG: Unreferenced static string to 0: ...` messages for
the registered class/method StringNames and an `ObjectDB instances were
leaked` warning — a second cleanup-time finding, also left unchanged here.

Note: `--headless --quit` without `--editor` and without a main scene only
prints `Error: Can't run project: no main scene defined in the project.` and
does not drive the extension; use `--editor --quit` or `--script` as above.
