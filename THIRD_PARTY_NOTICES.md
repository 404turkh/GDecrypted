# GDecrypted third-party notices

[License summary](README.md#licenses) · [Permissions to verify](README.md#permissions-to-verify) · [Dependency inventory](#dependency-inventory)

## Credits and source provenance

GDecrypted builds on Crumb. Crumb derives from [WaffleStore](https://github.com/nxtcoreee3/WaffleStore)
by nxtcoreee3, with earlier work from MuffinStore Jailed and PancakeStore.
The original source snapshot is preserved in Git as `upstream-wafflestore-2.2.2`
(commit `d508e53`); the older upstream release name was `WaffleStore2.2.2`.
The original application identity was `com.nxtcoreee3.WaffleStore`.
These are historical attributions, not GDecrypted's current target, paths or identity.

## iPadN / mengangs and contributors

Crumb integrates code from [iPadN](https://github.com/mengangs/ipadn):
the FairPlayCore C engine, the WebKit/WebAssembly SAP signing runtime,
Apple Store device provisioning/proof handling, and App Group integration
patterns. The SAP port is pinned to upstream commit
`70f2ac36e7f87cacf82a45b58e6fa27ed23ecb80`. iPadN is distributed
under **GPL-2.0-or-later**.

[GPL text](third_party/iPadN-GPL-2.0.txt) · [LGPL text](NativeDevice/vendor/apple-codesign-quick/COPYING.LESSER)

## iPadN WebKit / WebAssembly SAP engine (2026-11-22)

The WebKit signing service in `GDecrypted/MapleSyrup/iPadNSAPSigner.swift`,
loopback server in `GDecrypted/MapleSyrup/iPadNLoopbackServer.swift`, and
related adapters are ported from [iPadN](https://github.com/mengangs/ipadn),
upstream commit `70f2ac36e7f87cacf82a45b58e6fa27ed23ecb80`,
under GPL-2.0-or-later. Its nine-file SAP runtime is fetched from that
pinned commit during CI, checked against each vendor SHA-256 in
`scripts/ipadn-sap-manifest.json`, and bundled as `SAPRuntime.zip`.
The runtime includes `sap.wasm`, JavaScript, `libCoreADI.so`, and
`libstoreservicescore.so`. Upstream's
`iPadn-iOS/vendor/SAPRuntime/PROVENANCE.json` identifies the latter
libraries as coming from the official Apple Music for Android package and
explicitly states that a complete license grant for every component has
not been established. **Technical provenance is not redistribution
permission**. Publishing binaries that include those files requires
a separate review of Apple and other upstream rights.

## Vendored iPadN FairPlayCore (2026-11-21)

The on-device FairPlay engine in `GDecrypted/Device/FairPlayCore.c` and
`GDecrypted/Device/FairPlayCore.h` is vendored from
[mengangs/ipadn](https://github.com/mengangs/ipadn) (GPL-2.0-or-later).
Upstream file hashes at import: C blob `e68bbbc3d22f21ce53df936a5df36e31a245669c`,
header blob `aaa012b8e22216999c82b5d2c82e4dcc131c8d12`.
License text: `third_party/iPadN-GPL-2.0.txt`.
The `GroupFairPlay.m` adapter connects this engine to GDecrypted's pipeline (adapted from original Crumb).
Publication of binary releases remains subject to review of the combined
GPL and unrelated third-party redistribution permissions described below.



The App Store protocol/state flow in `MapleSyrup/SAPKit` is adapted from
[majd/ipatool](https://github.com/majd/ipatool) (MIT). The iPadN WebKit/WASM
service now handles request SAP signatures and KBSync. A small local Go
c-archive in `MapleSyrup/NativeIPA` handles only IPA inspection and streaming
packaging, with no legacy Unicorn/TCI SAP emulation.
Redistribution rights for the separate iPadN SAPRuntime remain unresolved
as described above.

## ipatool MIT notice

MIT License

Copyright (c) 2021 Majd Alfhaily

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## WaffleStore and future runtime work

At the original revision `d508e532e5b40d6470bab003a6cc0026d1ca7c75`, the
WaffleStore tree has no LICENSE/COPYING file granting redistribution rights.
Public source visibility alone is not an MIT license. Existing Mineek,
PancakeStore, jailbreak.party, Skadz and nxtcoreee3 attributions are retained.
Public redistribution of a modified binary needs clarification from the
relevant upstream rightsholders; this work does not grant those rights.


The existing SwiftPM dependencies retain their upstream notices. See the [dependency inventory](#dependency-inventory) for PartyUI, Zip, Telegraph, CocoaAsyncSocket and HTTPParserC.
The IPA package library uses Go and howett.net/plist; the build preserves
module notices and package corresponding sources. Third-party code and
redistribution permissions still require review before releasing binaries.
Apple CommerceKit/CoreFP/StoreAgent binaries have their
own proprietary terms; downloading them from Apple does not grant a right to
bundle them in a redistributed IPA. No such binaries have been copied here.

## Native signing pipeline

- Legacy locked dependency jkcoxson/idevice: MIT, pinned to 89702099f4d7552f704f93b4526756abda319ceb; the pairing and transport implementation has been removed.
- apple-codesign-quick 0.1.0 (Dadoum/apple-crates): LGPL-2.1-or-later.
  Corresponding modified source is in NativeDevice/vendor/apple-codesign-quick,
  including COPYING.LESSER and GDECRYPTED_CHANGES.md. The change prevents re-signing
  of EmbeddedPayload dylibs. NativeDevice/Cargo.lock and build scripts permit
  rebuilding/relinking; CI provides the corresponding source archive.
- p12-keystore and other native dependencies retain their manifest licenses and
  exact locked versions. No FairPlayed source code is copied. Its public
  documentation informed the independent installed-resource experiment.


## ZIPFoundation MIT notice

ZIPFoundation 0.9.20 (https://github.com/weichsel/ZIPFoundation)

MIT License

Copyright (c) 2017-2025 Thomas Zoechling (https://www.peakstep.com)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Dependency inventory

<details>
<summary>Swift, Go and Rust packages, pinned versions and external components</summary>

<!-- inventory:start -->

## SwiftPM: six locally vendored packages

| Name | Upstream | Exact commit | License | Local path |
|---|---|---|---|---|
| PartyUI | https://github.com/jailbreakdotparty/PartyUI | a253b3541cf0a310637a871f24959eccfebf298e | MIT | Vendor/Swift/PartyUI |
| Telegraph | https://github.com/Building42/Telegraph | f56b6726195e271fea397b7dd11c4adc36d5a32d | MIT | Vendor/Swift/Telegraph |
| Zip | https://github.com/marmelroy/Zip | 67fa55813b9e7b3b9acee9c0ae501def28746d76 | MIT | Vendor/Swift/Zip |
| ZIPFoundation | https://github.com/weichsel/ZIPFoundation | 86fc841708997c5bce8545e23845125f4eb28493 | MIT | Vendor/Swift/ZIPFoundation |
| CocoaAsyncSocket | https://github.com/robbiehanson/CocoaAsyncSocket | dbdc00669c1ced63b27c3c5f052ee4d28f10150c | BSD/Public domain | Vendor/Swift/CocoaAsyncSocket |
| HTTPParserC | https://github.com/Building42/HTTPParserC | a32b391977a17c30fceec0f38933a359dfdaf112 | MIT | Vendor/Swift/HTTPParserC |

Xcode direct package references and Telegraph transitive references are local.
MapleSyrup/SAPKit contains local code adapted from ipatool (MIT).

## Go

howett.net/plist v1.0.0 is vendored in MapleSyrup/NativeIPA/vendor.
The upstream module checksums remain in go.sum.

## Rust: complete versioned Cargo.lock inventory

The pinned crates.io and Git package source snapshots are under Vendor/Rust.
Cargo uses .cargo/config.toml to resolve those sources locally.
The modified apple-codesign-quick is already separately in NativeDevice/vendor.
Cargo.lock contains 284 package records.

| Package | Version | Source category |
|---|---|---|
| adler2 | 2.0.1 | crates.io |
| aead | 0.5.2 | crates.io |
| aead | 0.6.1 | crates.io |
| aes | 0.8.4 | crates.io |
| aes | 0.9.4 | crates.io |
| aes-gcm | 0.10.3 | crates.io |
| aes-gcm | 0.11.1 | crates.io |
| anyhow | 1.0.104 | crates.io |
| apple-codesign-quick | 0.1.0 | Local/path |
| arbitrary | 1.5.0 | crates.io |
| asn1-rs | 0.7.2 | crates.io |
| asn1-rs-derive | 0.6.0 | crates.io |
| asn1-rs-impl | 0.2.0 | crates.io |
| async-compression | 0.4.52 | crates.io |
| async-stream | 0.3.6 | crates.io |
| async-stream-impl | 0.3.6 | crates.io |
| async_zip | 0.0.18 | crates.io |
| autocfg | 1.5.1 | crates.io |
| base16ct | 0.2.0 | crates.io |
| base64 | 0.21.7 | crates.io |
| base64 | 0.22.1 | crates.io |
| base64 | 0.23.1 | crates.io |
| base64ct | 1.8.3 | crates.io |
| bitflags | 2.13.2 | crates.io |
| block-buffer | 0.10.4 | crates.io |
| block-buffer | 0.12.1 | crates.io |
| block-padding | 0.3.3 | crates.io |
| block-padding | 0.4.2 | crates.io |
| bumpalo | 3.20.3 | crates.io |
| byteorder | 1.5.0 | crates.io |
| bytes | 1.12.1 | crates.io |
| cbc | 0.1.2 | crates.io |
| cbc | 0.2.1 | crates.io |
| cc | 1.11.0 | crates.io |
| cfg-if | 1.0.5 | crates.io |
| chacha20 | 0.10.2 | crates.io |
| chacha20 | 0.9.1 | crates.io |
| chacha20poly1305 | 0.10.1 | crates.io |
| chrono | 0.4.45 | crates.io |
| cipher | 0.4.4 | crates.io |
| cipher | 0.5.2 | crates.io |
| cmov | 0.5.4 | crates.io |
| cms | 0.2.3 | crates.io |
| cms | 0.3.0-pre.1 | crates.io |
| compression-codecs | 0.4.47 | crates.io |
| compression-core | 0.4.34 | crates.io |
| const-oid | 0.10.2 | crates.io |
| const-oid | 0.9.6 | crates.io |
| cpubits | 0.1.1 | crates.io |
| cpufeatures | 0.2.17 | crates.io |
| cpufeatures | 0.3.1 | crates.io |
| crc32fast | 1.5.4 | crates.io |
| crossbeam-deque | 0.8.8 | crates.io |
| crossbeam-epoch | 0.9.21 | crates.io |
| crossbeam-utils | 0.8.23 | crates.io |
| crypto-bigint | 0.5.5 | crates.io |
| crypto-common | 0.1.7 | crates.io |
| crypto-common | 0.2.2 | crates.io |
| ctr | 0.10.1 | crates.io |
| ctr | 0.9.2 | crates.io |
| ctutils | 0.4.8 | crates.io |
| curve25519-dalek | 4.1.3 | crates.io |
| curve25519-dalek-derive | 0.1.1 | crates.io |
| data-encoding | 2.11.1 | crates.io |
| der | 0.7.10 | crates.io |
| der | 0.8.3 | crates.io |
| der-parser | 10.0.0 | crates.io |
| der_derive | 0.7.3 | crates.io |
| der_derive | 0.8.0 | crates.io |
| deranged | 0.5.9 | crates.io |
| derive_arbitrary | 1.5.0 | crates.io |
| des | 0.9.0 | crates.io |
| digest | 0.10.7 | crates.io |
| digest | 0.11.3 | crates.io |
| displaydoc | 0.2.7 | crates.io |
| ecdsa | 0.16.9 | crates.io |
| ed25519 | 2.2.3 | crates.io |
| ed25519-dalek | 2.2.0 | crates.io |
| either | 1.19.0 | crates.io |
| elliptic-curve | 0.13.8 | crates.io |
| equivalent | 1.0.3 | crates.io |
| fastrand | 2.5.0 | crates.io |
| ff | 0.13.1 | crates.io |
| fiat-crypto | 0.2.9 | crates.io |
| find-msvc-tools | 0.1.15 | crates.io |
| flagset | 0.4.7 | crates.io |
| flate2 | 1.1.10 | crates.io |
| futures | 0.3.34 | crates.io |
| futures-channel | 0.3.34 | crates.io |
| futures-core | 0.3.34 | crates.io |
| futures-executor | 0.3.34 | crates.io |
| futures-io | 0.3.34 | crates.io |
| futures-lite | 2.6.1 | crates.io |
| futures-macro | 0.3.34 | crates.io |
| futures-sink | 0.3.34 | crates.io |
| futures-task | 0.3.34 | crates.io |
| futures-util | 0.3.34 | crates.io |
| gdecrypted-device | 0.1.0 | Local/path |
| generic-array | 0.14.7 | crates.io |
| getrandom | 0.2.17 | crates.io |
| getrandom | 0.3.4 | crates.io |
| getrandom | 0.4.3 | crates.io |
| ghash | 0.5.1 | crates.io |
| ghash | 0.6.0 | crates.io |
| group | 0.13.0 | crates.io |
| hashbrown | 0.17.1 | crates.io |
| hex | 0.4.3 | crates.io |
| hkdf | 0.12.4 | crates.io |
| hmac | 0.12.1 | crates.io |
| hmac | 0.13.0 | crates.io |
| hybrid-array | 0.4.15 | crates.io |
| idevice | 0.1.68 | Pinned Git |
| idevice-srp | 0.6.0 | crates.io |
| indexmap | 2.14.2 | crates.io |
| inout | 0.1.4 | crates.io |
| inout | 0.2.5 | crates.io |
| itoa | 1.0.18 | crates.io |
| jktcp | 0.1.8 | crates.io |
| js-sys | 0.3.107 | crates.io |
| keccak | 0.1.6 | crates.io |
| lazy_static | 1.5.1 | crates.io |
| libc | 0.2.191 | crates.io |
| libm | 0.2.16 | crates.io |
| lock_api | 0.4.14 | crates.io |
| log | 0.4.35 | crates.io |
| md-5 | 0.10.6 | crates.io |
| memchr | 2.8.3 | crates.io |
| memmap2 | 0.9.12 | crates.io |
| minimal-lexical | 0.2.1 | crates.io |
| miniz_oxide | 0.9.1 | crates.io |
| mio | 1.2.4 | crates.io |
| nom | 7.1.3 | crates.io |
| ns-keyed-archive | 0.1.5 | crates.io |
| nskeyedarchiver_converter | 0.1.3 | crates.io |
| num-bigint | 0.4.8 | crates.io |
| num-bigint-dig | 0.8.6 | crates.io |
| num-conv | 0.2.2 | crates.io |
| num-integer | 0.1.47 | crates.io |
| num-iter | 0.1.46 | crates.io |
| num-traits | 0.2.19 | crates.io |
| oid-registry | 0.8.1 | crates.io |
| once_cell | 1.21.4 | crates.io |
| opaque-debug | 0.3.1 | crates.io |
| p12-keystore | 0.4.1 | crates.io |
| p256 | 0.13.2 | crates.io |
| p384 | 0.13.1 | crates.io |
| parking | 2.2.1 | crates.io |
| parking_lot | 0.12.5 | crates.io |
| parking_lot_core | 0.9.12 | crates.io |
| paste | 1.0.15 | crates.io |
| pbkdf2 | 0.13.0 | crates.io |
| pem-rfc7468 | 0.7.0 | crates.io |
| pem-rfc7468 | 1.0.0 | crates.io |
| pin-project | 1.1.13 | crates.io |
| pin-project-internal | 1.1.13 | crates.io |
| pin-project-lite | 0.2.17 | crates.io |
| pin-utils | 0.1.1 | crates.io |
| pkcs1 | 0.7.5 | crates.io |
| pkcs12 | 0.2.0-pre.0 | crates.io |
| pkcs5 | 0.7.1 | crates.io |
| pkcs5 | 0.8.1 | crates.io |
| pkcs8 | 0.10.2 | crates.io |
| pkcs8 | 0.11.0 | crates.io |
| plist | 1.10.3 | crates.io |
| plist-macro | 0.1.6 | crates.io |
| poly1305 | 0.8.0 | crates.io |
| polyval | 0.6.2 | crates.io |
| polyval | 0.7.3 | crates.io |
| powerfmt | 0.2.1 | crates.io |
| ppv-lite86 | 0.2.21 | crates.io |
| primeorder | 0.13.6 | crates.io |
| proc-macro2 | 1.0.107 | crates.io |
| quick-xml | 0.42.0 | crates.io |
| quote | 1.0.47 | crates.io |
| r-efi | 5.3.0 | crates.io |
| r-efi | 6.0.0 | crates.io |
| rand | 0.10.3 | crates.io |
| rand | 0.8.8 | crates.io |
| rand | 0.9.5 | crates.io |
| rand_chacha | 0.3.1 | crates.io |
| rand_chacha | 0.9.0 | crates.io |
| rand_core | 0.10.1 | crates.io |
| rand_core | 0.6.4 | crates.io |
| rand_core | 0.9.5 | crates.io |
| rayon | 1.12.0 | crates.io |
| rayon-core | 1.13.0 | crates.io |
| rc2 | 0.9.0 | crates.io |
| redox_syscall | 0.5.18 | crates.io |
| rfc6979 | 0.4.0 | crates.io |
| ring | 0.17.14 | crates.io |
| rsa | 0.9.10 | crates.io |
| rustc_version | 0.4.1 | crates.io |
| rusticata-macros | 4.1.0 | crates.io |
| rustls | 0.23.46 | crates.io |
| rustls-pki-types | 1.15.1 | crates.io |
| rustls-rustcrypto | 0.0.2-alpha | crates.io |
| rustls-webpki | 0.102.8 | crates.io |
| rustls-webpki | 0.103.16 | crates.io |
| rustversion | 1.0.23 | crates.io |
| salsa20 | 0.11.0 | crates.io |
| same-file | 1.0.6 | crates.io |
| scopeguard | 1.2.0 | crates.io |
| scrypt | 0.12.0 | crates.io |
| sec1 | 0.7.3 | crates.io |
| semver | 1.0.28 | crates.io |
| serde | 1.0.229 | crates.io |
| serde_core | 1.0.229 | crates.io |
| serde_derive | 1.0.229 | crates.io |
| serde_json | 1.0.154 | crates.io |
| sha1 | 0.10.7 | crates.io |
| sha1 | 0.11.0 | crates.io |
| sha2 | 0.10.9 | crates.io |
| sha2 | 0.11.1 | crates.io |
| sha3 | 0.10.9 | crates.io |
| shlex | 2.0.1 | crates.io |
| signature | 2.2.0 | crates.io |
| simd-adler32 | 0.3.10 | crates.io |
| siphasher | 1.0.4 | crates.io |
| slab | 0.4.12 | crates.io |
| smallvec | 1.16.4 | crates.io |
| socket2 | 0.6.5 | crates.io |
| spin | 0.9.9 | crates.io |
| spki | 0.7.3 | crates.io |
| spki | 0.8.1 | crates.io |
| subtle | 2.6.1 | crates.io |
| syn | 2.0.119 | crates.io |
| syn | 3.0.9 | crates.io |
| synstructure | 0.13.2 | crates.io |
| thiserror | 2.0.21 | crates.io |
| thiserror-impl | 2.0.21 | crates.io |
| time | 0.3.55 | crates.io |
| time-core | 0.1.9 | crates.io |
| time-macros | 0.2.32 | crates.io |
| tls_codec | 0.4.2 | crates.io |
| tls_codec_derive | 0.4.2 | crates.io |
| tokio | 1.54.1 | crates.io |
| tokio-macros | 2.7.2 | crates.io |
| tokio-rustls | 0.26.6 | crates.io |
| tokio-util | 0.7.20 | crates.io |
| tracing | 0.1.44 | crates.io |
| tracing-attributes | 0.1.31 | crates.io |
| tracing-core | 0.1.36 | crates.io |
| typenum | 1.20.1 | crates.io |
| unicode-ident | 1.0.27 | crates.io |
| universal-hash | 0.5.1 | crates.io |
| universal-hash | 0.6.1 | crates.io |
| untrusted | 0.9.0 | crates.io |
| uuid | 1.29.0 | crates.io |
| version_check | 0.9.5 | crates.io |
| walkdir | 2.5.0 | crates.io |
| wasi | 0.11.1+wasi-snapshot-preview1 | crates.io |
| wasip2 | 1.0.4+wasi-0.2.12 | crates.io |
| wasm-bindgen | 0.2.130 | crates.io |
| wasm-bindgen-futures | 0.4.80 | crates.io |
| wasm-bindgen-macro | 0.2.130 | crates.io |
| wasm-bindgen-macro-support | 0.2.130 | crates.io |
| wasm-bindgen-shared | 0.2.130 | crates.io |
| wasmtimer | 0.4.3 | crates.io |
| winapi-util | 0.1.11 | crates.io |
| windows-link | 0.2.1 | crates.io |
| windows-sys | 0.52.0 | crates.io |
| windows-sys | 0.61.2 | crates.io |
| windows-targets | 0.52.6 | crates.io |
| windows_aarch64_gnullvm | 0.52.6 | crates.io |
| windows_aarch64_msvc | 0.52.6 | crates.io |
| windows_i686_gnu | 0.52.6 | crates.io |
| windows_i686_gnullvm | 0.52.6 | crates.io |
| windows_i686_msvc | 0.52.6 | crates.io |
| windows_x86_64_gnu | 0.52.6 | crates.io |
| windows_x86_64_gnullvm | 0.52.6 | crates.io |
| windows_x86_64_msvc | 0.52.6 | crates.io |
| wit-bindgen | 0.57.1 | crates.io |
| x25519-dalek | 2.0.1 | crates.io |
| x509-cert | 0.2.5 | crates.io |
| x509-cert | 0.3.0 | crates.io |
| x509-parser | 0.18.1 | crates.io |
| zerocopy | 0.8.63 | crates.io |
| zerocopy-derive | 0.8.63 | crates.io |
| zeroize | 1.9.1 | crates.io |
| zeroize_derive | 1.5.0 | crates.io |
| zip | 2.6.1 | crates.io |
| zlib-rs | 0.6.8 | crates.io |
| zmij | 1.0.23 | crates.io |
| zopfli | 0.8.4 | crates.io |

## Already included code and binaries

- MapleSyrup/SAPKit: local Apple Store protocol implementation adapted from ipatool (MIT).
- GDecrypted/Device/FairPlayCore.c and .h: iPadN-based GPL-2.0-or-later source.
- NativeDevice/vendor/apple-codesign-quick: modified LGPL-2.1-or-later source.
- EmbeddedLibraries/FilePickerFix.dylib: prebuilt local binary; original source/provenance requires verification.

## Not legally or technically self-hosted

- iPadN SAPRuntime nine-file bundle is still fetched at build preparation time.
- Its libCoreADI.so and libstoreservicescore.so have unresolved redistribution rights.
  Those restricted files have NOT been copied into this public repository.
- Apple ID, App Store catalog/purchases, CDN, signing/provisioning and FairPlay services remain Apple-controlled.
- Apple iOS SDK and Xcode, Swift/Go/Rust toolchains and GitHub Actions runners/actions are external tooling.
- Linked platform frameworks and zlib come from the Apple SDK, not our app repository.

## Licensing / safety

Preserve source licenses and upstream notices.
Source snapshots do not confer ownership or unrestricted redistribution rights.
Public IPA distribution requires resolving inherited upstream and SAPRuntime license concerns.

<!-- inventory:end -->

## Offline source enforcement

- Rust: the repository Cargo source replacement is offline, and device-native script uses the offline flag.
- Go: the native IPA packaging script uses -mod=vendor for build and dependency metadata.
- Swift: Xcode packages are local, including Telegraph transitive packages.
- The Apple/iPadN runtime exception and Apple toolchain/services remain external as above.

</details>
