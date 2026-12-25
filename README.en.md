<p align="center"><img src="panekit-logo.jpg" width="128" alt="PaneKit Logo" /></p>

<h1 align="center">PaneKit</h1>

<p align="center"><a href="README.md">简体中文</a> | <strong>English</strong> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a></p>
<p align="center"><strong>One window for your AI workspaces.</strong></p>
<p align="center">Multi-account management · Separate sign-in sessions · Native iOS window experience</p>
<p align="center"><img alt="Version" src="https://img.shields.io/badge/PaneKit-V2.8.9-4c76ad"> <img alt="Platform" src="https://img.shields.io/badge/iOS-16%2B-black"> <img alt="License" src="https://img.shields.io/badge/License-Apache%202.0-blue"></p>

## Why PaneKit?

Switching among multiple AI services or multiple accounts you own often interrupts your work. PaneKit separates account workspaces and brings their management, switching, backup and collaboration together in a mobile iOS interface.

## Key features

| Feature | Experience |
| --- | --- |
| **Separate account sessions** | Independent WKWebView website-data stores keep supported accounts signed in without repeatedly signing out to switch. |
| **Interactive account switching** | Swipe from the right edge and drag the switcher with your finger; filter accounts by platform and select your workspace. |
| **Full-screen workspaces** | Websites open directly without a permanent top toolbar. A floating control provides Back, Reload and Switch. |
| **Native Liquid Glass** | System material on supported UIKit versions, light/dark appearance and compatible rendering on older systems. |
| **Account customization** | Choose an avatar or upload your own, reorder by dragging, and use consistent display order in the switcher. |
| **Encrypted backup and restore** | Export and import account backups with a passphrase; account identifiers are used to skip duplicates. |
| **Usage dashboard** | Inspect quotas and refresh supported accounts; keep usage details out of everyday screens. |
| **Multi-AI collaboration** | Group chats, parallel/other collaboration modes, templates and external API/CLI integrations where supported. |
| **Four interface languages** | Simplified Chinese, English, Japanese, Korean; choose on first launch or in Settings. |

## Real iPhone screenshots

Actual device screenshots from V2.8.8 (English UI; account display information has been sanitized).

| Accounts | Swipe-to-switch | Usage dashboard |
| :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/accounts.png" width="242" alt="Account management" /> | <img src="docs/screenshots/panekit-ios/switch-accounts.jpg" width="242" alt="Account switcher" /> | <img src="docs/screenshots/panekit-ios/usage-dashboard.png" width="242" alt="Usage dashboard" /> |
| Add account | Full-screen window | Window quick controls |
| <img src="docs/screenshots/panekit-ios/add-account.png" width="242" alt="Add account" /> | <img src="docs/screenshots/panekit-ios/window.png" width="242" alt="Full-screen window" /> | <img src="docs/screenshots/panekit-ios/window-controls.png" width="242" alt="Expanded floating window controls" /> |
| Multi-AI group chat | Settings | — |
| <img src="docs/screenshots/panekit-ios/group-chat.png" width="242" alt="Parallel multi-AI collaboration" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="242" alt="Settings" /> | |
### Four interface languages

Choose Simplified Chinese, English, Japanese or Korean at first launch, or change the language anytime in Settings. These actual iPhone screenshots show the same Settings page in all four languages.

| 简体中文 | English | 日本語 | 한국어 |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/settings-zh.png" width="180" alt="Simplified Chinese settings" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="180" alt="English settings" /> | <img src="docs/screenshots/panekit-ios/settings-ja.png" width="180" alt="Japanese settings" /> | <img src="docs/screenshots/panekit-ios/settings-ko.png" width="180" alt="Korean settings" /> |

## Supported accounts and services

The enabled iOS provider chooser includes Muse, Hark, Cue, Xiaodou, Dot and Perplexity. Perplexity is supported as an isolated web account; its quota is not included in the dashboard yet. Custom websites and OpenAI-compatible APIs/CLI members are also available where supported. Third-party service policies determine sign-in and quota functionality. PaneKit does not supply additional accounts, memberships, or usage quota.

## Getting started

1. On **Accounts**, tap **+**, select a provider and sign into an account you are authorized to use.
2. Open **Window**, then swipe from the right edge to switch accounts.
3. Customize account avatars or long-press to reorder. Open **Settings → Account backup** to export an encrypted backup and store it securely outside the app.

> Backups may contain sensitive sign-in data. Protect the passphrase and file; never upload actual credentials, Cookies, tokens or backups to GitHub. Some providers may require re-authentication.

## Installation and compatibility

- Current version: **V2.8.9**. Check [GitHub Releases](https://github.com/lejianshidai/PaneKit/releases) for published packages.
- iPhone ARM64, deployment target iOS 16 or later. Native glass and certain persistent account-storage features require the corresponding supported iOS version.
- The IPA is unsigned and requires your own legitimate signing method. It is not an App Store release.
- The IPA has passed build and integrity checks. Individual provider flows and device-specific behavior may still require testing.

## V2.8.9 highlights

- Synchronized group avatars, custom personal name and photo.
- Accurate Muse remaining tokens and progress bars; cleaner expiry information.
- Improved cloud browser preview, touch and keyboard; soft account drawer edge with finger-tracked blur.
- Settings update badge and latest-version label.
- [V2.8.9 release notes and IPA download](https://github.com/lejianshidai/PaneKit/releases/tag/v2.8.9).

## V2.8.8 highlights

- Four interface languages, first-launch language selection and a Settings shortcut.
- Interactive account switcher with drag, snap and cancel.
- Six enabled providers, custom avatars, and clearer usage and backup pages.
- Improved mobile browser interaction, takeover toolbar layout, keyboard and small-screen form fitting.
- In-app release notes and update checking. Download an available IPA, back up accounts, then overlay-install using the same signing identity and bundle identifier; unsigned IPA silent installation is not supported.

## Development and build

PaneKit is based on Tauri, TypeScript, Rust and Swift/UIKit/WebKit. `scripts/build-ios-ipa.sh` builds an unsigned ARM64 iOS IPA using macOS, Xcode, Node.js and Rust. Verify bundle metadata and SHA-256 before delivery.

See the [upstream project](https://github.com/ldjx7/multi-agent-account-manager) and its pinned [source commit](https://github.com/ldjx7/multi-agent-account-manager/commit/c34fa71f1afbf6fddc6d0edad078e15e9cf360df).

## Privacy and security

Session separation is not anonymity and does not bypass third-party platform restrictions. Only use accounts authorized for your access. Do not commit credentials, Cookies, API keys or backup secrets.

## Original author, license and credits

**PaneKit is an independent iOS adaptation of the GitHub open-source project [Multi-Agent Account Manager (叠号)](https://github.com/ldjx7/multi-agent-account-manager) by its original author [ldjx7](https://github.com/ldjx7).** Thanks to the original author and all upstream contributors. The Apache-2.0 license, copyright notices and original attribution are preserved. Third-party service names and trademarks belong to their respective owners; PaneKit is not their official client.

[Apache-2.0 License](LICENSE)
