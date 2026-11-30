# vgodot

V bindings for Godot 4.5+, forked from [asyncbtd/godot-v](https://github.com/asyncbtd/godot-v).

**Status: pre-alpha.** The pinned toolchain passes 26/26 tests, a Godot 4.7.2
cold editor start exits 0, and native classes can be instantiated from GDScript.
Not production-ready. See [Known issues](#known-issues).

## What it is

Godot does not officially support V. This project uses GDExtension to provide
two ways to write game logic in V:

1. **Script language** - `.v` files attach to nodes, like GDScript. Inherited
   from upstream.
2. **Native class API** - a V struct is registered in ClassDB and can be
   instantiated and called from GDScript.

Both consume one compile-time plan (`unify/plan.v`) in the script backend. The
native backend currently uses a stable, verified registration path; see
[issue #9](https://github.com/metif12/vgodot/issues/9) for why.

## Documentation

| Document | Contents |
|---|---|
| [Setup guide](docs/SETUP.md) | toolchain install, API dump, build, headless tests |
| [API reference](docs/API.md) | public functions and types by module |
| [Goals and non-goals](GOALS.md) | mission, success criteria |
| [Roadmap](ROADMAP.md) | phases, verified findings, remaining work |
| [Design notes](docs/DESIGN.md) | architecture decisions and fallbacks |
| [Testing](docs/TESTING.md) | exact local and CI commands |
| [Releasing](docs/RELEASING.md) | versioning and release procedure |
| [Debugger spike](docs/DEBUGGER.md) | what Godot debug hooks can support |
| [Comptime spikes](spikes/README.md) | verified V 0.5.2 reflection facts |

## Quick start

```powershell
# 1. Check the toolchain and get fix hints.
v run cmd/vgodot doctor

# 2. Guided setup (or: v run cmd/vgodot setup --yes for defaults).
v run cmd/vgodot setup

# 3. Scaffold a project.
v run cmd/vgodot init my-game
cd my-game

# 4. Build the host library with clang.
v run bin/build.vsh
```

Two libraries are planned: `libvgodot` (script language host) and a
native-class library. The headless demo under `test/godot_project` shows both.

## Repository layout

- `bridge/` - ScriptLanguage, editor hooks, crash logging, GC-thread safety.
- `extension/` - generated Godot class bindings and the C interface.
- `guest/` - Variant conversion, dispatch, metadata, typed arrays.
- `runtime/` - interface loader and shared wrappers.
- `unify/` - one compile-time plan for attributes, fields and methods.
- `reflect/` - compact method/hash tables and typed/dynamic/vararg calls.
- `classapi/` - native class registration, virtual dispatch, lifetime.
- `safety/` - `GodotRef`, temporary handles, validity guards.
- `migrate/` - versioned state and `migrate()` hooks.
- `cmd/vgodot` - project scaffolder.

## Baseline

| Item | Pinned value |
|---|---|
| Upstream commit | `50dadaa0110d3f62ebf39536f6f12d8ea0dbe140` |
| V | 0.5.2 (`fda4e4b` in CI) |
| Godot | 4.5, 4.6, 4.7 (hash tables from real dumps) |
| Tested engine | Godot 4.7.2-stable win64 |

## Known issues

- Registering new exported properties or signals on a native class crashes
  Godot 4.7.2; those registration files were reverted to the stable version.
  Tracked in [issue #9](https://github.com/metif12/vgodot/issues/9).
- Windows/macOS CI legs are documented placeholders.
- Breakpoint debugging needs guest-side instrumentation; see
  [debugger spike](docs/DEBUGGER.md).

## License

Apache-2.0. This project contains software developed by Ross Hadden
([gdext-v](https://github.com/rawsp33d/gdext-v), MIT) via upstream. Keep
[LICENSE](LICENSE), [NOTICE](NOTICE) and license headers intact in any fork.
