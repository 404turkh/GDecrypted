<p align="center">
  <img src="GDecrypted/Assets/Assets.xcassets/AppIcon.appiconset/Light.png" width="104" alt="GDecrypted app icon">
</p>

<h1 align="center">GDecrypted</h1>

<p align="center">
  <a href="https://github.com/404turkh/GDecrypted/releases/latest"><img alt="Find the IPA in the latest release" src="https://img.shields.io/github/v/release/404turkh/GDecrypted?label=Download_IPA&amp;color=2563EB&amp;style=for-the-badge&amp;logo=apple&amp;logoColor=white"></a>
  <a href="https://github.com/404turkh/GDecrypted/releases"><img alt="Total GitHub release downloads" src="https://img.shields.io/github/downloads/404turkh/GDecrypted/total?style=for-the-badge&amp;label=Downloads&amp;color=238636"></a>
</p>

<p align="center">
  <a href="https://github.com/404turkh/GDecrypted/releases"><img alt="All releases" src="https://img.shields.io/badge/All_releases-334155?style=for-the-badge&amp;logo=git&amp;logoColor=white"></a>
  <a href="#features"><img alt="Features" src="https://img.shields.io/badge/Features-7045C7?style=for-the-badge&amp;logo=swift&amp;logoColor=white"></a>
  <a href="#languages"><img alt="Languages" src="https://img.shields.io/badge/Languages-087E79?style=for-the-badge&amp;logo=googletranslate&amp;logoColor=white"></a>
  <a href="#licenses"><img alt="Licenses" src="https://img.shields.io/badge/Licenses-475569?style=for-the-badge&amp;logo=opensourceinitiative&amp;logoColor=white"></a>
</p>

<p align="center"><strong>iOS &amp; iPadOS 16.4+</strong> · 19 languages · Light &amp; dark mode</p>

**No jailbreak required** to search the App Store, download IPAs, or manage your library on iPhone and iPad.

## Features

- **Download IPAs from the App Store** and choose the latest or an older available version.
- **Search across regions** by app name, link, numeric ID or bundle ID. Compare versions and builds.
- **Sign in with your Apple Account** using two-factor authentication.
- **Manage Normal IPA and Decrypted IPA files** in separate lists. Track downloads, search, export or delete in bulk.
- **Decrypt authorized apps on supported devices**, review signing settings, sign and install.
- **Browse purchases** by name or App ID, filter by regional availability and export the results.
- **Share completed packages over Wi-Fi** with a browser on the same network.
- **Choose from 19 languages**, follow the device language and switch between light and dark mode.

<details>
<summary><strong>App Store and version history</strong></summary>

- **Search** by app name, App Store link, numeric ID or bundle ID. Reopen recent searches or clear the list.
- Browse regional App Store charts and use filters to narrow your search.
- **Explore regional catalogs** without changing your Apple Account region. Apple determines which versions your account can download.
- **Compare releases** using version numbers, build numbers and version IDs when available. Choose the latest release or an older version.

</details>

<details>
<summary><strong>IPA downloads and library</strong></summary>

| Task | What you can do |
| --- | --- |
| Download from the App Store | Save an available IPA to your library or choose to install it after download. |
| Track a transfer | View the download queue. Follow download progress, check verification status or cancel a transfer. |
| Browse your library | Switch between **Decrypted IPA** and **Normal IPA**. Search by name, version or bundle ID. |
| Inspect a file | View app details, version, build and file size. |
| Export | Share eligible IPA files through the iOS share sheet. Encrypted originals stay private. |
| Clean up | Delete one IPA or clear a list. Removing a saved IPA leaves the installed app and its data intact. |

</details>

<details>
<summary><strong>On-device processing and signing</strong></summary>

GDecrypted offers on-device decryption for authorized apps on compatible configurations. The version picker includes encrypted and decrypted downloads, each with an optional installation step. You can also start processing a saved IPA from the library.

- Import a signing certificate, a provisioning profile and additional profiles for app extensions.
- Review the app and its extensions before signing. Check changes to App Groups, Keychain sharing, push notifications and associated domains.
- Sign and install, export a signed IPA or share a signing report.

> [!IMPORTANT]
> Availability depends on your account, device and signing configuration. Decrypted download options require an accessible App Group container. Some capabilities may change after signing. Only process apps you have permission to use and modify.

</details>

<details>
<summary><strong>Wi-Fi transfer</strong></summary>

Open **Account → Wi-Fi transfer** to start sharing. Copy or share the temporary address and open it in a browser on the same Wi-Fi network. The address appears even when there are no eligible packages yet.

Only completed, shareable packages are available for download. Visitors cannot upload or change files. Each session gets a new address. Tap **Stop sharing** to end it, or leave the page. Sharing also stops after 10 minutes of inactivity or repeated invalid requests.

> [!WARNING]
> Transfers use unencrypted HTTP. Use a trusted local network and share the address only with the intended recipient.

</details>

<details>
<summary><strong>Purchases, installed apps and TestFlight</strong></summary>

- In **Purchased**, open the menu to sync purchase history, show apps unavailable in the selected region or export the list as a table.
- Open **Account → Apps on this device → Open Installation Settings** to set up device pairing. Once connected, search installed apps by name or bundle ID and check their versions.
- In **Account → TestFlight**, open a beta invitation with a link or public code. Apple’s TestFlight app handles beta enrollment and installation.
- Tap the account icon on the TestFlight page to switch or reverify a GDecrypted account, open installation settings or check network diagnostics.

</details>

<details>
<summary><strong>Account and preferences</strong></summary>

- Sign in with an Apple Account, confirm two-factor authentication, request another code, switch accounts or sign out.
- Restore a saved session. Signing out keeps downloaded IPAs on the device.
- Use the iPad sidebar or compact navigation. Follow the system appearance or choose light or dark mode.
- Enable App Lock and manage automatic cleanup in Settings. Debug builds also include a console for reviewing, sharing and clearing session diagnostics.

</details>

## Languages

GDecrypted follows your device language when supported and falls back to English. Choose **Settings → Language** to save a preference, or select **System** to follow the device again.

<details>
<summary>View all 19 languages</summary>

English · Türkçe · Español · Français · 中文 · Svenska · Norsk · Deutsch · Русский · العربية · Português (Brasil) · Italiano · 日本語 · 한국어 · Bahasa Indonesia · Tiếng Việt · Українська · Azərbaycanca · فارسی

Arabic and Persian use right-to-left layouts. Some translations are partial.

</details>

## Community

[Report an issue](https://github.com/404turkh/GDecrypted/issues) · [Contributing](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Instagram](https://www.instagram.com/5gokturk/)

## Licenses

The license tabs cover individual dependencies. [GPL-2.0](LICENSE_IPADN) applies to the iPadN code and [LGPL-2.1](LICENSE_APPLE_CODESIGN_QUICK) applies to apple-codesign-quick, each with the option to use later versions. No single license covers the entire repository.

| Component | Terms |
| --- | --- |
| [ipatool](THIRD_PARTY_NOTICES.md#ipatool-mit-notice) · [ZIPFoundation](THIRD_PARTY_NOTICES.md#zipfoundation-mit-notice) | MIT |
| [Telegraph and HTTPParserC](Vendor/Swift) | MIT |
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

Attribution does not grant permission to redistribute these materials. Resolve outstanding rights before distributing affected source or binaries.
