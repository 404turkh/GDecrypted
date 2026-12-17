#!/usr/bin/env python3
"""Vendor pinned open-source Swift, Go and Rust packages. This is NOT a build."""
from pathlib import Path
import json, re, shutil, subprocess, tempfile, tomllib

ROOT = Path(__file__).resolve().parents[1]
SWIFT = ROOT / "Vendor/Swift"
GO = ROOT / "MapleSyrup/NativeIPA"
RUST = ROOT / "Vendor/Rust"
PROJECT = ROOT / "GDecrypted.xcodeproj/project.pbxproj"
PINS = [
    ("PartyUI", "jailbreakdotparty/PartyUI", "a253b3541cf0a310637a871f24959eccfebf298e", "LICENSE", "MIT"),
    ("Telegraph", "Building42/Telegraph", "f56b6726195e271fea397b7dd11c4adc36d5a32d", "LICENSE", "MIT"),
    ("Zip", "marmelroy/Zip", "67fa55813b9e7b3b9acee9c0ae501def28746d76", "LICENSE", "MIT"),
    ("ZIPFoundation", "weichsel/ZIPFoundation", "0.9.20", "LICENSE", "MIT"),
    ("CocoaAsyncSocket", "robbiehanson/CocoaAsyncSocket", "dbdc00669c1ced63b27c3c5f052ee4d28f10150c", "LICENSE.txt", "BSD/Public domain"),
    ("HTTPParserC", "Building42/HTTPParserC", "a32b391977a17c30fceec0f38933a359dfdaf112", "LICENSE", "MIT"),
]

def run(*cmd, cwd=ROOT, out=False):
    print("+", " ".join(cmd), flush=True)
    return subprocess.run(cmd, cwd=cwd, check=True, text=True,
                          stdout=subprocess.PIPE if out else None).stdout

def snapshot_swift():
    SWIFT.mkdir(parents=True, exist_ok=True)
    records = []
    with tempfile.TemporaryDirectory() as temporary:
        for name, github, revision, license_file, license_kind in PINS:
            folder = Path(temporary) / name
            dest = SWIFT / name
            assert not dest.exists(), "Source already vendored: " + str(dest)
            run("git", "init", "-q", str(folder))
            run("git", "-C", str(folder), "fetch", "-q", "--depth=1",
                "https://github.com/" + github + ".git", revision)
            sha = run("git", "-C", str(folder), "rev-parse", "FETCH_HEAD", out=True).strip()
            if len(revision) == 40:
                assert sha == revision, "Unexpected upstream SHA for " + name
            run("git", "-C", str(folder), "checkout", "-q", "--detach", sha)
            shutil.copytree(folder, dest, ignore=shutil.ignore_patterns(".git", ".github"))
            license_text = (dest / license_file).read_text(errors="replace")
            assert "MIT" in license_text or ("BSD" in license_text and "Public" in license_kind), "License mismatch: " + name
            records.append((name, github, sha, license_kind))
            print("Vendored", name, sha, flush=True)
    tele = SWIFT / "Telegraph/Package.swift"
    text = tele.read_text()
    for github, local in (
        ("https://github.com/robbiehanson/CocoaAsyncSocket.git", "../CocoaAsyncSocket"),
        ("https://github.com/Building42/HTTPParserC.git", "../HTTPParserC")
    ):
        pattern = r'\.package\(url: "' + re.escape(github) + r'", from: "[^"]+"\)'
        text, count = re.subn(pattern, lambda match: '.package(path: "' + local + '")', text)
        assert count == 1, "Telegraph package link not found: " + github
    tele.write_text(text)
    project = PROJECT.read_text()
    for ident, name in {
        "A77700000000000000000003": "ZIPFoundation",
        "145A16138ECC23B7B003929E": "Zip",
        "7FA68C9A5DCE94F7088B1AC7": "PartyUI",
        "D8D4B724CB6FBC9A7913D52B": "Telegraph",
    }.items():
        pattern = (r'(' + ident + r'(?:\s*/\*[^*]*\*/)?\s*=\s*\{)'
                   r'\s*isa\s*=\s*XCRemoteSwiftPackageReference\s*;'
                   r'\s*repositoryURL\s*=\s*"[^"]+"\s*;'
                   r'\s*requirement\s*=\s*\{[^}]*\}\s*;'
                   r'\s*\};')
        project, count = re.subn(pattern, lambda match:
            match.group(1) + 'isa = XCLocalSwiftPackageReference; relativePath = Vendor/Swift/' + name + '; };',
            project)
        assert count == 1, "Xcode project reference for " + name + " not found"
    project = project.replace("XCRemoteSwiftPackageReference", "XCLocalSwiftPackageReference")
    assert "repositoryURL =" not in project, "Remote Xcode dependency remains"
    PROJECT.write_text(project)
    resolved = ROOT / "GDecrypted.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
    if resolved.exists():
        resolved.unlink()
    return records

def snapshot_go():
    run("go", "mod", "vendor", cwd=GO)
    assert "howett.net/plist v1.0.0" in (GO / "vendor/modules.txt").read_text()
    print("Vendored howett.net/plist source and license.", flush=True)

