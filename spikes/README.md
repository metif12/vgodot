# Spikes

Reproducible experiments that answer design questions before implementation.

## S1: comptime method arguments (answered 2026-11-29)

Compilers used:

```powershell
& 'D:\MyProjects\v-wt-vgodot\v-fda.exe' run spikes\comptime_args\main.v
& 'D:\MyProjects\v-wt-vgodot\v-fda.exe' run spikes\comptime_args\args_if.v
```

Both V 0.5.2 release (`29ca0f2`) and the upstream-pinned commit (`fda4e4b`) were checked; results are the same.

Findings:

- `$for arg in method.args` is **rejected** (`unknown kind 'args'`; allowed: methods, fields, values, variants, attributes, params).
- `$if method.args.len == N` and `$if method.args[i].typ is int` **work** in comptime expressions.
- `$for param in method.params` **works** and exposes `param.name` and a numeric `param.typ`.

Observed numeric type codes (`comptime_args/main.v`):

| V type | code |
|---|---|
| voidptr | 2 |
| i8 | 5 |
| i16 | 6 |
| int | 8 |
| i64 | 9 |
| u8 | 11 |
| u16 | 12 |
| u64 | 14 |
| f32 | 16 |
| f64 | 17 |
| bool | 19 |
| string | 21 |

A user struct produced a large generated id (`251668994`), so composite types cannot use a fixed numeric table.

Design consequence: `reflect/` must map primitive codes through a pinned `VTypeCode` enum and use the verified `$if ... is T` expression for composite/Godot types. A CI test re-runs this spike so a compiler upgrade cannot silently change the codes.
