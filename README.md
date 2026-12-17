<p align="center">
  <img src="GDecrypted/Assets/Assets.xcassets/AppIcon.appiconset/Light.png" width="144" alt="GDecrypted">
</p>

<h1 align="center">GDecrypted</h1>
<p align="center"><strong>Version 1.0</strong> · iPhone &amp; iPad · 19 languages</p>
<p align="center"><a href="CODE_OF_CONDUCT.md">Code of conduct</a> · <a href="CONTRIBUTING.md">Contributing</a> · <a href="#licenses">Licenses</a> · <a href="#permissions-to-verify">Permissions to verify</a> · <a href="THIRD_PARTY_NOTICES.md">Source credits</a></p>

GDecrypted lets you search the App Store, compare available versions and organize IPA files in a local library. You can save favorites and choose a language in Settings.

## Licenses

The license tabs cover individual dependencies. [GPL-2.0](LICENSE_IPADN) applies to the iPadN code and [LGPL-2.1](LICENSE_APPLE_CODESIGN_QUICK) applies to apple-codesign-quick, each with the option to use later versions. No single license covers the entire repository.

| Component | Terms |
| --- | --- |
| [ipatool](THIRD_PARTY_NOTICES.md#ipatool-mit-notice) · [ZIPFoundation](THIRD_PARTY_NOTICES.md#zipfoundation-mit-notice) | MIT |
| [PartyUI, Telegraph, Zip and HTTPParserC](Vendor/Swift) | MIT |
| [CocoaAsyncSocket](Vendor/Swift/CocoaAsyncSocket) | BSD / public domain |
| [iPadN contributions](third_party/iPadN-GPL-2.0.txt) | GPL-2.0-or-later |
| [apple-codesign-quick](NativeDevice/vendor/apple-codesign-quick/COPYING.LESSER) · [Local changes](NativeDevice/vendor/apple-codesign-quick/GDECRYPTED_CHANGES.md) | LGPL-2.1-or-later |

[Full notices](THIRD_PARTY_NOTICES.md) · [Dependency versions and sources](THIRD_PARTY_NOTICES.md#dependency-inventory)

## Permissions to verify

| Source | Outstanding question |
| --- | --- |
| Crumb and WaffleStore | No project-wide redistribution grant has been established for the inherited code. |
| MuffinStore Jailed and PancakeStore | Earlier work is credited. Redistribution rights for any inherited material remain unverified. |
| Apple runtime libraries | The build fetches `libCoreADI.so` and `libstoreservicescore.so` separately. Permission to redistribute them remains unverified. |
| `EmbeddedLibraries/FilePickerFix.dylib` | The source, ownership and redistribution terms of this binary still need verification. |

Attribution does not grant permission to redistribute these materials. Resolve outstanding rights before distributing affected source or binaries.
