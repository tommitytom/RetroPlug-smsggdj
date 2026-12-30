#!/usr/bin/env bash
# Builds and tests smsggdj's RetroPlug pack on its own against a RetroPlug pack SDK (tools/fetch-sdk.sh): the
# typecheck of ts/ and of the tests (test/cli, test/parity) against the SDK's declarations, the pack (its TS parts),
# checks on what it carries, then the CLI tests (test/cli) and the exact goldens (test/parity, deterministic) on the
# SDK's retroplug-cli with the Mesen release mesen.json pins and the built pack on its pack path, on the ROMs in
# test/roms, and last the .rppack. The repo's CI runs it on every pack platform against the SDK sdk.json pins and
# mesen.json's Mesen, and retroplug-packs' packs-ci against a chosen RetroPlug commit's SDK and the Mesen pack the same
# run builds (handed over through RETROPLUG_MESEN_PACK).
#
#   tools/ci.sh <sdk dir> <build dir>
#
# RETROPLUG_MESEN_PACK, when set, names a Mesen version folder to test on instead of fetching mesen.json's
# (tools/fetch-mesen.sh). The goldens in test/parity are exact bytes on linux-x64-gnu13 only: RP_PARITY_REQUIRE_TARGET=1
# and RP_RENDER_GOLDEN_REQUIRE_TARGET=1 (the repo's linux-x64 leg) fail a case off that target rather than let it hold
# only its self-agreement. Needs CMake 3.27+, Ninja, a C and C++ compiler (the MSVC environment on Windows), Node and
# curl. Fails on the first check that does not hold, naming it.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sdk="$(cd "${1:?usage: tools/ci.sh <sdk dir> <build dir>}" && pwd)"
mkdir -p "${2:?usage: tools/ci.sh <sdk dir> <build dir>}"
build="$(cd "$2" && pwd)"
roms="$here/test/roms"  # checked here; the tests are handed it relative to the repo (below)
# json <file> <member>: one member of a JSON file.
json() {
	node -e 'console.log(require(require("path").resolve(process.argv[1]))[process.argv[2]])' "$1" "$2"
}
fail() {
	echo "ci: FAILED: $*" >&2
	exit 1
}

[ -f "$sdk/retroplug-sdk.json" ] || { echo "ci: $sdk is not a RetroPlug SDK (no retroplug-sdk.json)" >&2; exit 2; }
platform="$(json "$sdk/retroplug-sdk.json" platform)"
echo "ci: RetroPlug SDK $platform at $(json "$sdk/retroplug-sdk.json" commit)"
id="$(json "$here/pack.json" id)"
version="$(json "$here/pack.json" version)"
for name in smsggdj_v0_45.sms smsggdj_v0_45.gg smsggdj_v0_45.sav LICENSE-smsggdj; do
	[ -s "$roms/$name" ] || fail "test/roms/$name is missing"
done

# The typecheck: the SDK's tsconfig extended over ts/ as the parts are bundled, then over the tests with ES2022
# modules (they await at top level) and the pack: modules declared, written into the build folder so nothing of it is
# tracked, and run with the TypeScript the SDK installed. Written by node, which gets the paths in the platform's own
# form (Git bash's /d/a/... is not one on Windows) and escapes them for JSON.
if [ ! -f "$sdk/node_modules/typescript/bin/tsc" ]; then
	echo "ci: $sdk has no TypeScript (run tools/fetch-sdk.sh)" >&2
	exit 2
fi
node -e 'const [b, s, h] = process.argv.slice(1), p = require("path"), fs = require("fs");
const base = p.join(s, "types/tsconfig.json");
fs.writeFileSync(p.join(b, "tsconfig.json"), JSON.stringify({ extends: base, include: [p.join(h, "ts")] }, null, 2));
fs.writeFileSync(p.join(b, "tsconfig.test.json"), JSON.stringify({ extends: base,
  compilerOptions: { module: "ES2022", target: "ES2022" },
  include: [p.join(h, "test/cli"), p.join(h, "test/parity"), p.join(h, "types")] }, null, 2));' "$build" "$sdk" "$here"
