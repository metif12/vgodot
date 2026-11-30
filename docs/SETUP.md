# Setup guide

This guide reproduces the toolchain used to build and test vgodot locally.
All paths below are placeholders; replace them as needed on your platform.

For a guided setup, let the CLI detect what is available:

```powershell
v run cmd/vgodot doctor   # report toolchain and repository health
v run cmd/vgodot setup    # interactive menu; --yes runs all steps
```

## 1. Toolchain

| Tool | Required version | Notes |
|---|---|---|
| V | 0.5.2, commit `fda4e4b` | The pinned compiler is used in CI and for all tests. |
| Godot | 4.5, 4.6 or 4.7 | 4.7.2-stable was used for the verified dumps. |
| C compiler | clang | The default Windows C path hung during full-suite builds. |

Build the pinned V compiler from a V checkout:

```powershell
$V_CHECKOUT = '<path-to-your-v-checkout>'
$PINNED_V = '<path-for-pinned-v-executable>'
git -C $V_CHECKOUT worktree add <path-for-pinned-worktree> fda4e4b
& "$V_CHECKOUT\v.exe" -o $PINNED_V `
    <path-for-pinned-worktree>\cmd\v
```

If V 0.5.2 is already on `PATH`, set `$v = 'v'` and skip this step.

## 2. Dump the Godot APIs

The editor must start once in editor mode for the API dump:

```powershell
$g = '<path-to-godot-editor-executable>'
& $g --headless --editor --path test/godot_project `
    --dump-extension-api-with-docs --quit
& $g --headless --quit --dump-gdextension-interface-json
Copy-Item test/godot_project/extension_api.json extension_api.json
```

Both JSON files are git-ignored. Their SHA-256 hashes are recorded in
[`build.lock`](../build.lock).

## 3. Generate bindings

```powershell
& $v run generator/gen_api.vsh
& $v run generator/gen_interface.vsh
```

This creates `extension/_*.v` (about 1077 files, git-ignored) and refreshes
`extension/interface.v`. The method-hash tables are generated separately:

```powershell
& $v run generator/gen_api_table.vsh `
    path/to/45/extension_api.json `
    path/to/46/extension_api.json `
    extension_api.json
& $v fmt -w reflect/api_table_data.v
& $v fmt -w reflect/api_table_data.v
```

The second `fmt` pass is needed for a stable format.

## 4. Build the host library

```powershell
& $v -cc clang -shared -enable-globals -d godot_4_7 `
    -o test/godot_project/lib/libvgodot.dll .
```

Or use the build script:

```powershell
& $v run test/godot_project/bin/build.vsh
```

The native-class demo variant uses `-d vgodot_demo_class` and the script
`test/godot_project/bin/build_demo.vsh`.

## 5. Run tests

See [TESTING.md](TESTING.md) for the exact full-suite command. Short version:

```powershell
$env:VJOBS = '2'
$env:GODOT_EXTENSION_API = Join-Path $repo 'extension_api.json'
& $v -cc clang -enable-globals -d godot_4_7 test .
```

## 6. Headless Godot smoke tests

```powershell
$g = '<path-to-godot-console-executable>'
& $g --headless --path test/godot_project --script res://smoke.gd
& $g --headless --path test/godot_project --script res://smoke_native.gd
```

Use the `_console.exe` build on Windows so stdout/stderr are captured.

## 7. Scaffold a new project

```powershell
& $v run cmd/vgodot init my-game
```

The scaffolder writes `v.mod`, a `.gdextension` file, a build script and a
sample V class with attributes.
