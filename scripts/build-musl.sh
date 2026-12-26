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

# Detect host architecture; cross-compile musl for x86_64 when needed.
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
    export CFLAGS="-std=gnu17 -O2 -Wno-implicit-function-declaration -fPIC"
    export LDFLAGS="-static -nostartfiles -rdynamic"
    ./configure \
        --prefix="$PREFIX" \
        --disable-shared \
        --without-bash-malloc \
        --disable-nls \
        --enable-static-link \
        --disable-job-control \
        --disable-progcomp \
        --disable-net-redirections \
        --disable-process-substitution
    make -j"${JOBS:-$(nproc 2>/dev/null || echo 2)}"
)

cp "$SRC/bash" "$OUT.tmp"
mv "$OUT.tmp" "$OUT"

LOAD0=$(readelf -lW "$OUT" | awk '/ LOAD / {print $3; exit}')
case "$LOAD0" in
    0x0000004000*) ;;
    *)
        echo "bash-ucs: unexpected LOAD address $LOAD0 (expected 0x4000000000)" >&2
        exit 1
        ;;
esac

echo "bash-ucs: built $OUT (LOAD $LOAD0)"