node "$sdk/node_modules/typescript/bin/tsc" -p "$build/tsconfig.json" || fail "the typecheck of ts/"
node "$sdk/node_modules/typescript/bin/tsc" -p "$build/tsconfig.test.json" || fail "the typecheck of the tests"
echo "ci: typecheck passed (ts/, test/cli, test/parity)"

args=(-S "$here" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release "-DRetroPlugSDK_DIR=$sdk/cmake")
if [ "$platform" = macos-universal ]; then args+=("-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64"); fi
cmake "${args[@]}" || fail "the configure"
jobs="${NUMBER_OF_PROCESSORS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || sysctl -n hw.ncpu)}"
cmake --build "$build" --target "retroplug-$id-pack" -j "$jobs" || fail "the pack's build"

pack="$build/packs/$id/$version"
node -e '
const h = Object.keys(require(process.argv[1]).parts).sort().join(",");
if (h !== "app,protocol,ui") { console.error("parts are " + h); process.exit(1); }' "$pack/pack.json" ||
	fail "pack.json's parts are not app, protocol and ui"
cmp -s "$here/LICENSE" "$pack/LICENSE" || fail "the pack's LICENSE was not staged"
echo "ci: the parts and the LICENSE are staged"

mesen="${RETROPLUG_MESEN_PACK:-}"
if [ -z "$mesen" ]; then
	"$here/tools/fetch-mesen.sh" "$build/mesen" "$platform"
	mesen="$build/mesen/$(json "$here/mesen.json" version)"
fi
mesen="$(cd "$mesen" && pwd)"
echo "ci: Mesen $(json "$mesen/pack.json" version) from $mesen"

exe=""
if [ "$platform" = windows-x64 ]; then exe=".exe"; fi
# The CLI runs from the repo's root (a test reads pack.json and its records there) with Mesen and the built version
# folder as its packs and nothing of the user's: no packs beside the CLI, an empty installed-packs root, no settings.
home="$build/cli-home"
rm -rf "$home"
mkdir -p "$home"
cd "$here"
clirun() {
	RETROPLUG_NO_BUNDLED_PACKS=1 RETROPLUG_PACKS_DIR="$home/packs" RETROPLUG_PACKS_CACHE_DIR="$home/packs-cache" \
		RETROPLUG_USER_CONFIG_DIR="$home/config" "$sdk/bin/retroplug-cli$exe" --pack "$mesen" --pack "$pack" "$@"
}
list="$(clirun pack list --json)" || fail "pack list"
for want in mesen "$id"; do
	echo "$list" | tr -d ' \n' | grep -Eq "\"id\":\"$want\"[^}]*\"status\":\"loaded\"" ||
		fail "pack list does not show $want as loaded: $list"
done
# The ROMs by the repo-relative path, as Mesen's tests name theirs: the tests read it through the CLI's own file calls,
# and a relative path is one the CLI reads on every platform (Git bash's /d/a/... is not a Windows path).
clirun test test/cli --out "$build/cli-test" --fail-on-skip -- --roms test/roms || fail "the CLI tests"
# The goldens hash exact output, so their cores power on in a fixed state: the CLI hands every file its parent's
# environment, so the variable is set for this whole invocation.
RETROPLUG_DETERMINISTIC=1 clirun test test/parity --out "$build/parity-test" --fail-on-skip -- --roms test/roms ||
	fail "the goldens (test/parity)"

# Last, so the archive holds what was tested.
cmake "-DDIR=$pack" "-DOUT=$build/packs/$id-$version.rppack" -P "$sdk/cmake/pack-archive.cmake" || fail "the archive"
entries="$(cmake -E tar tf "$build/packs/$id-$version.rppack")"
for entry in pack.json LICENSE js/app.js js/protocol.js js/ui.js; do
	echo "$entries" | grep -Fxq "$entry" || fail "the archive does not list $entry"
done
echo "ci: passed ($platform)"
