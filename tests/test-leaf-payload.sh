#!/bin/sh
# Host test for Leaf 1.0's built-in layout: what make-leaf-payload.sh lays out,
# and that the frontend script finds its files there.
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
    echo "FAIL $*" >&2
    exit 1
}

PAK="$TMP/Yabadabadoo.pak"
cp -R "$REPO_ROOT/pak" "$PAK"
mkdir -p "$PAK/bin" "$PAK/cores" "$PAK/info" "$PAK/licenses/mali" "$PAK/runtime/lib"
for f in bin/retroarch cores/yabadabadoo_libretro.so info/yabadabadoo_libretro.info \
    licenses/RetroArch-COPYING.txt licenses/Yabadabadoo-COPYING.txt \
    licenses/Yabadabadoo-THIRD-PARTY-NOTICES.txt licenses/mali/notice \
    runtime/lib/libmali.so.1; do
    echo "$f" >"$PAK/$f"
done
echo '{"schema": 2, "mali": {"tag": "x"}, "pak_version": "1"}' >"$PAK/BUILD-INFO.json"

# The folder it ends up in on the card
BOARD="$TMP/card/.system/leaf/platforms/rgdsplus"
sh "$REPO_ROOT/scripts/make-leaf-payload.sh" "$PAK" "$BOARD" >/dev/null || fail "the payload was not made"
[ "$(cd "$BOARD" && find . -type f | LC_ALL=C sort)" = "./cores/yabadabadoo_libretro.so
./emulators/yabadabadoo/BUILD-INFO.json
./emulators/yabadabadoo/bin/retroarch
./emulators/yabadabadoo/defaults/pulse-client.conf
./emulators/yabadabadoo/licenses/RetroArch-COPYING.txt
./emulators/yabadabadoo/licenses/Yabadabadoo-COPYING.txt
./emulators/yabadabadoo/licenses/Yabadabadoo-THIRD-PARTY-NOTICES.txt
./emulators/yabadabadoo/retroarch.sh
./info/yabadabadoo_libretro.info" ] || { (cd "$BOARD" && find . -type f) >&2; fail "payload files"; }
! grep -q mali "$BOARD/emulators/yabadabadoo/BUILD-INFO.json" || fail "the build record names a driver that isn't there"
EMU="$BOARD/emulators/yabadabadoo"
[ -x "$EMU/retroarch.sh" ] || fail "retroarch.sh is not executable"

OS="$TMP/xylem-os"
mkdir -p "$OS/lib" "$OS/usr/lib32" "$OS/run/xylem/xdg"
cat >"$OS/lib/ld-linux-armhf.so.3" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" >"$STUB_OUT/args"
env >"$STUB_OUT/env"
EOF
chmod +x "$OS/lib/ld-linux-armhf.so.3"
: >"$OS/usr/lib32/libmali.so.1"
: >"$OS/usr/lib32/libEGL.so.1"

launch() {
    env -i PATH="$PATH" STUB_OUT="$TMP" YABADABADOO_OS_ROOT="$OS" PLATFORM=rgdsplus \
        sh "$EMU/retroarch.sh" -L "$BOARD/cores/yabadabadoo_libretro.so" "Game (Disc 1).chd"
}
launch || fail "launch failed"
[ "$(cat "$TMP/args")" = "--argv0
retroarch
$EMU/bin/retroarch
-L
$BOARD/cores/yabadabadoo_libretro.so
Game (Disc 1).chd" ] || { cat "$TMP/args" >&2; fail "loader arguments"; }
grep -qx "PULSE_CLIENTCONFIG=$EMU/defaults/pulse-client.conf" "$TMP/env" || fail "Pulse client config"
grep -qx "XDG_RUNTIME_DIR=$OS/run/xylem/xdg" "$TMP/env" || fail "XDG_RUNTIME_DIR"

rm "$EMU/bin/retroarch"
set +e
launch 2>/dev/null
[ $? -eq 127 ] || fail "a missing RetroArch should exit 127"
set -e

# A package that lacks something makes no payload
rm "$PAK/cores/yabadabadoo_libretro.so"
! sh "$REPO_ROOT/scripts/make-leaf-payload.sh" "$PAK" "$TMP/none" 2>/dev/null || fail "an incomplete package was accepted"
[ ! -e "$TMP/none" ] || fail "an incomplete package left a payload"

echo "PASS test-leaf-payload"
