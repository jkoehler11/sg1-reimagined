"""How much memory there is, and how many jobs fit into it. Every tool that works on several things at once asks workers(); tools/build.py gives each step its share (SG1_ROOM, in GB)
and looks at the whole while the steps run."""
import os

SPARE = 3.0                                                # GB that stay free for everything else on the computer


def memory():
    """(all, free) in GB; free counts what the system would give back at once."""
    if os.name == "nt":
        import ctypes

        class Now(ctypes.Structure):
            _fields_ = [("size", ctypes.c_ulong), ("load", ctypes.c_ulong)] + [(k, ctypes.c_ulonglong) for k in ("total", "free", "page", "page_free", "virtual", "virtual_free", "more")]
        now = Now(size=ctypes.sizeof(Now))
        ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(now))
        return now.total / 2 ** 30, now.free / 2 ** 30
    try:
        with open("/proc/meminfo") as f:
            have = {l.split(":")[0]: int(l.split()[1]) / 2 ** 20 for l in f}
        whole, free = have["MemTotal"], have["MemAvailable"]
        with open("/proc/self/cgroup") as f:                 # a container or a test may allow less than the computer has
            here = "/sys/fs/cgroup" + f.read().strip().split("::")[-1]
        try:
            with open(here + "/memory.max") as f, open(here + "/memory.current") as g, open(here + "/memory.stat") as h:
                most = f.read().strip()
                if most != "max":
                    cache = next(int(l.split()[1]) for l in h if l.startswith("inactive_file "))
                    whole = min(whole, int(most) / 2 ** 30)
                    free = min(free, (int(most) - int(g.read()) + cache) / 2 ** 30)
        except (OSError, StopIteration):
            pass
        return whole, free
    except (OSError, KeyError):
        return 16.0, 12.0


def workers(wished, each, own=0.5):
    """How many jobs of `each` GB may run at once, beside `own` GB of the tool itself: at most as many as wished, and always one."""
    share = float(os.environ.get("SG1_ROOM") or memory()[1] - SPARE)
    return max(1, min(wished, int((share - own) / each)))


def used(pid):
    """GB that a program and all it started hold together; what they share counts once. Only on Linux, else 0."""
    below, todo, kb = {}, [pid], 0
    try:
        for p in os.listdir("/proc"):
            if p.isdigit():
                try:
                    with open("/proc/%s/stat" % p) as f:
                        below.setdefault(int(f.read().rsplit(")", 1)[1].split()[1]), []).append(int(p))
                except OSError:
                    continue
    except OSError:
        return 0.0
    while todo:
        p = todo.pop()
        todo += below.get(p, [])
        try:
            with open("/proc/%d/smaps_rollup" % p) as f:
                kb += next(int(l.split()[1]) for l in f if l.startswith("Pss:"))
        except (OSError, StopIteration):
            continue
    return kb / 2 ** 20
