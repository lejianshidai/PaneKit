<p align="center">
  <img src="panekit-logo.jpg" width="128" alt="PaneKit Logo" />
</p>

<h1 align="center">PaneKit</h1>

<p align="center"><strong>一个窗口，管理你的 AI 工作空间。</strong></p>
<p align="center">AI 多账号管理 · 独立登录空间 · 原生 iOS 窗口体验</p>
<p align="center"><img alt="版本" src="https://img.shields.io/badge/PaneKit-V2.7-4c76ad"> <img alt="平台" src="https://img.shields.io/badge/iOS-16%2B-black"> <img alt="License" src="https://img.shields.io/badge/License-Apache%202.0-blue"></p>

## 为什么选择 PaneKit？

当你同时使用多个 AI 平台，或者同一平台拥有多个自己的账号时，频繁登录、退出和重新打开网页会打断工作。PaneKit 将每个账号变成独立的工作窗口，让切换、整理和备份变得像操作 iOS 原生应用一样自然。

## 特色功能

| 功能 | 体验 |
| --- | --- |
| **真正的多窗口账号隔离** | 基于 iOS WKWebView 为各账号维持独立网站数据与会话，不需要为了切换账号反复退出登录。 |
| **侧滑极速切号** | 打开账号窗口后，从侧边呼出统一切换面板，按平台筛选账号，点击即可进入目标窗口。 |
| **全屏工作空间** | 原生网页窗口直接呈现服务界面；不再用顶部工具条占据空间。浮动控制球提供刷新和返回操作。 |
| **原生 Liquid Glass** | 支持系统材质的透明玻璃控件、侧栏与窗口切换动效，适配系统深浅色；旧系统有兼容表现。 |
| **自由整理账号** | 按平台分类，长按拖动调整账号顺序；切换面板与账号列表使用一致排序。 |
| **加密账号备份与批量恢复** | 用口令导出全部账号至 .maam 文件，重新安装时可批量导入；已有账号按标识跳过，不主动覆盖。 |
| **专注的工作台** | 账号、窗口、设置三大入口，额度集中在专用页面，常用操作更快。 |
| **多 AI 协作工具** | 保留上游的对话、协作、额度查询、代理配置、同步、快捷指令等能力；各平台实际支持范围不同。 |

## 支持的账号与服务

内置 Muse、Hark、Cue、豆包（小豆）、ChatGPT / Dot、Gemini 等平台，以及自定义网站、OpenAI 兼容 API 和 CLI 的相关接入能力。请使用你有权使用的账号，登录与额度能力受各服务实际支持和政策影响。PaneKit 不提供第三方服务账号、额外会员权益或额外额度。

## 三步开始

1. 在 **账号** 中添加自己的账号，选择对应平台并完成登录。
2. 在 **窗口** 中直接使用该账号；侧滑显示账号切换面板，按平台分类、点击切换。
3. 长按账号卡片拖动排序；进入 **设置 → 账号备份**，设定至少 8 位的备份口令，导出全部账号并保存到 App 外（例如 iCloud 云盘）。

> 备份文件可能含敏感登录信息。请妥善保管口令和文件，仅导入可信备份，不要将任何实际账号、Cookie、令牌或备份文件上传到 GitHub。部分平台的登录态可能因安全策略或有效期而无法恢复，需重新登录。

## 安装与兼容

- 当前项目版本：**PaneKit V2.7**（iOS 移动端优化版）。
- 安装包：`PaneKit-V2.7-Unsigned.ipa`，iPhone ARM64，部署目标 iOS 16 及以上；原生玻璃效果需要支持相应 UIKit API 的系统。
- IPA 未签名，需要使用自己的合法签名方式安装。不是 App Store 正式发行版。
- 构建和安装包完整性已验证；尚未完成所有真实设备与所有第三方平台的兼容测试。

## V2.7 更新

- 账号管理与切换面板增加平台分类，统一显示顺序。
- 窗口切换加载与玻璃动效优化，减少加载白闪。
- 长按拖动排序，与切号面板同步。
- 新增专门的加密账号备份入口，支持批量恢复。
- 精简设置界面、额度看板和常用工具布局。

## 开发与构建

本项目基于 Tauri、TypeScript、Rust 和 Swift / UIKit / WebKit。本仓库包含已应用 V2.7 修改的完整源码，GitHub Actions 提供手动构建流程（macOS + Xcode 26.2、Node.js 22、Rust stable）；构建脚本为 `scripts/build-ios-ipa.sh`，编译 iOS ARM64 未签名 IPA，并验证包体和 SHA-256。

参见 [源项目](https://github.com/ldjx7/multi-agent-account-manager)。基于上游固定提交 [c34fa71](https://github.com/ldjx7/multi-agent-account-manager/commit/c34fa71f1afbf6fddc6d0edad078e15e9cf360df) 改造。

## 隐私与安全

PaneKit 的账号隔离不代表匿名或能绕过第三方平台限制；账号访问、认证和额度仍由相应服务决定。请勿利用它绕过服务规则。账号密码、Cookie、API 密钥、备份密钥不应提交到代码仓库。

## 许可证与致谢

基于 [Multi-Agent Account Manager（叠号）](https://github.com/ldjx7/multi-agent-account-manager) 的 Apache-2.0 许可源代码进行独立的 iOS 体验和品牌改造，保留上游作者与许可信息。第三方服务名称、商标属于各自权利人；PaneKit 并非这些服务的官方客户端。


### iOS 版本更新 / iOS updates

设置 → 版本更新可查看本版更新日志、检查 PaneKit GitHub Releases 并下载新版 IPA。自签用户需用相同签名及应用标识覆盖安装，更新前备份账号；不支持静默安装未签名包。

Settings → Version updates displays bundled changelog entries and checks PaneKit Releases. Download the IPA and reinstall over your current app using the same signing identity and bundle ID. Back up accounts first. Unsigned IPAs cannot be silently installed.

For future releases: update `panekit-version.txt` and the bundled changelog; publish a `vX.Y[.Z]` tag with a non-empty asset named `PaneKit-VX.Y[.Z]-Unsigned.ipa` and bilingual release notes. Drafts and releases without the matching IPA are ignored.
