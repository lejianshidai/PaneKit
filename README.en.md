<p align="center">
  <img src="panekit-logo.jpg" width="128" alt="PaneKit Logo" />
</p>

<h1 align="center">PaneKit</h1>

<p align="center"><a href="README.md">简体中文</a> · <strong>English</strong></p>

<p align="center"><strong>One window. Your AI workspaces, organized.</strong></p>
<p align="center">Multi-account AI management · Isolated sign-in sessions · Native iOS window experience</p>
<p align="center"><img alt="Version" src="https://img.shields.io/badge/PaneKit-V2.7-4c76ad"> <img alt="Platform" src="https://img.shields.io/badge/iOS-16%2B-black"> <img alt="License" src="https://img.shields.io/badge/License-Apache%202.0-blue"></p>

<p align="center"><a href="https://github.com/lejianshidai/PaneKit/releases">View releases and download IPA</a></p>

## Why PaneKit?

Switching between multiple AI platforms and your own accounts can interrupt your work with repeated sign-ins, sign-outs, and page reloads. PaneKit gives each account its own workspace and makes switching, organizing, and backing up accounts feel natural on iOS.

## Highlights

| Feature | Experience |
| --- | --- |
| **Isolated account windows** | Each account maintains its own website data and session using iOS WKWebView, so switching accounts does not require repeated sign-outs. |
| **Swipe to switch** | Open the unified account switcher from the side of a window, filter by platform, and tap an account to enter its workspace. |
| **Full-screen workspace** | Work directly in a native web window without a permanent top toolbar. A floating control provides refresh and back actions. |
| **Native Liquid Glass** | System-material glass controls, sidebar, and window transitions adapt to light and dark appearance, with fallback styling on older systems. |
| **Organize your accounts** | Group by platform and long-press to reorder. Account lists and the switcher share the same ordering. |
| **Encrypted account backup and batch restore** | Export all accounts to a password-protected .maam file and restore them in batches after reinstalling. Existing account IDs are skipped rather than overwritten. |
| **Focused workspace** | Accounts, Windows, and Settings have dedicated entry points. Quota details live on a separate dashboard. |
| **Multi-AI collaboration** | Retains upstream chat, collaboration, usage checks, proxy configuration, sync, and shortcuts. Availability depends on each service. |

## Supported services

Includes integrations for Muse, Hark, Cue, Doubao (Xiaodou), ChatGPT / Dot, Gemini, custom websites, OpenAI-compatible APIs, and CLI agents. Use accounts you are authorized to access. Sign-in and quota features depend on each provider's policies and capabilities. PaneKit does not supply third-party accounts, memberships, or additional usage allowances.

## Get started

1. Open **Accounts**, choose a platform, add your own account, and sign in.
2. Open **Windows** to use the account directly. Swipe to reveal the account switcher, filter by platform, and tap to switch.
3. Long-press account cards to reorder. Go to **Settings → Account backup**, choose a backup password of at least eight characters, export your accounts, and store the backup outside the app (for example, in iCloud Drive).

> Backups may contain sensitive sign-in information. Protect both the password and file, and only import trusted backups. Never upload real accounts, cookies, tokens, or backup files to GitHub. Some sessions may require signing in again because of expiration or provider security policies.

## Installation and compatibility

- Current project release: **PaneKit V2.7** (iOS-focused edition).
- Package: `PaneKit-V2.7-Unsigned.ipa`, iPhone ARM64, deployment target iOS 16 or later. Native glass effects require the corresponding UIKit APIs.
- The IPA is unsigned. Install it using your own legitimate signing method. This is not an App Store release.
- The build and package integrity have been verified; not every device and third-party platform has been tested.

## What's new in V2.7

- Account management and the switcher now have platform categories and synchronized ordering.
- Window-switch loading and glass transitions reduce white flashes.
- Long-press to reorder accounts, synchronized with the switcher.
- Dedicated encrypted account backup with batch restore.
- Streamlined settings, quota dashboard, and common tools.

## Development and build

PaneKit uses Tauri, TypeScript, Rust, Swift, UIKit, and WebKit. This repository includes the complete source with V2.7 changes. The manual GitHub Actions workflow uses macOS, Xcode 26.2, Node.js 22, and Rust stable. The build script, `scripts/build-ios-ipa.sh`, produces an unsigned iOS ARM64 IPA and verifies the package and SHA-256 checksum.

See the [upstream project](https://github.com/ldjx7/multi-agent-account-manager). PaneKit builds on upstream commit [c34fa71](https://github.com/ldjx7/multi-agent-account-manager/commit/c34fa71f1afbf6fddc6d0edad078e15e9cf360df).

## Privacy and security

Account isolation does not provide anonymity or bypass third-party service restrictions. Accounts, authentication, and quotas are still governed by the relevant providers. Do not use the app to circumvent service rules. Never commit passwords, cookies, API keys, or backup passwords to the repository.

## Original author and credits

PaneKit **is a modified edition of [Multi-Agent Account Manager (叠号)](https://github.com/ldjx7/multi-agent-account-manager), an open-source GitHub project by [ldjx7](https://github.com/ldjx7)**. PaneKit independently improves the iOS mobile interface, window interactions, and account management experience.

Many thanks to the original author and all upstream contributors for their excellent open-source foundation. PaneKit retains the upstream Apache-2.0 license, copyright notices, and authorship attribution.

- Original author: [github.com/ldjx7](https://github.com/ldjx7)
- Upstream repository: [ldjx7/multi-agent-account-manager](https://github.com/ldjx7/multi-agent-account-manager)
- License: [Apache License 2.0](LICENSE)

Third-party names and trademarks belong to their respective owners. PaneKit is not an official client of those services.
