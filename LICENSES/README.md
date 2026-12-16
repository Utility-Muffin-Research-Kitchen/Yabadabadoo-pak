# Licences and provenance

| What | Licence | In the pak |
| --- | --- | --- |
| This repository's build and packaging code | MIT | `LICENSES/REPO-LICENSE.txt` here |
| Yabadabadoo `v0.4` (patched) | GPL-2.0-or-later | `licenses/Yabadabadoo-COPYING.txt`, `licenses/Yabadabadoo-THIRD-PARTY-NOTICES.txt` |
| RetroArch `v1.22.2` (patched, including Leaf's MLP1 patches) | GPL-3.0-or-later | `licenses/RetroArch-COPYING.txt` |
| Debian bookworm armhf libraries (glibc, libstdc++, SDL2, PulseAudio client, and their dependencies) | per package, mostly LGPL/MIT/BSD-style | `licenses/debian/<package>.copyright` |
| Rockchip Mali G52 userspace driver (`libmali-bifrost-g52-g13p0-wayland-gbm`) | Arm Mali userspace driver EULA (`libmali.so.1`); GPL-2.0-or-later (`libmali-hook.so.1` and wrappers) | `licenses/mali/libmali-rockchip-debian-copyright` |

`licenses/runtime-manifest.json` lists every file in `runtime/lib`: its size,
SHA-256 and the Debian package it came from, with that package's version,
source package and a `snapshot.debian.org` link to the exact source.
`BUILD-INFO.json` records the upstream commits, the SHA-256 of the built
RetroArch, core and `.info` file, and every patch applied to them, including the
retroarch-builds commit Leaf's RetroArch patches were copied from.

## GPL obligations

Yabadabadoo, RetroArch and the Mali hook/wrappers are modified or built from
source (see `patches/`), so every release publishes the corresponding source
beside the pak: `yabadabadoo-pak-source.tar.gz` from `make dist-source`. It
holds this repository and the patched Yabadabadoo, RetroArch and Mali hook
trees (`mali-hook/`) exactly as they were built.

The Debian libraries are shipped unmodified, at the versions the runtime
manifest names; their source is the matching Debian source package.

## The Mali driver

The Mali driver binary (`libmali.so.1`) is closed-source Arm software,
redistributed under its EULA from `tsukumijima/libmali-rockchip` at the commit
and SHA-256 values pinned in `upstream.lock.json`. Its copyright/EULA notice
(`debian/copyright`) and the GPL-2.0-or-later hook source (`hook/hook.c` and
`include/gbm.h`) are fetched and verified from the same pinned commit;
`libmali-hook.so.1` and the `libEGL`, `libGLES`, `libgbm` and `libwayland-egl`
wrapper libraries are compiled from that source during `make package`, and the
pak must carry `licenses/mali/libmali-rockchip-debian-copyright`:
`make check-package` fails without it.
