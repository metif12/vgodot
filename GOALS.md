# Goals

## Mission

Make V a first-class, ergonomic way to write Godot games, without forking Godot and without waiting for official language support (Godot states there are no plans to support additional languages officially).

## Goals

1. **Two levels, one source of truth.** The same V struct can be used as a script attached to a node and as a native class registered in ClassDB. Attributes are read once at compile time.
2. **Safety by construction.** No crashes when calling methods on freed Godot objects; no manual `deinit()` for temporary `StringName`/`String`/`Variant`; errors propagated as typed values and surfaced in Godot's debugger.
3. **One binary across Godot versions.** Detect the engine version at load time and select the matching method-hash table; do not require per-version compile defines.
4. **Reproducible builds.** A `build.lock` pins the V commit, Godot versions and hashes of all generated artifacts; regeneration must be a no-op in CI.
5. **Tested in the engine.** Unit tests are not enough: a headless Godot project asserts that methods, properties and signals really exist in ClassDB.
6. **Low setup friction.** A `vgodot init` scaffold creates a working project, and pre-generated bindings are shipped in releases so consumers do not need a Godot binary just to build.

## Non-goals

- Official Godot language support or changes to Godot core.
- Replacing GDScript.
- Web/browser export (GDExtension shared libraries do not fit that target).
- Rewriting the entire generated API surface by hand.

## Success criteria (definition of done)

- [ ] `vgodot init` creates a runnable project in an empty directory.
- [ ] One struct works both as a script and as a native class.
- [ ] Methods with 0, 1 and many arguments, plus varargs, are exported correctly.
- [ ] Calling a method on a freed Object returns a structured error instead of crashing.
- [ ] Signals and exported properties are visible in the Inspector and callable from GDScript.
- [ ] One `.so` runs on Godot 4.5, 4.6 and 4.7 without per-version defines.
- [ ] A saved scene survives a script struct change through `migrate()`.
- [ ] Regeneration produces no diff; CI is green on Linux, Windows and macOS.
- [ ] Headless Godot integration tests pass with GDScript assertions.
- [ ] `LICENSE` and `NOTICE` are intact and every new source file has a license header.
