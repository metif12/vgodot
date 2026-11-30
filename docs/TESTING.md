# Testing

All commands below are the ones used locally with the pinned toolchain. CI
mirrors them on Ubuntu; the authoritative job is `full-suite` in
`.github/workflows/vgodot-next.yml`.

## Local toolchain

| Tool | Path / version |
|---|---|
| V | pinned commit `fda4e4b` (V 0.5.2), built as `v-fda.exe` |
| Godot | 4.7.2-stable, used to dump the extension API |
| C compiler | clang (MSVC path hung during full-suite compilation) |

Set these once per PowerShell session:

```powershell
$v = '<path-to-v-fda-executable>'       # V 0.5.2 at commit fda4e4b
$g = '<path-to-godot-console-executable>' # Godot 4.7.2 console build
$repo = '<path-to-this-repository>'
Set-Location $repo
$env:VJOBS = '2'
$env:GODOT_EXTENSION_API = Join-Path $repo 'extension_api.json'
```

## Full suite (verified 26/26)

This is the exact locally verified invocation:

```powershell
& $v -cc clang -enable-globals -d godot_4_7 test .
```

The Ubuntu equivalent used by CI is:

```bash
VJOBS=2 GODOT_EXTENSION_API="$GITHUB_WORKSPACE/extension_api.json" \
  v -cc clang -enable-globals -d godot_4_7 test .
```

`GODOT_EXTENSION_API` is required by `bridge/entry_test.v`, which validates that
every `ScriptLanguageExtension` / `ScriptExtension` virtual method is actually
registered. Without it the test panics looking in `generator/extension_api.json`.

Last verified run: **26 passed / 26 total** with `VJOBS=2`, `-cc clang` and the
Godot 4.7.2 API dump. These workflows have never run on GitHub, so no job has
been proven green there yet.

Generated `extension/_*.v` files are git-ignored, so a fresh checkout must run
the generators below before `test .` (CI does this in the same job).

## Resource-conscious runs

One cross-platform V script replaces the old shell/PowerShell helpers:

```powershell
v run bin/run_tests.vsh focused              # 14 tests covering all subsystems
v run bin/run_tests.vsh all                  # full module suite
v run bin/run_tests.vsh one:reflect/ffi_test.v # single test
```

It sets `VJOBS=1` and `GODOT_EXTENSION_API` for the child compiler, then runs
each test process sequentially. Sequential compilation is the portable memory
cap: no OS-specific process walker is used, so the same script works on Linux,
macOS and Windows. On constrained machines prefer `focused`; a parallel
`VJOBS=2` full run was observed to reach 12 GB.

Optional environment variables:

- `VEXE` - path to the pinned V executable (defaults to `@VEXE`).
- `VREPO` - repository root (defaults to the current directory).

A focused run passed all 14 files without a kill, with free system memory
staying above 7 GB.

## Individual test

Multi-file input is not supported by the pinned compiler:

```powershell
& $v -cc clang -enable-globals -d godot_4_7 bridge/crash_test.v
```

## Regenerating bindings

```powershell
& $g --headless --editor --path test/godot_project --dump-extension-api-with-docs --quit
& $g --headless --quit --dump-gdextension-interface-json
Copy-Item test/godot_project/extension_api.json extension_api.json
& $v run generator/gen_api.vsh
& $v run generator/gen_interface.vsh
git diff --exit-code -- extension/
```

CI dumps from the repository root instead (no `--path`), which writes both JSON
files directly into the workspace. The dump must come from Godot 4.7.2: both
`build.lock` hashes and the committed `extension/interface.v` are pinned to it.

Both JSON dumps and all `extension/_*.v` files are git-ignored. The diff check
therefore only proves `extension/interface.v` is reproducible; release builds
must hash the full generated set as described in `docs/RELEASING.md`.

## Godot headless smoke

```powershell
& $g --headless --path test/godot_project --editor --quit
& $g --headless --path test/godot_project --script res://smoke.gd
```

Both exit 0. Success markers are `godot-v: logging active` in
`test/godot_project/godot_v.log` and `VGODOT_SMOKE PASS` on stdout. The native
smoke (`smoke_native.gd`) instantiates `VGodotDemo` from ClassDB when the
library was built with `-d vgodot_demo_class`.

## Advisory: ownership checking

```powershell
& $v -ownership -cc clang -enable-globals -d godot_4_7 test .
```

This is non-blocking in CI (`continue-on-error: true`); `-ownership` is not
part of the verified gate yet.

## Platform notes

- `bridge/crash_test.v` uses `fork`/`waitpid` only under `$if linux || macos`;
  the log-trail test still runs on Windows.
- Windows C declarations in `bridge/dynlib.v` must match the V stdlib signatures
  (`FreeLibrary -> bool`, `GetModuleHandleExA -> voidptr`).
- Generated vararg wrappers take array element addresses inside `unsafe`
  (fixed in `generator/src/gen_functions.v`).
- Windows and macOS CI legs are explicitly documented placeholders; the pinned
  `setup-v` action is bash/make based and Ubuntu-only (Phase 4 in ROADMAP.md).
