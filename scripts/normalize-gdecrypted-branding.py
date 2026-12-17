#!/usr/bin/env python3
"""One-time, traceable GDecrypted first-party codebase and file-name migration.

Preserves all upstream contributor names, third-party module names and license texts.
Does not alter bundled graphics, licensed vendor source or download functionality.
"""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]

def git(*args):
    subprocess.run(["git", *args], cwd=ROOT, check=True)

def move(src, dest):
    if (ROOT / src).exists():
        assert not (ROOT / dest).exists(), f"Destination already exists: {dest}"
        git("mv", src, dest)

move("Crumb", "GDecrypted")
move("Crumb.xcodeproj", "GDecrypted.xcodeproj")
move("Crumb-Info.plist", "GDecrypted-Info.plist")
move("GDecrypted/CrumbApp.swift", "GDecrypted/GDecryptedApp.swift")
move("GDecrypted.xcodeproj/xcshareddata/xcschemes/Crumb.xcscheme",
     "GDecrypted.xcodeproj/xcshareddata/xcschemes/GDecrypted.xcscheme")
move("NativeDevice/include/CrumbDevice.h", "NativeDevice/include/GDecryptedDevice.h")
move("scripts/verify-crumb-branding.py", "scripts/verify-gdecrypted-branding.py")

# The uploaded archive is already fully extracted in Git history.
# The original project remains attributable through README, CREDITS and notices.
for obsolete in ["Crumb-main.zip", ".github/FUNDING.yml"]:
    if (ROOT / obsolete).exists():
        git("rm", obsolete)

# Do not rename first-party identifiers inside vendored third-party libraries or
# rewrite upstream author/license notices.
credit_files = {
    "README.md", "CREDITS.md", "THIRD_PARTY_NOTICES.md",
    "GDecrypted/Resources/ThirdPartyNotices.txt", "index.html",
}
text_suffixes = {
    ".swift", ".h", ".m", ".c", ".go", ".rs", ".md", ".yml", ".sh",
    ".py", ".plist", ".pbxproj", ".xcscheme", ".xcworkspacedata",
    ".html", ".json", ".strings", ".toml", ".lock", ".mod", ".txt",
    ".svg", ".sum",
}
paths = subprocess.check_output(
    ["git", "ls-files", "-z"], cwd=ROOT
).decode().split("\0")
changed = []

for name in filter(None, paths):
    path = ROOT / name
    if not path.is_file():
        continue
    if name.startswith(("NativeDevice/vendor/", "third_party/", ".github/workflows/")):
        continue
    if path.suffix.lower() not in text_suffixes and path.name not in {"Cargo.lock", "go.mod"}:
        continue
    try:
        text = path.read_text(encoding="utf-8")
    except UnicodeDecodeError:
        continue
    old = text
    if name in credit_files:
        # The word Crumb in credits refers to the original project, and is
        # legally and historically meaningful; only local file paths change.
        text = text.replace("Crumb/", "GDecrypted/")
        text = text.replace("Crumb.xcodeproj", "GDecrypted.xcodeproj")
        text = text.replace("Crumb-Info.plist", "GDecrypted-Info.plist")
        if name == "README.md":
            text = text.replace("scripts/verify-crumb-branding.py",
                                "scripts/verify-gdecrypted-branding.py")
        if name == "index.html":
            # Original-project outbound credit links remain intentional.
            text = text.replace('alt="Crumb icon"', 'alt="GDecrypted icon"')
    else:
        text = text.replace("com.certlium.crumb", "com.5gokturk.gdecrypted")
        text = text.replace("Crumb", "GDecrypted")
        text = text.replace("CRUMB", "GDECRYPTED")
        text = text.replace("crumb", "gdecrypted")
        text = text.replace("certlium", "5gokturk")
    if name == "GDecrypted-Info.plist":
        text = re.sub(
            r"(<string>gdecrypted</string>)[ \t\r\n]*<string>gdecrypted</string>",
            r"\1", text
        )
    if name == "GDecrypted/GDecryptedApp.swift":
        # Original Crumb custom URL scheme is no longer registered or handled.
        text = text.replace(
            '\n                        .replacingOccurrences(of: "gdecrypted:", with: "")'
            '\n                        .replacingOccurrences(of: "gdecrypted:", with: "")',
            '\n                        .replacingOccurrences(of: "gdecrypted:", with: "")'
        )
    if name == "scripts/verify-ipa.py":
        text = text.replace(
            'assert root + "GDecryptedDecryptTemplate.zip" not in archive.namelist(), "Legacy helper must not be bundled"',
            'assert not any(n.endswith("DecryptTemplate.zip") for n in archive.namelist()), "Legacy helper must not be bundled"'
        )
    if name == "scripts/verify-gdecrypted-branding.py":
        text = text.replace(
            "notices = {'CREDITS.md','THIRD_PARTY_NOTICES.md','GDecrypted/Resources/ThirdPartyNotices.txt'}",
            "notices = {'CREDITS.md','THIRD_PARTY_NOTICES.md','GDecrypted/Resources/ThirdPartyNotices.txt'}"
        )
    if name == "docs/DEVELOPMENT.md":
        text = text.replace(
            "use the shared GDecrypted scheme (internal scheme name retained for build compatibility)",
            "use the shared GDecrypted scheme"
        )
    if old != text:
        path.write_text(text, encoding="utf-8")
        changed.append(name)

# Verify that every application symbol and path has a single GDecrypted identity.
project = (ROOT / "GDecrypted.xcodeproj/project.pbxproj").read_text()
scheme = (ROOT / "GDecrypted.xcodeproj/xcshareddata/xcschemes/GDecrypted.xcscheme").read_text()
main = (ROOT / "GDecrypted/GDecryptedApp.swift").read_text()
plist = (ROOT / "GDecrypted-Info.plist").read_text()
assert "path = GDecrypted;" in project
assert "name = GDecrypted;" in project
assert "PRODUCT_BUNDLE_IDENTIFIER = com.5gokturk.gdecrypted;" in project
assert 'INFOPLIST_FILE = "GDecrypted-Info.plist";' in project
assert 'GDecrypted/MapleSyrup/Native/SAP-Bridging-Header.h' in project
assert "container:GDecrypted.xcodeproj" in scheme
assert 'BlueprintName="GDecrypted"' in scheme
assert "struct GDecryptedApp: App" in main
assert "<string>gdecrypted</string>" in plist
assert "com.certlium.crumb" not in project
assert "Crumb/" not in project
assert "libGDecryptedIPA.a" in project
assert "libgdecrypted_device.a" in project
assert "gdecrypted/nativeipa/packageipa" in (ROOT / "MapleSyrup/NativeIPA/main.go").read_text()
assert 'name = "gdecrypted-device"' in (ROOT / "NativeDevice/Cargo.toml").read_text()
assert 'name = "gdecrypted-device"' in (ROOT / "NativeDevice/Cargo.lock").read_text()

# Do not conflate historical credits with the current product's source identity.
for name in changed:
    if name not in credit_files:
        t = (ROOT / name).read_text(encoding="utf-8")
        assert not re.search("(?i)certlium|crumb", t), f"Old brand token in {name}"

print(f"GDecrypted rebranding applied to {len(changed)} text files.")
print("Original credit and vendor license files preserved.")
