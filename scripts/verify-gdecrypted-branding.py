#!/usr/bin/env python3
"""Validate application identity and Xcode project configuration."""
import pathlib
import xml.etree.ElementTree as ET
root = pathlib.Path(__file__).resolve().parents[1]
project = (root/'GDecrypted.xcodeproj/project.pbxproj').read_text()
assert 'path = GDecrypted;' in project and 'name = GDecrypted;' in project
assert 'INFOPLIST_FILE = "GDecrypted-Info.plist";' in project
assert 'GDecrypted/MapleSyrup/Native/SAP-Bridging-Header.h' in project
scheme = ET.parse(root/'GDecrypted.xcodeproj/xcshareddata/xcschemes/GDecrypted.xcscheme')
for ref in scheme.findall('.//BuildableReference'):
    assert ref.get('BlueprintName') == 'GDecrypted'
    assert ref.get('ReferencedContainer') == 'container:GDecrypted.xcodeproj'
    assert ref.get('BlueprintIdentifier') in project
assert project.count('PRODUCT_BUNDLE_IDENTIFIER = com.5gokturk.gdecrypted;') == 2
print('GDecrypted application identity, project paths and shared scheme verified')
