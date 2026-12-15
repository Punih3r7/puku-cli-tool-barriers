#!/usr/bin/env python3
"""alloc_probe.py N_MB - touch N MB, then report this process's own cgroup counters.
Run it through puku-cli's Bash tool; it needs no second terminal because it reads the
counters of the cgroup it is running in."""
import sys, os, time
n = int(sys.argv[1]) * 1024 * 1024
cg = open("/proc/self/cgroup").read().strip().split("::")[1]
base = "/sys/fs/cgroup" + cg
def rd(f):
    try: return open(os.path.join(base, f)).read().strip().replace("\n", " ")
    except OSError as e: return f"<{e.strerror}>"
b = bytearray(n)
for i in range(0, n, 4096): b[i] = 1
time.sleep(1)
print("cgroup        :", cg)
print("allocated_MiB :", n // 1048576)
for f in ("memory.max", "memory.current", "memory.swap.current", "memory.swap.max"): print(f"{f:<14}:", rd(f))
print("events        :", rd("memory.events"))
