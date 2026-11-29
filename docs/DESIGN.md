# Design notes

Labels: **verified** = checked against a source; **proposal** = original design in this project; **open** = needs a spike.

## Verified starting points

- Godot officially supports only GDScript, C# and C++ via GDExtension; other languages are community bindings ([docs](https://docs.godotengine.org/en/stable/tutorials/scripting/other_languages.html)).
- GDExtension has three inputs: `gdextension_interface.h/json`, `extension_api.json` and the `.gdextension` file ([docs](https://docs.godotengine.org/en/stable/engine_details/engine_api/gdextension/what_is_gdextension.html)).
- Interface functions are never removed or changed incompatibly and carry a `since` key ([docs](https://docs.godotengine.org/en/stable/engine_details/engine_api/gdextension/gdextension_interface_json_file.html)).
- Varargs methods cannot be called with `ptrcall` ([gdext-v#19](https://github.com/rawsp33d/gdext-v/issues/19)).
- Method hashes come from `extension_api.json` and are used by `classdb_get_method_bind`, `variant_get_ptr_builtin_method` and `variant_get_ptr_utility_function` ([vgdextension generator](https://github.com/jcweaver997/vgdextension/blob/main/gen_api.vsh)).
- V 0.5.2 added ownership checking behind `-ownership` ([release notes](https://github.com/vlang/v/releases/tag/0.5.2)).
- Upstream's `register[T]()` enumerates 0/1/2 arguments and a fixed type list, and stores script metadata in a path-keyed registry ([source](https://github.com/asyncbtd/godot-v/blob/develop/guest/register.v), [registry](https://github.com/asyncbtd/godot-v/blob/develop/bridge/registry.v)).
- Verified 2026-11-29 with V 0.5.2 and pinned `fda4e4b`: `$for arg in method.args` is rejected; `$if method.args[i].typ is T` works; `$for param in method.params` works with numeric type codes. See [spikes/README.md](../spikes/README.md). Generic marshalling therefore needs a hybrid: numeric codes for primitives, `$if ... is T` for composite types.

## Proposals

### One registration source

Read `T.attributes`, `T.methods` and `T.fields` once in `unify/` and emit either script metadata or a `GDExtensionClassCreationInfo2` registration, selected by a build define. Avoids two divergent APIs.

### No giant generated tree

Keep `extension/interface.v` plus a compact `reflect/api_table.v` of `(class, method, hash, arg_codes, ret_code)` rows. Use generic marshalling instead of generating one typed function per method. Typed wrappers remain only for hot types. **Open:** S2.

### Three call paths

1. typed `ptrcall` with cached `GDExtensionMethodBind`,
2. dynamic `call` with `Variant` conversion and a filled `GDExtensionCallError`,
3. varargs always through `call`.

The path is chosen at registration time, not at call time.

### One binary, three hash tables

Embed hash tables generated from Godot 4.5/4.6/4.7 dumps; read the engine version through the interface at load time and select a table. Set `compatibility_maximum` to an untested version boundary. **Open:** confirm that all interface functions used exist in 4.5.

### Ownership and guards

`GodotRef[T]` ties V lifetime to Godot's `reference()`/`unreference()` and instance-binding callbacks; `Temp[T]` uses V `defer` to destroy `StringName`/`String`/`Variant`. Before every Object call, validate the instance and return a structured `GDError` instead of crashing. Run `-ownership` on the binding core in CI.

### Reproducibility

`build.lock` records V commit, Godot versions, interface hash and generated-file hashes. CI regenerates and asserts a clean `git diff`. Pre-generated bindings ship in releases.

### Migration

A versioned `State` contract plus `migrate(old_bytes, version)` lets saved scenes survive script struct changes. **Open:** S3.

### Two libraries

`libvgodot.so` (language host, upstream entry `godot_v_init`) and `libvgodotclass.so` (native classes, new entry `godot_v_class_init`). Globals such as `godot_host` do not cross shared-library boundaries, so two libraries are simpler than splitting globals inside one binary. A later refactor may split the module into `godot` core and `godot.script` to make one binary possible.
