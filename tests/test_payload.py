#!/usr/bin/env python3
"""Host-side smoke checks for the static Bash payload built for UCS."""

import subprocess
import sys
from pathlib import Path


def run(bash: Path, script: str, timeout: float = 10.0) -> subprocess.CompletedProcess:
    return subprocess.run(
        [str(bash), "--noprofile", "--norc", "-c", script],
        capture_output=True,
        text=True,
        timeout=timeout,
    )


def main() -> int:
    if len(sys.argv) != 2:
        print(f"usage: {sys.argv[0]} build/bash", file=sys.stderr)
        return 2
    bash = Path(sys.argv[1]).resolve()
    if not bash.exists():
        print(f"missing {bash}", file=sys.stderr)
        return 2

    failures = []

    out = subprocess.run(["readelf", "-lW", str(bash)], capture_output=True, text=True)
    loads = [line.split()[2] for line in out.stdout.splitlines() if " LOAD " in line]
    if not loads or any(int(addr, 16) < 0x100000000 for addr in loads):
        failures.append(f"LOAD segments are not all above 4 GiB: {loads}")

    cases = [
        ("echo hello-ucs", "hello-ucs\n", 0),
        ("x=40; echo $((x+2))", "42\n", 0),
        ("for i in 1 2 3; do echo n$i; done", "n1\nn2\nn3\n", 0),
        ("f() { echo f:$1; }; f ok", "f:ok\n", 0),
        ("echo $(echo sub) && (echo subshell)", "sub\nsubshell\n", 0),
        ("echo abc | tr a-z A-Z", "ABC\n", 0),
        ("false; echo $?", "1\n", 0),
        ("echo err >&2", "", 0),
        ("exit 7", "", 7),
        ("id", "uid=0(root) gid=0(root) groups=0(root)\n", 0),
        ("echo $HOSTNAME", "ucs\n", 0),
        ("uname -n", "ucs\n", 0),
    ]
    for script, expected, code in cases:
        proc = run(bash, script)
        if proc.returncode != code:
            failures.append(f"{script!r}: exit {proc.returncode}, expected {code}\n{proc.stderr}")
        if proc.stdout != expected:
            failures.append(f"{script!r}: stdout {proc.stdout!r}, expected {expected!r}")

    version = subprocess.run([str(bash), "--version"], capture_output=True, text=True)
    if "GNU bash, version 5.2" not in version.stdout:
        failures.append(f"unexpected --version: {version.stdout!r}")

    if failures:
        for f in failures:
            print(f"[FAIL] {f}")
        return 1
    print("[PASS] Bash 5.2 payload high-VA ELF, builtins, subshells, pipes, multi-user, hostname")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
