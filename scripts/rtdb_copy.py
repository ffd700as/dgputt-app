#!/usr/bin/env python3
"""Copies the Realtime Database from one Firebase project to another.

A single REST request is limited to 256 MB, so the copy is done node by node.
Nodes that are still too large are split by their children, and large node
values are written in chunks with `database:update`.

Usage: python3 scripts/rtdb_copy.py <source-project> <target-project>
"""
import json
import os
import subprocess
import sys
import tempfile

MAX_WRITE = 10 * 1024 * 1024  # large writes fail well below the 256 MB limit

src, dst = sys.argv[1], sys.argv[2]
tmp = tempfile.mkdtemp()


def fb(*args, capture=False):
    cmd = ["firebase", *args]
    if capture:
        return subprocess.run(cmd, capture_output=True, text=True)
    return subprocess.run(cmd)


def shallow_keys(path):
    res = fb("database:get", path, "--shallow", "--project", src, capture=True)
    if res.returncode != 0:
        sys.exit(f"Kunne ikke liste {path}: {res.stderr.strip()}")
    data = json.loads(res.stdout or "null")
    return list(data.keys()) if isinstance(data, dict) else []


def write(path, value):
    f = os.path.join(tmp, "write.json")
    with open(f, "w") as fh:
        json.dump(value, fh, separators=(",", ":"))
    mode = "database:update" if isinstance(value, dict) else "database:set"
    res = fb(mode, path, f, "--project", dst, "--force", capture=True)
    os.remove(f)
    if res.returncode != 0:
        sys.exit(f"Skriving til {path} feilet:\n{res.stdout}\n{res.stderr}")


def copy(path):
    f = os.path.join(tmp, "read.json")
    res = fb("database:get", path, "--project", src, "--output", f, capture=True)
    if res.returncode != 0:
        # Too large to read in one request: go one level down.
        os.path.exists(f) and os.remove(f)
        print(f"  {path}: for stor til å lese samlet, deler opp")
        for key in shallow_keys(path):
            copy(f"{path.rstrip('/')}/{key}")
        return

    size = os.path.getsize(f)
    with open(f) as fh:
        value = json.load(fh)
    os.remove(f)
    if value is None:
        return

    print(f"  {path}: {size // (1024 * 1024)} MB")
    write_large(path, value, size)


def write_large(path, value, size):
    """Writes value at path, splitting dicts larger than MAX_WRITE."""
    if size <= MAX_WRITE or not isinstance(value, dict):
        write(path, value)
        return
    chunk, chunk_size, n = {}, 0, 0
    for key, child in value.items():
        child_size = len(json.dumps(child, separators=(",", ":")))
        if child_size > MAX_WRITE:
            # One child alone is too big: write it separately, split further.
            write_large(f"{path.rstrip('/')}/{key}", child, child_size)
            continue
        if chunk and chunk_size + child_size > MAX_WRITE:
            write(path, chunk)
            n += 1
            print(f"    {path}: del {n} skrevet", flush=True)
            chunk, chunk_size = {}, 0
        chunk[key] = child
        chunk_size += child_size
    if chunk:
        write(path, chunk)
        n += 1
        print(f"    {path}: del {n} skrevet", flush=True)


top = shallow_keys("/")
print(f"Toppnoder i {src}: {len(top)}")
for key in top:
    copy(f"/{key}")
print("RTDB kopiert.")
