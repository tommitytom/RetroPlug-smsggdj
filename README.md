# RetroPlug smsggdj pack

RetroPlug's pack for [smsggdj](https://github.com/little-scale/smsggdj), little-scale's music tracker for the Sega
Master System and Game Gear: its songs and battery in RetroPlug's Songs menu (a live load writes the working song into
the running cart), DAW transport sync over the controller port (the `sms-sync` role, node `rp.smsggdj.sync`), and the
ROM rule RetroPlug matches an smsggdj ROM by, so it offers this pack when one is opened. It is a downloadable pack of
[RetroPlug](https://github.com/tommitytom/RetroPlug), TypeScript only, and needs the Mesen pack for the consoles.

> RetroPlug's pack support (the pack index, Mesen as a pack, this pack) is in RetroPlug's development branch and not
> in a RetroPlug release yet.

## Install

`retroplug-cli pack install smsggdj` installs it with Mesen; in RetroPlug, opening an smsggdj ROM offers it (the
system menu's Suggested Pack row). This pack carries no ROM: download smsggdj from
[its releases page](https://github.com/little-scale/smsggdj/releases).

## Licence

MIT (`LICENSE`). The ROM fixtures in `test/roms` are smsggdj's, under its own MIT licence: `test/roms/LICENSE-smsggdj`.

## Test ROMs

`test/roms/smsggdj_v0_45.sms` and `.gg` are smsggdj v0.45's builds, and `.sav` a battery holding songs, authored in
RetroPlug; all three are byte-identical to RetroPlug's `resources/roms/` copies and RetroPlug-mesen's `test/roms/`.

## How it builds

`tools/fetch-sdk.sh .retroplug-sdk` fetches the RetroPlug pack SDK `sdk.json` pins (`gh` signed in; or
`RETROPLUG_SDK_ARCHIVE=<archive>` for a local one), then `tools/ci.sh .retroplug-sdk build-ci` does what CI does: the
typecheck of `ts/` and of the tests, the pack, the CLI tests and the goldens on the Mesen release `mesen.json` pins
(`tools/fetch-mesen.sh`; `RETROPLUG_MESEN_PACK=<folder>` tests on another Mesen), and
`build-ci/packs/smsggdj-<version>.rppack`. It needs CMake 3.27+, Ninja, Node 22, curl and a C and C++ compiler (the
SDK's CMake config wants one, though the pack compiles nothing; on Windows run it from the MSVC environment).

## The pins

- `sdk.json`: `{ repo, commit }`, a RetroPlug commit whose `build.yml` run is green; its SDK artifacts last 90 days.
- `mesen.json`: `{ repo, version, sha256: { <platform>: <hex> } }`, a Mesen release and the SHA-256 of each platform's
  archive (the pack index's values). A pack loads only at exactly RetroPlug's API level, so an SDK past the pinned
  Mesen's level waits for a Mesen release at the new level.

retroplug-packs' `packs-ci` builds this repo (its default branch, or the ref a dispatch's `source_refs` names) against
a chosen RetroPlug commit's SDK and the Mesen it builds in the same run.

## The tests

`test/cli` holds the CLI tests, `test/parity` the goldens: `sync-sms` (every lane's hash, the SRAM and the work RAM of
each sync case, in `baseline/`) and `render-baseline` (four renders' WAV hashes, in `golden/`). They import only the
SDK (`retroplug-cli`, `pack:smsggdj/*`) and their flat siblings, and run from this repo's root with the ROMs named by
`-- --roms test/roms`:

    retroplug-cli --pack <mesen folder> --pack <built pack folder> test test/cli --fail-on-skip -- --roms test/roms
    RETROPLUG_DETERMINISTIC=1 retroplug-cli --pack <mesen folder> --pack <built pack folder> \
        test test/parity --fail-on-skip -- --roms test/roms

The goldens are one target's bytes (`linux-x64-gnu13`): elsewhere a case must agree with itself, and with
`RP_PARITY_REQUIRE_TARGET=1` and `RP_RENDER_GOLDEN_REQUIRE_TARGET=1` (the linux-x64 CI leg) every case must match on
target. A mismatch is a real change to the audio, never noise; an intentional one re-records on the target with
`RP_PARITY_UPDATE=1` or `RP_RENDER_GOLDEN_UPDATE=1`.

## Cutting a release

Bump `version` in `pack.json` and `package.json`, merge to `main`, tag `v<version>` on `main` and push the tag. Every
leg checks the tag against `pack.json`; the `release` job publishes the linux-x64 leg's
`smsggdj-<version>.rppack` (one archive serves every platform) with the licence, API level, SDK commit, Mesen version
and SHA-256 in the notes. Then a pull request to
[the pack index](https://github.com/tommitytom/retroplug-packs) adds the version (`node tools/fields.mjs <archive>`,
run in the index repo, prints its fields).

## The symbols

`ts/runtime/symbols.generated.ts` holds the work-RAM offsets of each smsggdj version, written by `tools/gen-symbols.mjs`
from a wla-dx symbol file (its header says how to make one). A local build is not byte-identical to the released ROM,
so a new version's offsets are certified on the released ROM by `test/cli/sms-layout.test.ts`.

## Where it came from

RetroPlug's `packages/smsggdj`, moved here at RetroPlug commit `9d1ac66579fc3f505e6233cc302828c72f45a9cb`; its history
before that is RetroPlug's.
