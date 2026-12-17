# Contributing to GDecrypted

Read the [code of conduct](CODE_OF_CONDUCT.md) before participating.

## Report a bug

Search [existing issues](https://github.com/404turkh/GDecrypted/issues) first. Include the app version, device model, OS version, language, steps to reproduce, expected result and actual result. Redact account details and device identifiers. Never share passwords, verification codes, signing keys or provisioning profiles.

## Submit a change

1. Create a branch from `main` and keep each pull request focused on one change.
2. For interface changes, check compact and wide layouts. Include screenshots with personal information removed.
3. For translations, compare the language file with [English](GDecrypted/en.lproj/Localizable.strings). Preserve keys, format placeholders such as `%@` and `%lld`, and escaped line breaks.
4. Explain what you tested and what remains untested. The IPA workflow runs manually.

## Third-party code

Identify the source, revision, license and local changes for new dependencies. Preserve copyright notices and update [third-party notices](THIRD_PARTY_NOTICES.md). Verify redistribution rights before submitting third-party code or binaries.
