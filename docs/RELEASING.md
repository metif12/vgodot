# Releasing

## Current status

**No release and no tag exist yet.** `git tag -l` is empty, and the module is not
published to the V package registry. The README marks `v install metif12.vgodot`
as planned, not available. Do not write release notes that imply otherwise.

This document is a procedure, not a record of a completed release.

## Prerequisites

Do not start a release unless all of these are true:

- The locally verified full suite passes: 26/26 with `VJOBS=2`, `-cc clang` and
  the Godot 4.7.2 API dump. See `docs/TESTING.md`.
- The `full-suite` job in `.github/workflows/vgodot-next.yml` is green on GitHub,
  including the regeneration no-op check.
- The headless Godot smoke commands exit 0 with their log markers.
- The `ownership` job is either green or explicitly recorded as advisory; it is
  `continue-on-error: true` and must not block the release.
- Windows/macOS CI legs are still placeholders. Say so; do not claim support.

## Versioning policy for `v.mod`

- Versions follow semver. While pre-alpha, keep them in the `0.0.x` range.
- Three module files exist: root `v.mod` (`0.0.1`), `cmd/vgodot/v.mod`
  (`0.0.1`) and `generator/v.mod` (`0.0.0`). Bump all three in the same commit
  so the repository has a single version.
- Godot target versions are **not** part of the `v.mod` version. They live in
  `build.lock` (`GODOT_TARGETS`, `GODOT_DUMP_VERSION`) and in the `-d godot_4_7`
  build/test flag.
- Proposed, not yet used: a `v<version>` tag (for example `v0.0.1`) matching
  the `v.mod` version. Use annotated tags so the release points at a reviewed
  commit.
- Tagging, pushing and publishing the GitHub release are done by the maintainer,
  not by an automated agent.

## Pre-generated bindings

The generated bindings are **not committed**: `.gitignore` excludes
`extension/_*.v` and both JSON dumps. Only `extension/interface.v` is tracked.
A source checkout alone therefore cannot be built without a Godot 4.7.2 dump.

To produce release assets:

1. Check out the exact release commit and set the toolchain as in
   `docs/TESTING.md`.
2. Dump the API from Godot 4.7.2-stable and run both generators:
   `v run generator/gen_api.vsh` and `v run generator/gen_interface.vsh`.
3. Confirm `git diff --exit-code -- extension/` is clean.
4. Run the full suite; expect 26/26.
5. Create an archive containing `extension/` (including the `_*.v` set and
   `interface.v`), `extension_api.json` and `gdextension_interface.json`.
6. Add a `SHA256SUMS` file for the archive and attach both to the GitHub
   release. Consumers should extract the archive over a checkout of the tag.

Do not publish an archive generated from a different Godot version than
`GODOT_DUMP_VERSION` in `build.lock`.

## Updating `build.lock`

`build.lock` is the reproducibility record. Update it only together with a
documented regeneration, never by hand-editing numbers.

```powershell
# From the repository root, after dumping with Godot 4.7.2-stable:
Get-FileHash -Algorithm SHA256 extension_api.json
Get-FileHash -Algorithm SHA256 gdextension_interface.json
(Get-ChildItem extension/_*.v -File).Count
```

Procedure:

1. Record the full V commit from `v version` in `V_COMMIT`, and its version in
   `V_VERSION`.
2. Record the upstream fork pin in `V_UPSTREAM` when it changes.
3. Copy the two uppercase SHA256 values from the commands above into
   `EXTENSION_API_SHA256` and `GDEXTENSION_INTERFACE_SHA256`.
4. Set `GODOT_DUMP_VERSION` to the exact `godot --version` string used for the
   dumps; set `GODOT_TARGETS` to the supported minor versions.
5. Set `GENERATED_FILE_COUNT` to the measured `_*.v` count. Note that the file
   currently records `1079` while the local working tree has `1077`; reconcile
   this before treating the lock as authoritative.
6. Commit `build.lock` in the same commit as any generator or Godot-version
   change, then confirm the CI regeneration no-op check is still green.

## Release notes checklist

Include only verified facts:

- Phase/status line and the explicit "pre-alpha, not production-ready" warning.
- Test result: `26 passed / 26 total`, with the toolchain (V `fda4e4b`, clang,
  Godot 4.7.2 dump) and a link to `docs/TESTING.md`.
- Supported Godot targets from `build.lock` and the pinned dump version.
- Links to the archive and `SHA256SUMS`.
- Known limitations: signals/property Inspector fidelity pending; Windows and
  macOS CI are placeholders; no `-ownership` guarantee; no registry install.
- A short list of what changed since the previous tag. There is no previous tag
  yet, so the first release should say so.
