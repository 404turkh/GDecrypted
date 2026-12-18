#!/usr/bin/env python3
"""Restore missing vendored registry files from checksum-pinned crates."""
import hashlib
import io
import json
import pathlib
import re
import subprocess
import tarfile
import tomllib
import urllib.request

root = pathlib.Path(__file__).resolve().parents[1]
def digest(data):
    return hashlib.sha256(data).hexdigest()

for manifest in sorted((root / "Vendor/Rust").glob("*/.cargo-checksum.json")):
    info = json.loads(manifest.read_text())
    folder = manifest.parent
    missing = [name for name in info["files"] if not (folder / name).is_file()]
    if not missing:
        continue
    match = re.fullmatch(r"(.+)-(\d+\.\d+\.\d+.*)", folder.name)
    if not match or not info.get("package"):
        raise RuntimeError(f"Cannot restore unpinned crate: {folder}")
    crate, version = match.groups()
    url = f"https://static.crates.io/crates/{crate}/{crate}-{version}.crate"
    with urllib.request.urlopen(url, timeout=90) as response:
        archive = response.read()
    if digest(archive) != info["package"]:
        raise RuntimeError(f"Package checksum mismatch: {folder}")
    with tarfile.open(fileobj=io.BytesIO(archive), mode="r:gz") as tar:
        for name in missing:
            target = folder / name
            if not target.resolve().is_relative_to(folder.resolve()):
                raise RuntimeError(f"Unsafe path: {name}")
            member = tar.getmember(f"{folder.name}/{name}")
            if not member.isfile():
                raise RuntimeError(f"Not a regular file: {name}")
            data = tar.extractfile(member).read()
            if digest(data) != info["files"][name]:
                raise RuntimeError(f"File checksum mismatch: {name}")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            print(f"Restored {folder.name}/{name}")

# Allow Cargo to drop unused feature edges without changing any package pins.
def pins(data):
    return {(p["name"], p["version"], p.get("source"), p.get("checksum"))
            for p in tomllib.loads(data.decode())["package"]}

lock = root / "NativeDevice/Cargo.lock"
original = lock.read_bytes()
try:
    subprocess.run(["cargo", "metadata", "--offline", "--format-version", "1",
                    "--manifest-path", "NativeDevice/Cargo.toml"],
                   cwd=root, stdout=subprocess.DEVNULL, check=True)
    if not pins(lock.read_bytes()).issubset(pins(original)):
        raise RuntimeError("Unexpected Rust dependency change")
except BaseException:
    lock.write_bytes(original)
    raise
