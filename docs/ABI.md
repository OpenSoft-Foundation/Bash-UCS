# Bash-on-UCS ABI contract

Bash is a static x86_64 musl binary executed at CPL3 by UCS. It uses the
standard Linux x86_64 `syscall` instruction ABI:

- syscall number in `rax`; arguments in `rdi, rsi, rdx, r10, r8, r9`
- results in `rax`; negative Linux `errno` values on error
- `syscall` clobbers `rcx` (return RIP) and `r11` (RFLAGS)
- `fs` base carries musl's thread pointer (`arch_prctl(ARCH_SET_FS)`)
- initial stack layout: `argc`, `argv[]`, NULL, `envp[]`, NULL, auxiliary
  vector (`AT_PAGESZ`, `AT_PHDR`, `AT_PHENT`, `AT_PHNUM`, `AT_ENTRY`, UID/GID,
  `AT_RANDOM`, `AT_EXECFN`, ...)

## Address space

| Region | Base | Notes |
| --- | --- | --- |
| Kernel identity map | `0x0000000000000000`–`0x00000000FFFFFFFF` | supervisor only |
| Bash ELF | `0x0000004000000000` | from ELF program headers |
| Anonymous mmap arena | `0x0000005000000000` upward | per-process |
| User stack | `0x00007FFFFFFF0000` downward | 8 MiB reserved, demand mapped |

Each process gets its own PML4. Kernel entries for the low identity map and
the higher-half heap are shared into every address space; user mappings live
in otherwise empty PML4 entries.

## Linux x86_64 syscalls implemented for the port

Process: `execve`, `clone`, `fork`, `vfork`, `exit`, `exit_group`, `wait4`,
`getpid`, `getppid`, `gettid`, `getuid`, `geteuid`, `getgid`, `getegid`,
`getpgrp`, `getpgid`, `setpgid`, `setsid`, `getsid`, `getpgid`, `kill`,
`tgkill`, `arch_prctl`, `set_tid_address`, `set_robust_list`, `prlimit64`,
`getrlimit`, `set_tid_address`, `rseq`, `sched_getaffinity`.

Memory: `brk`, `mmap`, `munmap`, `mprotect`, `mremap`, `madvise`,
`membarrier`.

Files: `open`, `openat`, `close`, `read`, `write`, `readv`, `writev`,
`pread64`, `pwrite64`, `lseek`, `fcntl`, `ioctl`, `pipe`, `pipe2`, `dup`,
`dup2`, `dup3`, `stat`, `fstat`, `lstat`, `newfstatat`, `statx`, `access`,
`faccessat`, `faccessat2`, `readlink`, `readlinkat`, `getcwd`, `chdir`,
`fchdir`, `getdents64`, `unlink`, `unlinkat`, `rename`, `renameat2`,
`mkdir`, `mkdirat`, `rmdir`, `umask`, `fsync`, `ftruncate`, `truncate`,
`utimensat`.

Signals/timing: `rt_sigaction`, `rt_sigprocmask`, `rt_sigreturn`,
`sigaltstack`, `rt_sigsuspend`, `pselect6`, `ppoll`, `poll`, `select`,
`nanosleep`, `clock_gettime`, `clock_getres`, `clock_nanosleep`,
`gettimeofday`, `time`, `uname`, `sysinfo`, `times`, `getrusage`,
`getrandom`, `futex`.

Terminal: `/dev/tty`, `/dev/console`, `/dev/null`, `/dev/zero`, and
`/proc/self/fd/N` readlinks. `TCGETS`, `TCSETS`, `TCSETSW`, `TCSETSF`,
`TIOCGWINSZ` (queries the active screen size: framebuffer text grid or VGA
80x25), `TIOCGPGRP`, `TIOCSPGRP`, `FIONREAD`. `TIOCSWINSZ` is not implemented;
the terminal size tracks the screen and is published as `$COLUMNS`/`$LINES`
and `stty size` in the shell.

Filesystem: an embedded read-only **ramfs** provides `/bin/bash`,
`/dev/*`, `/etc/passwd`, `/etc/group`, `/etc/profile`, `/tmp` and the
current working directory. **Multi-user support**: `/etc/passwd` contains
entries for `root`, `user1`, `user2`, etc. Each user has a UID/GID and home
directory. The `id` command shows current user info. User namespaces are
not supported - each process runs as one UID.

**Hostname support**: The hostname is presented through the standard
`hostname` command and the `HOSTNAME` environment variable. UCS sets the
hostname from the kernel command line or defaults to "ucs". The
`uname -n` command returns the current hostname. Paths are resolved with
normal `.`/`..` and absolute/relative semantics within the ramfs.