def snapshot_rust():
    data = tomllib.loads((ROOT / "NativeDevice/Cargo.lock").read_text())
    crates = data["package"]
    RUST.parent.mkdir(parents=True, exist_ok=True)
    config = run("cargo", "vendor", "--locked", "--versioned-dirs",
                 "--manifest-path", "NativeDevice/Cargo.toml", "Vendor/Rust", out=True)
    assert "[source." in config and "Vendor/Rust" in config, "Cargo source mapping invalid"
    (ROOT / ".cargo").mkdir(exist_ok=True)
    (ROOT / ".cargo/config.toml").write_text(config)
    return crates

def document(swift, crates):
    root = ROOT / "THIRD_PARTY_NOTICES.md"
    lines = [
        "## SwiftPM: six locally vendored packages",
        "",
        "| Name | Upstream | Exact commit | License | Local path |",
        "|---|---|---|---|---|",
    ]
    for name, repo, sha, license_kind in swift:
        lines.append("| " + name + " | https://github.com/" + repo + " | " + sha
                     + " | " + license_kind + " | Vendor/Swift/" + name + " |")
    lines += [
        "",
        "Xcode direct package references and Telegraph transitive references are local.",
        "MapleSyrup/SAPKit contains local code adapted from ipatool (MIT).",
        "",
        "## Go",
        "",
        "howett.net/plist v1.0.0 is vendored in MapleSyrup/NativeIPA/vendor.",
        "The upstream module checksums remain in go.sum.",
        "",
        "## Rust: complete versioned Cargo.lock inventory",
        "",
        "The pinned crates.io and Git package source snapshots are under Vendor/Rust.",
        "Cargo uses .cargo/config.toml to resolve those sources locally.",
        "The modified apple-codesign-quick is already separately in NativeDevice/vendor.",
        "Cargo.lock contains " + str(len(crates)) + " package records.",
        "",
        "| Package | Version | Source category |",
        "|---|---|---|",
    ]
    for x in sorted(crates, key=lambda p: (p["name"], p["version"])):
        s = x.get("source", "")
        typ = "crates.io" if s.startswith("registry+") else ("Pinned Git" if s.startswith("git+") else "Local/path")
        lines.append("| " + x["name"] + " | " + x["version"] + " | " + typ + " |")
    lines += [
        "",
        "## Already included code and binaries",
        "",
        "- MapleSyrup/SAPKit: local Apple Store protocol implementation adapted from ipatool (MIT).",
        "- GDecrypted/Device/FairPlayCore.c and .h: iPadN-based GPL-2.0-or-later source.",
        "- NativeDevice/vendor/apple-codesign-quick: modified LGPL-2.1-or-later source.",
        "- EmbeddedLibraries/FilePickerFix.dylib: prebuilt local binary; original source/provenance requires verification.",
        "",
        "## Not legally or technically self-hosted",
        "",
        "- iPadN SAPRuntime nine-file bundle is still fetched at build preparation time.",
        "- Its libCoreADI.so and libstoreservicescore.so have unresolved redistribution rights.",
        "  Those restricted files have NOT been copied into this public repository.",
        "- Apple ID, App Store catalog/purchases, CDN, signing/provisioning and FairPlay services remain Apple-controlled.",
        "- Apple iOS SDK and Xcode, Swift/Go/Rust toolchains and GitHub Actions runners/actions are external tooling.",
        "- Linked platform frameworks and zlib come from the Apple SDK, not our app repository.",
        "",
        "## Licensing / safety",
        "",
        "Preserve source licenses and upstream notices.",
        "Source snapshots do not confer ownership or unrestricted redistribution rights.",
        "Public IPA distribution requires resolving inherited upstream and SAPRuntime license concerns.",
        "",
    ]
    start, end = "<!-- inventory:start -->", "<!-- inventory:end -->"
    text = root.read_text(encoding="utf-8")
    if text.count(start) != 1 or text.count(end) != 1 or text.index(start) >= text.index(end):
        raise ValueError("Invalid dependency inventory markers")
    before, after = text.split(start)[0], text.split(end)[1]
    inventory = "\n".join(lines).strip()
    root.write_text(before + start + "\n\n" + inventory + "\n\n" + end + after, encoding="utf-8")

def ignore_vendored_files_in_brand_check():
    file = ROOT / "scripts/verify-gdecrypted-branding.py"
    text = file.read_text()
    old = "for name in filter(None, paths):\n"
    assert old in text
    text = text.replace(old,
        old + "    if name.startswith(('Vendor/', 'MapleSyrup/NativeIPA/vendor/')): continue\n", 1)
    file.write_text(text)

def main():
    print("SOURCE-ONLY VENDOR OPERATION. No xcodebuild, go build or cargo build.", flush=True)
    swift = snapshot_swift()
    snapshot_go()
    crates = snapshot_rust()
    document(swift, crates)
    ignore_vendored_files_in_brand_check()
    print("Vendor completed:", len(swift), "Swift repos,", len(crates), "locked Rust packages, Go plist.", flush=True)

if __name__ == "__main__":
    main()
