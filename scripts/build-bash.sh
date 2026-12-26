#!/bin/sh
# Configure and build GNU Bash 5.2 as a static ELF above 4 GiB for UCS.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BUILD=${BUILD:-"$ROOT/build"}
PREFIX="$BUILD/musl"
SRC="$BUILD/src/bash-5.2"
TARBALL="$ROOT/cache/bash-5.2.tar.gz"
OUT="$BUILD/bash"
BASH_BASE=0x4000000000

if [ ! -f "$TARBALL" ]; then
    "$ROOT/scripts/fetch-sources.sh"
fi
if [ ! -x "$PREFIX/bin/musl-gcc" ]; then
    "$ROOT/scripts/build-musl.sh"
fi
if [ -x "$OUT" ] && [ "$OUT" -nt "$ROOT/scripts/build-bash.sh" ]; then
    exit 0
fi

mkdir -p "$BUILD/src"
if [ ! -d "$SRC" ]; then
    tar -xzf "$TARBALL" -C "$BUILD/src"
fi

# Apply port patches, if any. Patches are kept in the port repository so the
# upstream tarball stays pristine and reproducible.
if [ -d "$ROOT/patches" ]; then
    for p in "$ROOT"/patches/*.patch; do
        [ -f "$p" ] || continue
        if ! grep -q "bash-ucs-patch:$(basename "$p")" "$SRC/.bash-ucs-patches" 2>/dev/null; then
            echo "bash-ucs: applying $(basename "$p")"
            patch -d "$SRC" -p1 < "$p"
            echo "bash-ucs-patch:$(basename "$p")" >> "$SRC/.bash-ucs-patches"
        fi
    done
fi

rm -f config.status Makefile

# Detect host architecture; cross-compile bash for x86_64 when needed.
HOST_ARCH=$(uname -m)
if [ "$HOST_ARCH" != "x86_64" ]; then
    BUILD_TRIPLET="${HOST_ARCH}-linux-gnu"
    CROSS_ARGS="--build=$BUILD_TRIPLET --host=x86_64-pc-linux-musl"
else
    CROSS_ARGS="--host=x86_64-pc-linux-musl"
fi

export CC="$PREFIX/bin/musl-gcc"
export CC_FOR_BUILD="${CC_FOR_BUILD:-gcc}"
# Target baseline x86-64 so the payload runs on older CPUs and QEMU's
# default qemu64 model (some distro GCC builds default to x86-64-v3).
export CFLAGS="-std=gnu17 -O2 -march=x86-64 -mtune=generic -fPIC -Wno-implicit-function-declaration"
export CFLAGS_FOR_BUILD="-std=gnu17 -O2 -g"
export LDFLAGS="-static -no-pie"
export LDFLAGS_FOR_BUILD=""

(
    cd "$SRC"
    ./configure \
        $CROSS_ARGS \
        --prefix=/ \
        --without-bash-malloc \
        --disable-nls \
        --enable-static-link \
        --disable-job-control \
        --disable-progcomp \
        --disable-net-redirections \
        --disable-process-substitution
    make clean
    make -j"${JOBS:-$(nproc 2>/dev/null || echo 2)}" \
        LDFLAGS="-nostartfiles -static -no-pie -rdynamic -L./lib/termcap -Wl,--no-relax -Wl,--build-id=none -Wl,-Ttext-segment=0x4000000000 -Wl,--defsym=_DYNAMIC=0x4000000000 $PREFIX/lib/crt1.o" \
        bash
)

cp "$SRC/bash" "$OUT.tmp"
mv "$OUT.tmp" "$OUT"

# Fail loudly if the linker ever puts the image back into the low kernel
# identity-mapped region.
LOAD0=$(readelf -lW "$OUT" | awk '/ LOAD / {print $3; exit}')
if [ -z "$LOAD0" ]; then
    echo "bash-ucs: could not locate ELF LOAD segment" >&2
    exit 1
fi
case "$LOAD0" in
    0x0000004000*) ;;
    *)
        echo "bash-ucs: unexpected LOAD address $LOAD0 (expected 0x4000000000)" >&2
        exit 1
        ;;
esac

echo "bash-ucs: built $OUT (LOAD $LOAD0)"