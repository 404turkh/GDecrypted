#!/usr/bin/env python3
"""Keep project paths, product identity and first-party copy consistent."""
import pathlib
import re
import subprocess
import xml.etree.ElementTree as ET
root = pathlib.Path(__file__).resolve().parents[1]
old = 'waffle' + 'store'
paths = subprocess.check_output(['git','ls-files','-z'],cwd=root).decode().split('\0')
notices = {'CREDITS.md','THIRD_PARTY_NOTICES.md','GDecrypted/Resources/ThirdPartyNotices.txt'}
for name in filter(None, paths):
    if name.startswith(('Vendor/', 'MapleSyrup/NativeIPA/vendor/')): continue
    assert old not in name.lower(), f'Obsolete project path: {name}'
    if name in notices: continue
    data = (root/name).read_bytes()
    try: text = data.decode('utf-8')
    except UnicodeError:
        assert old.encode() not in data.lower(), f'Obsolete product metadata: {name}'
        continue
    if name == 'README.md': text = text.split('## Origins and credits')[0].split('## Licenses & Third-Party Credits')[0]
    if name == 'index.html':
        start = text.index('<section id="credits">')
        end = text.index('<!-- COMMUNITY -->',start)
        text = text[:start] + text[end:]
    assert old not in text.lower(), f'Obsolete product copy: {name}'
project = (root/'GDecrypted.xcodeproj/project.pbxproj').read_text()
assert 'path = GDecrypted;' in project and 'name = GDecrypted;' in project
assert 'INFOPLIST_FILE = "GDecrypted-Info.plist";' in project
assert 'GDecrypted/MapleSyrup/Native/SAP-Bridging-Header.h' in project
scheme = ET.parse(root/'GDecrypted.xcodeproj/xcshareddata/xcschemes/GDecrypted.xcscheme')
for ref in scheme.findall('.//BuildableReference'):
    assert ref.get('BlueprintName') == 'GDecrypted'
    assert ref.get('ReferencedContainer') == 'container:GDecrypted.xcodeproj'
    assert ref.get('BlueprintIdentifier') in project
# Check first-party product source and filenames; preserve historical project
# references in attribution files and third-party modified-source notices.
prior_names = ('cr' + 'umb', 'cert' + 'lium')
legal_docs = notices | {'README.md', 'index.html', 'CREDITS.md', 'THIRD_PARTY_NOTICES.md'}
source_suffixes = {'.swift','.h','.m','.c','.go','.rs','.md','.py','.sh',
                   '.plist','.pbxproj','.xcscheme','.strings','.toml',
                   '.lock','.mod','.yml','.json','.txt','.svg'}
for name in filter(None, paths):
    if name.startswith(('Vendor/', 'MapleSyrup/NativeIPA/vendor/', 'NativeDevice/vendor/', 'third_party/')) or name in legal_docs:
        continue
    lower_name = name.lower()
    assert not any(p in lower_name for p in prior_names), f'Old brand in path: {name}'
    if pathlib.Path(name).suffix.lower() not in source_suffixes: continue
    try: content = (root / name).read_text(encoding='utf-8')
    except UnicodeDecodeError: continue
    assert not any(p in content.lower() for p in prior_names), f'Old brand in source: {name}'
assert project.count('PRODUCT_BUNDLE_IDENTIFIER = com.5gokturk.gdecrypted;') == 2
print('GDecrypted branding, project paths and shared scheme verified')
