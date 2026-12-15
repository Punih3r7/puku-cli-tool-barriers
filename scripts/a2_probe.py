import os, subprocess, time, shutil
from pathlib import Path

def delegating_parent():
    rel = next(l for l in open("/proc/self/cgroup") if l.startswith("0::")).split("::", 1)[1].strip()
    d = Path("/sys/fs/cgroup" + rel)
    for _ in range(32):
        try:
            if "memory" in open(d / "cgroup.subtree_control").read().split():
                return d
        except OSError:
            pass
        p = d.parent
        if p == d:
            break
        d = p
    return None

parent = delegating_parent()
if not parent:
    print("RESULT: NO_DELEGATION (skip charging/OOM tests)")
    raise SystemExit(0)

probe = parent / f"puku-qa-probe-{os.getpid()}"
try:
    probe.mkdir()
    (probe / "memory.max").write_text(str(64 * 1024 * 1024))
except PermissionError:
    # the guide's original probe crashes here; report the condition instead
    print("RESULT: NO_DELEGATION (mkdir denied: this shell's cgroup is not under a user-owned parent)")
    raise SystemExit(0)
child = subprocess.Popen(["sleep", "3600"], stdout=subprocess.DEVNULL)
try:
    (probe / "cgroup.procs").write_text(str(child.pid))
    time.sleep(0.05)
    cg = open(f"/proc/{child.pid}/cgroup").read()
    print("RESULT:", "CAN_MIGRATE" if probe.name in cg else "NO_MIGRATE")
finally:
    child.kill(); child.wait()
    shutil.rmtree(probe, ignore_errors=True)
