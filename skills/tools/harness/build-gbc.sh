#!/bin/bash
# Builds the headless GB / GBC harness (skills/tools/gbc-harness.c).
#   skills/tools/harness/build-gbc.sh OUT [MGBA_BUILD_DIR]
# Needs the app repo (GBADUO_APP_DIR, default ../gbaduo next to this repo). The harness's mGBA needs the GB core,
# which the build/wide-test library leaves out, so this builds its own into MGBA_BUILD_DIR (default OUT.mgba).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../.." && pwd)"
APP="${GBADUO_APP_DIR:-$REPO/../gbaduo}"
OUT="${1:?usage: build-gbc.sh OUT [MGBA_BUILD_DIR]}"
BUILD="${2:-$OUT.mgba}"
if [ ! -f "$BUILD/libmgba.a" ]; then
  cmake -S "$APP/engine/mgba" -B "$BUILD" -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DCMAKE_BUILD_TYPE=Release \
    -DM_CORE_GB=ON -DM_CORE_GBA=ON -DBUILD_SHARED=OFF -DBUILD_STATIC=ON -DDISABLE_FRONTENDS=ON -DDISABLE_DEPS=ON \
    -DSKIP_INSTALL_ALL=ON -DBUILD_GL=OFF -DBUILD_GLES2=OFF -DBUILD_GLES3=OFF -DUSE_DEBUGGERS=OFF -DUSE_GDB_STUB=OFF \
    -DUSE_EDITLINE=OFF -DUSE_FFMPEG=OFF -DUSE_DISCORD_RPC=OFF -DUSE_LZMA=OFF -DUSE_LUA=OFF -DUSE_ELF=OFF \
    -DUSE_SQLITE3=OFF -DUSE_LIBZIP=OFF -DUSE_MINIZIP=OFF -DUSE_PNG=OFF -DUSE_ZLIB=OFF > /dev/null
  cmake --build "$BUILD" -j8 > /dev/null
fi
# the library's struct layouts depend on its compile flags: build the harness with the same ones
DEFS="$(sed -n 's/^C_DEFINES = //p' "$(find "$BUILD" -name flags.make | head -1)")"
eval clang -O2 "$DEFS" -I'"$APP/engine/mgba/include"' -I'"$BUILD/include"' '"$REPO/skills/tools/gbc-harness.c"' \
  '"$BUILD/libmgba.a"' -framework CoreFoundation -lm -lpthread -o '"$OUT"'
echo "built $OUT"
