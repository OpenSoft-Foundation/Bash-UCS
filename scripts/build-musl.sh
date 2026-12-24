#!/bin/sh
# Build a static x86_64 musl toolchain for linking the UCS Bash payload.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BUILD=${BUILD:-"$ROOT/build"}
PREFIX="$BUILD/musl"
SRC="$BUILD/src/musl-1.2.3"
TARBALL="$ROOT/cache/musl-1.2.3.tar.gz"

if [ ! -f "$TARBALL" ]; then
    "$ROOT/scripts/fetch-sources.sh"
fi

if [ -x "$PREFIX/bin/musl-gcc" ] && [ -f "$PREFIX/lib/libc.a" ]; then
    exit 0
fi

mkdir -p "$BUILD/src"
rm -rf "$SRC"
tar -xzf "$TARBALL" -C "$BUILD/src"

(
    cd "$SRC"
    ./configure --prefix="$PREFIX" --disable-shared
    make -j"${JOBS:-$(nproc 2>/dev/null || echo 2)}"
    make install
)

echo "bash-ucs: musl toolchain installed at $PREFIX"
