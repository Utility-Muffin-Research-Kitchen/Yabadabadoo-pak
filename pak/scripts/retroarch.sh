#!/bin/sh
# Yabadabadoo's RetroArch frontend for Leaf on MLP1.
#
# This is the `frontend.path` of the `yabadabadoo` core in pak.json. Leaf's
# daemon starts the pak's RetroArch exactly like its own, so this is a wrapper
# and nothing more:
#
#     retroarch.sh -L <core> --config <cfg> [-e <slot>] <rom>
#
# The config file, the arguments and the environment are all Leaf's, and every
# argument is handed to RetroArch untouched. RetroArch's output goes where Leaf
# sends it.
#
# Yabadabadoo's SH-2 recompiler only exists for 32-bit ARM, so the core runs in
# a 32-bit RetroArch. Stock LoongOS has no 32-bit userland, so the dynamic
# loader and every library RetroArch and the core load (with g13p0 Mali) ship
# in runtime/lib. Leaf on xylem ships a 32-bit runtime in /usr/lib32 (with
# g29p1 Mali and PulseAudio at /run/pulse/native) and a matching kernel Mali
# driver, so on xylem the wrapper hands off to /lib/ld-linux-armhf.so.3 without
# mixing in runtime/lib; on stock LoongOS it falls back to runtime/lib.
set -u

# The pak has this script in scripts/. Leaf 1.0 ships the same files built in,
# as emulators/yabadabadoo/, with this script beside bin/ and defaults/.
PAK="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
[ -d "$PAK/defaults" ] || PAK="$(dirname -- "$PAK")"
LOADER="$PAK/runtime/lib/ld-linux-armhf.so.3"
RETROARCH="$PAK/bin/retroarch"
OS_ROOT="${YABADABADOO_OS_ROOT:-}"
SYS_LOADER="$OS_ROOT/lib/ld-linux-armhf.so.3"
SYS_MALI="$OS_ROOT/usr/lib32/libmali.so.1"
SYS_EGL="$OS_ROOT/usr/lib32/libEGL.so.1"

# --- one-time move of 0.2 settings -------------------------------------------
# 0.2 ran its own RetroArch with its own state under
# $USERDATA_PATH/Yabadabadoo/. Leaf keeps core options, core overrides and
# remaps for every core under its RetroArch state directory, so the ones 0.2
# wrote are copied there once: files that are already there are never
# replaced, the originals stay where they are, and a marker beside them stops
# the copy from running again (a deleted override must stay deleted).
# Saves and states need no move; they were already in Saves/Yabadabadoo and
# States/Yabadabadoo. A failure here never stops a launch.
migrate_core_config() {
    platform="${PLATFORM:-mlp1}"
    userdata="${USERDATA_PATH:-}"
    internal="${UMRK_INTERNAL_DATA_PATH:-}"
    if [ -n "${SDCARD_PATH:-}" ]; then
        [ -n "$userdata" ] || userdata="$SDCARD_PATH/.userdata/$platform"
        [ -n "$internal" ] || internal="$SDCARD_PATH/.umrk/$platform"
    fi
    [ -n "$userdata" ] && [ -n "$internal" ] || return 0

    old_state="$userdata/Yabadabadoo"
    old="$old_state/config/Yabadabadoo"
    new="$internal/retroarch/config/Yabadabadoo"
    marker="$old_state/.config-moved-to-leaf"
    [ -d "$old" ] && [ ! -e "$marker" ] || return 0

    copied=0
    failed=0
    files="$(find "$old" -type f 2>/dev/null)"
    while IFS= read -r src; do
        [ -n "$src" ] || continue
        dest="$new/${src#"$old"/}"
        [ -e "$dest" ] && continue
        if mkdir -p "$(dirname -- "$dest")" &&
           cp "$src" "$dest.moving" && mv "$dest.moving" "$dest"; then
            copied=$((copied + 1))
        else
            rm -f "$dest.moving"
            failed=1
        fi
    done <<EOF
$files
EOF
    if [ "$failed" -eq 0 ]; then
        : >"$marker" 2>/dev/null
    fi
    if [ "$copied" -gt 0 ]; then
        echo "yabadabadoo: moved $copied core option, override and remap file(s) from 0.2 to $new" >&2
    fi
    return 0
}
migrate_core_config

# --- the 32-bit side of the environment --------------------------------------
# Leaf's library path and preloads are 64-bit and cannot be loaded here; the
# chosen 32-bit loader resolves its own libraries below.
unset LD_LIBRARY_PATH LD_PRELOAD YABADABADOO_OS_ROOT
# Weston owns the panel transform on MLP1, so RetroArch is a plain fullscreen
# Wayland client of the vendor EGL/GLES libraries.
export SDL_VIDEODRIVER=wayland
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    if [ -d "$OS_ROOT/run/xylem/xdg" ]; then
        XDG_RUNTIME_DIR="$OS_ROOT/run/xylem/xdg"
    elif [ -d "$OS_ROOT/run/gg/xdg" ]; then
        XDG_RUNTIME_DIR="$OS_ROOT/run/gg/xdg"
    else
        XDG_RUNTIME_DIR=/run
    fi
fi
export XDG_RUNTIME_DIR
export SDL_VIDEO_EGL_DRIVER=libEGL.so.1
export SDL_VIDEO_GL_DRIVER=libGLESv2.so.2
# Jawaka's controller roster contract: SDL reads the frozen device list. Leaf
# sets this itself; the default only matters for a launch outside Leaf.
export SDL_JOYSTICK_DISABLE_UDEV="${SDL_JOYSTICK_DISABLE_UDEV:-1}"
# The 32-bit libpulse talks to Leaf's PulseAudio server and never starts one.
if [ -z "${PULSE_SERVER:-}" ]; then
    if [ -S "$OS_ROOT/run/pulse/native" ]; then
        PULSE_SERVER="unix:$OS_ROOT/run/pulse/native"
    else
        PULSE_SERVER="unix:/tmp/pulse-socket"
    fi
fi
export PULSE_SERVER
export PULSE_CLIENTCONFIG="$PAK/defaults/pulse-client.conf"

if [ -x "$SYS_LOADER" ] && [ -e "$SYS_MALI" ] && [ -e "$SYS_EGL" ]; then
    if [ ! -f "$RETROARCH" ]; then
        echo "yabadabadoo: RetroArch is missing from $PAK; install it again" >&2
        exit 127
    fi
    # Never pass runtime/lib here: xylem's loader already trusts /usr/lib32, and
    # --library-path would override libEGL.so.1's RUNPATH and load the g13p0 hook.
    exec "$SYS_LOADER" --argv0 retroarch "$RETROARCH" "$@"
fi

if [ ! -x "$LOADER" ] || [ ! -f "$RETROARCH" ]; then
    echo "yabadabadoo: the 32-bit loader or RetroArch is missing from $PAK; install it again" >&2
    exit 127
fi

exec "$LOADER" --library-path "$PAK/runtime/lib" --argv0 retroarch "$RETROARCH" "$@"
