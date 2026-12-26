#!/bin/sh
# Build a static x86_64 musl toolchain for linking the UCS Bash payload.
# Cross-compiles musl for x86_64 targets when the host is not x86_64.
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

# Cross-compile musl for x86_64 target when host is not x86_64.
HOST_ARCH=$(uname -m)
if [ "$HOST_ARCH" != "x86_64" ]; then
    CROSS_COMPILE="x86_64-linux-gnu-"
else
    CROSS_COMPILE=""
fi

mkdir -p "$BUILD/src"
rm -rf "$SRC"
tar -xzf "$TARBALL" -C "$BUILD/src"

(
    cd "$SRC"
    export CC="${CROSS_COMPILE}gcc"
    # Baseline x86-64 so the payload runs on older CPUs and qemu64.
    export CFLAGS="-std=gnu17 -O2 -march=x86-64 -mtune=generic -Wno-implicit-function-declaration -fPIC"
    export LDFLAGS="-static -nostartfiles -rdynamic"
    ./configure --prefix="$PREFIX" --disable-shared
    make -j"${JOBS:-$(nproc 2>/dev/null || echo 2)}"
    make install
)

echo "bash-ucs: musl toolchain installed at $PREFIX"