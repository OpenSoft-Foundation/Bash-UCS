#pragma once

/*
 * Canonical user-address-space contract for GNU Bash on UCS.
 *
 * UCS identity-maps the low 4 GiB for the kernel and places user address
 * spaces above it in per-process page tables. Bash is linked as a static
 * non-PIE ELF at 0x0000004000000000 (256 GiB). Its ELF program headers are
 * authoritative for the exact segment layout; these constants describe the
 * high-level region reservations shared by the loader, mmap allocator and
 * initial stack builder.
 */

#define BASH_UCS_ABI_VERSION   1

/* Static Bash text/data ELF load base (256 GiB). */
#define BASH_UCS_IMAGE_BASE    0x0000004000000000ULL

/* User stack: grows down from just below 2^47 canonical boundary. */
#define BASH_UCS_STACK_TOP     0x00007FFFFFFF0000ULL
#define BASH_UCS_STACK_SIZE    (8ULL * 1024 * 1024)

/* Anonymous mmap / brk arena, placed above the image and below the stack. */
#define BASH_UCS_MMAP_BASE     0x0000005000000000ULL
#define BASH_UCS_MMAP_LIMIT    0x00007F0000000000ULL
#define BASH_UCS_BRK_BASE      0x0000004100000000ULL

/* User-visible terminal geometry presented by the UCS tty layer.
 *
 * The UCS kernel implements Linux `ioctl(TIOCGWINSZ)` and returns the active
 * terminal size in characters: the framebuffer text grid when a VBE framebuffer
 * is active (for example 128 columns x 48 rows for 1024x768x32), otherwise the
 * fixed VGA 80x25 text console. Bash queries this at startup via readline's
 * `_rl_get_screen_size`; these constants are the documented fallback when the
 * ioctl is unavailable. */
#define BASH_UCS_TTY_COLS      80
#define BASH_UCS_TTY_ROWS      25
