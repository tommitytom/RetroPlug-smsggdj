# Agent guide: smsggdj's RetroPlug pack

Rules only. How packs load, the hosts and the test tiers are RetroPlug's docs
(https://github.com/tommitytom/RetroPlug, `spec/`); this repo builds on its own against RetroPlug's pack SDK (README,
How it builds), and retroplug-packs' `packs-ci` builds it too, at its default branch (or a `source_refs` ref) against a
chosen RetroPlug commit's SDK.

## Workflow

- **Don't push or open PRs without an explicit ask**, and commits carry no `Co-Authored-By` trailer and no attribution.
- **`sdk.json` pins the RetroPlug commit whose CI built the SDK this repo builds against**: bump it deliberately, only
  to a commit with a green `build.yml` run (its artifacts last 90 days; an expired pin is re-run there or bumped).
  **`mesen.json` pins the Mesen release the tests run on**, with the index's four SHA-256s; bump both together.
- **`tools/ci.sh` is what CI runs**; run it before pushing.
- **A published version never changes and `pack.json`'s `source` never changes**: a fix is a new version, released
  from a `v<version>` tag and added to the pack index.
- **Comments never say "step N" or "Task N"**, wrap at 120 columns, and never use the em dash character. No Python.

## The pack

- **TypeScript only**: the app, ui and protocol parts import only RetroPlug's contract modules (`retroplug.requires`:
  core, tracker, ui) and zod; its node types are `rp.smsggdj.*`.
- **`pack.json`'s cart rule is held to `isSmsggdjRom` by `test/cli/rom-rules.test.ts`**: change them together.
- **`ts/runtime/symbols.generated.ts` is `tools/gen-symbols.mjs`'s**: never hand-edit an offset; a new smsggdj version's
  are certified on its released ROM (`test/cli/sms-layout.test.ts`).

## The tests

- **`test/cli` and `test/parity` are flat and hold their helpers beside the tests**: `retroplug-cli test` strips only
  the folder's own files, so a relative import is `./name.js` and a helper never lives in a subfolder.
- **A test imports only the SDK** (`retroplug-cli`, `pack:smsggdj/*`) and its flat siblings: no `@retroplug/*`, no path
  into RetroPlug's tree. `tools/ci.sh` typechecks both folders against the SDK.
- **ROMs come from `-- --roms <dir>`** (`test/roms` in `tools/ci.sh`); a missing one throws, it never skips. A battery
  cart is booted from a copy in `configDir()`, and every system a case builds is removed once its state is read.
- **A skip fails CI** (`--fail-on-skip`), and no skip is allowed.
- **A golden mismatch is a real change to the audio, never noise.** `test/parity` runs as its own invocation with
  `RETROPLUG_DETERMINISTIC=1` (the CLI hands every file its parent's environment). The goldens are `linux-x64-gnu13`'s
  bytes: under `RP_PARITY_REQUIRE_TARGET=1` and `RP_RENDER_GOLDEN_REQUIRE_TARGET=1` (the linux-x64 leg here, and
  retroplug-packs' `packs-ci`) every case must match on target; elsewhere a case must agree with itself. A change of
  this repo's own that moves a golden re-records it on the target in the same commit.
- **The goldens ride RetroPlug's CLI and Mesen.** A RetroPlug or Mesen change that moves them is re-recorded on a branch
  here against the SDK (and the Mesen) built from that change; retroplug-packs' `packs-ci`, dispatched against that
  RetroPlug commit with `source_refs` naming the branch (`smsggdj=<branch>`), proves the new goldens; once RetroPlug's
  run is green and a Mesen release carries any Mesen change, the branch bumps `sdk.json` (and `mesen.json`) and merges
  to `main`. `main` never holds a golden no green run has proved.
