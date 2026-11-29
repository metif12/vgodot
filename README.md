# vgodot

V bindings for Godot 4.5+, forked from [asyncbtd/godot-v](https://github.com/asyncbtd/godot-v).

**Status: Phase 3 (pre-alpha). 26/26 tests pass; native class registration plus virtual dispatch verified in Godot 4.7.2 runtime, and a cold editor start exits 0. Still not production-ready.**

## خلاصه

پشتیبانی V در Godot رسمی نیست، ولی از طریق GDExtension قابل پیادهسازی است. این پروژه دو حالت را در یک ماژول واحد فراهم میکند:

1. **Script language** — فایل `.v` مثل GDScript به نود وصل میشود (از upstream به ارث رسیده).
2. **Native class API** — کلاس V در ClassDB ثبت میشود و از GDScript قابل فراخوانی است (جدید، در دست ساخت).

## What you get

- `bridge/` — the GDExtension `ScriptLanguage`, editor reload hooks, resource loader/saver, crash logging and GC-thread safety, inherited from upstream.
- `extension/interface.v` — generated C interface types from `gdextension_interface.json`.
- `guest/` — Variant conversion, dispatch, metadata and typed-array helpers.
- `classapi/` (new) — native class registration, virtual methods, signals and exported properties.
- `unify/` (new) — one set of V attributes consumed by both usage modes.
- `reflect/` (new) — compact method/hash table with typed, dynamic and vararg call paths.
- `safety/` (new) — `GodotRef[T]`, `Temp[T]`, validity guards and structured errors.
- `migrate/` (new) — versioned script state with an optional `migrate()` hook.
- `build.lock` — pinned V commit, Godot versions and generated-file hashes.
- `cmd/vgodot` — project scaffolder (`v run cmd/vgodot init my-game`).

## Design

The design goes beyond copying upstream. See [docs/DESIGN.md](docs/DESIGN.md) for the original ideas, their motivation, and the fallbacks if an idea turns out not to be implementable. Goals and non-goals are in [GOALS.md](GOALS.md); the phased plan is in [ROADMAP.md](ROADMAP.md).

## Baseline

| Item | Pinned value |
|---|---|
| Upstream commit | `50dadaa0110d3f62ebf39536f6f12d8ea0dbe140` |
| V | 0.5.2 (`fda4e4b` in upstream CI) |
| Godot | 4.5, 4.6, 4.7 (matrix) |

## Quick start (planned, not available yet)

```bash
v install metif12.vgodot
v run cmd/vgodot init my-game
cd my-game
v run bin/build.vsh
```

`bin/build.vsh` currently builds the host library (`lib/libvgodot.dll` on Windows, `.so` elsewhere) with clang and `-d godot_4_7`. The native-class library is added in Phase 3. Each library gets its own `.gdextension` file.

## License

Apache-2.0. This project contains software developed by Ross Hadden ([gdext-v](https://github.com/rawsp33d/gdext-v), MIT) via upstream. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Keep both files and license headers intact in any fork.
