# bash-ucs: GNU Bash port repository for UCS

This repository holds the port-side pieces for running **real GNU Bash 5.2**
on **UCS**. It is intentionally independent from the UCS kernel repository:

- `scripts/` builds a static x86_64 **musl** toolchain and GNU Bash 5.2 from
  pinned upstream tarballs to a reproducible high-virtual-address ELF.
- `patches/` holds any Bash changes required by UCS; upstream sources stay
  pristine.
- `include/bash-ucs/abi.h` is the canonical user-address-space and initial
  process contract consumed by both this repo and UCS.
- `tests/` verifies the host-side payload (ELF placement, builtins, pipes,
  forked subshells, interactive line editing).

UCS consumes this repo as an external build dependency, analogous to how it
consumes Moonshine. The kernel implements the Linux x86_64 syscall ABI subset
needed by the resulting static binary and embeds the ELF into the disk image.

## Build

```sh
make fetch        # download pinned upstream tarballs into cache/ (if missing)
make              # build musl toolchain and build/bash
make test         # host-side smoke tests for build/bash
make clean        # remove build/ (the source cache is kept)
```

Requirements: `gcc`, GNU binutils (`ld`, `as`, `objcopy`, `readelf`), `make`,
`patch`, `tar`, `python3`, and (`curl` or `wget`) for the initial fetch.

The output is `build/bash`, a static non-PIE x86_64 ELF linked at
`0x4000000000` so that it lives above the low 4 GiB identity map used by the
UCS kernel. The first LOAD segment offset is checked by the build script.

## Why the non-standard link line?

musl's default `musl-gcc` specs use PIE start files (`Scrt1.o` +
`crtbeginS.o`). With static non-PIE output above 2 GiB those emit PC-relative
references to `_DYNAMIC` and weak `__cxa_finalize` symbols outside the ±2 GiB
range. The build links with musl's non-PIE `crt1.o`, `-nostartfiles`, and a
nearby `_DYNAMIC` symbol instead. Musl does not require GCC's
`crtbegin/crtend` objects, so the result has normal static libc startup while
remaining a plain `ET_EXEC` image at a high address.

## ABI documents

See `docs/ABI.md` for the syscall and filesystem surface UCS implements.
