#!/usr/bin/env python3
"""Names the code that asked for the native memory an app still holds.

    pip install perfetto
    phone_test/what_stays.py heap.pftrace [libflutter.so with symbols]

Reads a trace of Android's heap profiler, as try_on_emulator.sh takes it with
PROFILE=1, and prints the stacks that hold the most.
"""
import subprocess
import sys

from perfetto.trace_processor import TraceProcessor

trace = TraceProcessor(trace=sys.argv[1])
symbols = sys.argv[2] if len(sys.argv) > 2 else None


def rows(sql):
    return [dict(r.__dict__) for r in trace.query(sql)]


frames = {
    r["id"]: r
    for r in rows(
        "select f.id, f.name, f.rel_pc, m.name as lib from stack_profile_frame f"
        " join stack_profile_mapping m on f.mapping = m.id"
    )
}
sites = {
    r["id"]: r
    for r in rows("select id, parent_id, frame_id from stack_profile_callsite")
}
held = rows(
    "select callsite_id, sum(size) as size, sum(count) as count"
    " from heap_profile_allocation group by callsite_id"
    " having sum(size) > 0 order by size desc"
)
known = {}


def name(frame):
    f = frames[frame]
    lib = f["lib"].split("/")[-1]
    if symbols and "libflutter" in f["lib"]:
        if frame not in known:
            told = subprocess.run(
                ["llvm-symbolizer", "--obj=" + symbols, "--functions=linkage",
                 "--demangle", "--inlining=false", hex(f["rel_pc"])],
                capture_output=True, text=True,
            ).stdout.split("\n")
            known[frame] = told[0] or "?"
        return "flutter " + known[frame][:150]
    return f"{lib} {(f['name'] or hex(f['rel_pc']))[:150]}"


print(f"Still held: {sum(r['size'] for r in held) >> 20} MB")
for r in held[:14]:
    print(f"{r['size'] / 2**20:.1f} MB in {r['count']} blocks")
    site, depth = r["callsite_id"], 0
    while site is not None and depth < 22:
        print("    " + name(sites[site]["frame_id"]))
        site, depth = sites[site]["parent_id"], depth + 1
