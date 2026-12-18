#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ${PLATFORM_NAME:-iphoneos} != iphoneos ]]; then
  echo 'The native IPA package module targets physical arm64 iOS devices. Use the physical-device build configuration.' >&2
  exit 2
fi
out=build/Native
fingerprint=$(
  {
    shasum -a 256 scripts/build-ipa-native.sh GDecrypted/Resources/ThirdPartyNotices.txt
    find MapleSyrup/NativeIPA -type f -exec shasum -a 256 {} + | LC_ALL=C sort
    go version
    xcrun --sdk iphoneos --show-sdk-version
  } | shasum -a 256 | cut -d ' ' -f 1
)

cached() {
  [[ -f "$out/fingerprint" && $(cat "$out/fingerprint") == "$fingerprint" ]] || return 1
  local file
  for file in libGDecryptedIPA.a libGDecryptedIPA.h GoThirdPartyNotices.txt IPATOOL-LICENSE ipatool-ipa-corresponding-source.tar.gz; do
    [[ -s "$out/$file" ]] || return 1
  done
}

if ! cached; then
  bash scripts/build-ipa-native.sh
  printf '%s\n' "$fingerprint" > "$out/fingerprint"
fi
bash scripts/build-device-native.sh
