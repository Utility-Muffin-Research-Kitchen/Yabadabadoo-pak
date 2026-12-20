#!/bin/sh
# make-leaf-payload.sh PACKAGE OUT: lay a built Yabadabadoo.pak out the way
# Leaf 1.0 ships it, relative to .system/leaf/platforms/<board>/. The 32-bit
# libraries and the Mali driver stay behind: xylem has its own.
set -eu

PACKAGE=$1
OUT=$2
EMU="$OUT/emulators/yabadabadoo"

for f in bin/retroarch cores/yabadabadoo_libretro.so info/yabadabadoo_libretro.info \
    scripts/retroarch.sh defaults/pulse-client.conf BUILD-INFO.json \
    licenses/RetroArch-COPYING.txt licenses/Yabadabadoo-COPYING.txt \
    licenses/Yabadabadoo-THIRD-PARTY-NOTICES.txt; do
    [ -f "$PACKAGE/$f" ] || { echo "make-leaf-payload: no $f in $PACKAGE" >&2; exit 1; }
done

rm -rf "$OUT"
mkdir -p "$OUT/cores" "$OUT/info" "$EMU/bin" "$EMU/defaults" "$EMU/licenses"
cp "$PACKAGE/cores/yabadabadoo_libretro.so" "$OUT/cores/"
cp "$PACKAGE/info/yabadabadoo_libretro.info" "$OUT/info/"
cp "$PACKAGE/bin/retroarch" "$EMU/bin/retroarch"
cp "$PACKAGE/scripts/retroarch.sh" "$EMU/retroarch.sh"
cp "$PACKAGE/defaults/pulse-client.conf" "$EMU/defaults/"
cp "$PACKAGE/licenses/RetroArch-COPYING.txt" "$PACKAGE/licenses/Yabadabadoo-COPYING.txt" \
    "$PACKAGE/licenses/Yabadabadoo-THIRD-PARTY-NOTICES.txt" "$EMU/licenses/"
chmod 755 "$OUT/cores/yabadabadoo_libretro.so" "$EMU/bin/retroarch" "$EMU/retroarch.sh"
# The same record as the pak's, without the Mali driver this doesn't carry
python3 -I - "$PACKAGE/BUILD-INFO.json" "$EMU/BUILD-INFO.json" <<'PY'
import json, sys
record = json.load(open(sys.argv[1]))
record.pop("mali", None)
open(sys.argv[2], "w").write(json.dumps(record, indent=2) + "\n")
PY
echo "Leaf payload ready: $OUT"
