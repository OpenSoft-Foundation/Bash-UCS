#!/bin/sh
# Fetch the exact upstream tarballs used by the UCS Bash port.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
CACHE="$ROOT/cache"
mkdir -p "$CACHE"

fetch() {
    name=$1
    url=$2
    want=$3
    out="$CACHE/$name"

    if [ -f "$out" ] && [ "$(sha256sum "$out" | cut -d' ' -f1)" = "$want" ]; then
        echo "bash-ucs: cached $name"
        return
    fi

    echo "bash-ucs: downloading $name"
    if command -v curl >/dev/null 2>&1; then
        curl -fL --retry 3 -o "$out.tmp" "$url"
    elif command -v wget >/dev/null 2>&1; then
        wget -O "$out.tmp" "$url"
    else
        echo "bash-ucs: curl or wget is required" >&2
        exit 1
    fi

    got=$(sha256sum "$out.tmp" | cut -d' ' -f1)
    if [ "$got" != "$want" ]; then
        rm -f "$out.tmp"
        echo "bash-ucs: checksum mismatch for $name" >&2
        echo "  expected $want" >&2
        echo "  got      $got" >&2
        exit 1
    fi
    mv "$out.tmp" "$out"
}

fetch bash-5.2.tar.gz \
    https://ftp.gnu.org/gnu/bash/bash-5.2.tar.gz \
    a139c166df7ff4471c5e0733051642ee5556c1cc8a4a78f145583c5c81ab32fb

fetch musl-1.2.3.tar.gz \
    https://deb.debian.org/debian/pool/main/m/musl/musl_1.2.3.orig.tar.gz \
    7d5b0b6062521e4627e099e4c9dc8248d32a30285e959b7eecaa780cf8cfd4a4
