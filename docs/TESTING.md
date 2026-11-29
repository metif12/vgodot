# Testing

## Local toolchain

| Tool | Path / version |
|---|---|
| V | pinned commit `fda4e4b` (V 0.5.2), built as `v-fda.exe` |
| Godot | 4.7.2-stable, used to dump the extension API |
| C compiler | clang (MSVC path hung during full-suite compilation) |

## Full suite

```powershell
$env:VJOBS = '2'
$env:GODOT_EXTENSION_API = 'D:\MyProjects\vgodot\extension_api.json'
& 'D:\MyProjects\v-wt-vgodot\v-fda.exe' -cc clang -enable-globals -d godot_4_7 test .
```

`GODOT_EXTENSION_API` is required by `bridge/entry_test.v`, which validates that
every `ScriptLanguageExtension` / `ScriptExtension` virtual method is actually
registered. Without it the test panics looking in `generator/extension_api.json`.

## Individual test

Multi-file input is not supported by the pinned compiler:

```powershell
& $v -cc clang -enable-globals -d godot_4_7 bridge/crash_test.v
```

## Regenerating bindings

```powershell
$g = 'C:\Users\xman\AppData\Local\Temp\opencode\godot472\Godot_v4.7.2-stable_win64.exe'
& $g --headless --editor --path test/godot_project --dump-extension-api-with-docs --quit
& $g --headless --quit --dump-gdextension-interface-json
Copy-Item test/godot_project/extension_api.json extension_api.json
& $v run generator/gen_api.vsh
& $v run generator/gen_interface.vsh
```

Both JSON dumps are git-ignored; `build.lock` records their hashes.

## Platform notes

- `bridge/crash_test.v` uses `fork`/`waitpid` only under `$if linux || macos`;
  the log-trail test still runs on Windows.
- Windows C declarations in `bridge/dynlib.v` must match the V stdlib signatures
  (`FreeLibrary -> bool`, `GetModuleHandleExA -> voidptr`).
- Generated vararg wrappers take array element addresses inside `unsafe`
  (fixed in `generator/src/gen_functions.v`).
