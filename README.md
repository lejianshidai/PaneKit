<p align="center">
  <img src="panekit-logo.jpg" width="128" alt="PaneKit Logo" />
</p>

<h1 align="center">PaneKit</h1>

<p align="center"><strong>简体中文</strong> | <a href="README.en.md">English</a> | <a href="README.ja.md">日本語</a> | <a href="README.ko.md">한국어</a></p>

<p align="center"><strong>一个窗口，管理你的 AI 工作空间。</strong></p>
<p align="center">AI 多账号管理 · 独立登录空间 · 原生 iOS 窗口体验</p>
<p align="center"><img alt="版本" src="https://img.shields.io/badge/PaneKit-V2.8.9-4c76ad"> <img alt="平台" src="https://img.shields.io/badge/iOS-16%2B-black"> <img alt="License" src="https://img.shields.io/badge/License-Apache%202.0-blue"></p>

## 为什么选择 PaneKit？

当你同时使用多个 AI 平台，或者同一平台拥有多个自己的账号时，频繁登录、退出和重新打开网页会打断工作。PaneKit 将每个账号变成独立的工作窗口，让切换、整理和备份变得像操作 iOS 原生应用一样自然。

## 特色功能

| 功能 | 体验 |
| --- | --- |
| **真正的多窗口账号隔离** | 基于 iOS WKWebView 为各账号维持独立网站数据与会话，不需要为了切换账号反复退出登录。 |
| **侧滑极速切号** | 打开账号窗口后，从右侧边缘左滑，面板跟随手指位置展开，按平台筛选账号，点击即可进入目标窗口。 |
| **全屏工作空间** | 原生网页窗口直接呈现服务界面；不再用顶部工具条占据空间。浮动控制球提供返回、刷新和切号操作。 |
| **原生 Liquid Glass** | 支持系统材质的透明玻璃控件、侧栏与窗口切换动效，适配系统深浅色；旧系统有兼容表现。 |
| **自由整理账号** | 按平台分类，可选内置头像或自行上传，长按拖动调整账号顺序；切换面板与账号列表使用一致排序。 |
| **加密账号备份与批量恢复** | 用口令导出全部账号至 .maam 文件，重新安装时可批量导入；已有账号按标识跳过，不主动覆盖。 |
| **专注的工作台** | 账号、窗口、设置三大入口，额度集中在专用页面，常用操作更快。 |
| **四语言支持** | 简体中文、英语、日语、韩语；首次启动选择，设置首页也可切换。 |
| **多 AI 协作工具** | 保留上游的对话、协作、额度查询、代理配置、同步、快捷指令等能力；各平台实际支持范围不同。 |

## iPhone 真机界面

以下为 V2.8.8 的真机测试截图（英文界面，账号展示信息已处理）。

| 账号管理 | 侧滑切换 | 额度看板 |
| :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/accounts.png" width="242" alt="账号管理" /> | <img src="docs/screenshots/panekit-ios/switch-accounts.jpg" width="242" alt="侧滑切换账号" /> | <img src="docs/screenshots/panekit-ios/usage-dashboard.png" width="242" alt="额度看板" /> |
| 新增账号 | 全屏窗口 | 窗口快捷操作 |
| <img src="docs/screenshots/panekit-ios/add-account.png" width="242" alt="新增账号" /> | <img src="docs/screenshots/panekit-ios/window.png" width="242" alt="全屏窗口" /> | <img src="docs/screenshots/panekit-ios/window-controls.png" width="242" alt="浮动球展开窗口操作" /> |
| 多 AI 群聊 | 设置首页 | — |
| <img src="docs/screenshots/panekit-ios/group-chat.png" width="242" alt="多 AI 并行群聊" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="242" alt="设置首页" /> | |

### 四语言支持

应用首次启动可选择简体中文、English、日本語、한국어，之后在设置中随时切换。以下为同一设置页面的四语言真机展示。

| 简体中文 | English | 日本語 | 한국어 |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/settings-zh.png" width="180" alt="简体中文设置" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="180" alt="English settings" /> | <img src="docs/screenshots/panekit-ios/settings-ja.png" width="180" alt="日本語設定" /> | <img src="docs/screenshots/panekit-ios/settings-ko.png" width="180" alt="한국어 설정" /> |

## 支持的账号与服务

iOS 新增账号入口提供 Muse、Hark、Cue、小豆、Dot、Perplexity 六个平台，并支持自定义网站、OpenAI 兼容 API 和 CLI 成员等接入。Perplexity 支持独立网页登录，目前尚未纳入额度看板统计。请使用你有权使用的账号，登录与额度能力受各服务实际支持和政策影响。PaneKit 不提供第三方服务账号、额外会员权益或额外额度。

## 三步开始

1. 在 **账号** 中添加自己的账号，选择对应平台并完成登录。
2. 在 **窗口** 中直接使用该账号；侧滑显示账号切换面板，按平台分类、点击切换。
3. 长按账号卡片拖动排序；进入 **设置 → 账号备份**，设定至少 8 位的备份口令，导出全部账号并保存到 App 外（例如 iCloud 云盘）。

> 备份文件可能含敏感登录信息。请妥善保管口令和文件，仅导入可信备份，不要将任何实际账号、Cookie、令牌或备份文件上传到 GitHub。部分平台的登录态可能因安全策略或有效期而无法恢复，需重新登录。

## 安装与兼容

- 当前版本：**PaneKit V2.8.9**（iOS 移动端优化版）；正式发布的安装包请查看 [GitHub Releases](https://github.com/lejianshidai/PaneKit/releases)。
- 测试安装包为未签名 IPA，iPhone ARM64，部署目标 iOS 16 及以上；原生玻璃效果需要支持相应 UIKit API 的系统。
- IPA 未签名，需要使用自己的合法签名方式安装。不是 App Store 正式发行版。
- 构建和安装包完整性已验证；尚未完成所有真实设备与所有第三方平台的兼容测试。

## V2.8.9 更新内容

- 群聊头像同步、个人头像和名字设置。
- Muse 真实剩余词元、准确进度条和有效期显示优化。
- 云端浏览器预览、接管触控和键盘适配；切号侧栏渐隐与跟手虚化。
- 设置新增版本更新红点和新版版本号提示。
- [V2.8.9 发行说明与 IPA 下载](https://github.com/lejianshidai/PaneKit/releases/tag/v2.8.9)。

## V2.8.8 更新内容

- 新增四语言、首次启动语言选择和设置页切换入口。
- 账号管理与切换面板增加平台分类、头像自定义及跟手式侧滑。
- 新增 Perplexity 独立网页登录。
- 窗口切换加载与玻璃动效优化，减少加载白闪。
- 长按拖动排序，与切号面板同步。
- 新增专门的加密账号备份入口，支持批量恢复。
- 精简设置界面、额度看板和常用工具布局。
- 优化内置浏览器触控、接管栏布局、输入键盘与小屏幕表单。

## 开发与构建

本项目基于 Tauri、TypeScript、Rust 和 Swift / UIKit / WebKit。本仓库包含 iOS 移动端优化源码，GitHub Actions 提供手动构建流程（macOS + Xcode 26.2、Node.js 22、Rust stable）；构建脚本为 `scripts/build-ios-ipa.sh`，编译 iOS ARM64 未签名 IPA，并验证包体和 SHA-256。

参见 [源项目](https://github.com/ldjx7/multi-agent-account-manager)。基于上游固定提交 [c34fa71](https://github.com/ldjx7/multi-agent-account-manager/commit/c34fa71f1afbf6fddc6d0edad078e15e9cf360df) 改造。

## 隐私与安全

PaneKit 的账号隔离不代表匿名或能绕过第三方平台限制；账号访问、认证和额度仍由相应服务决定。请勿利用它绕过服务规则。账号密码、Cookie、API 密钥、备份密钥不应提交到代码仓库。

## 原作者与致谢

**PaneKit 基于原作者 [ldjx7](https://github.com/ldjx7) 的 GitHub 开源项目 [Multi-Agent Account Manager（叠号）](https://github.com/ldjx7/multi-agent-account-manager) 修改制作**，主要针对 iOS 移动端进行独立的界面、窗口交互和账号管理体验优化。感谢原作者及所有上游贡献者，保留原项目的 Apache-2.0 许可证、版权声明和作者归属。第三方服务名称、商标属于各自权利人；PaneKit 并非这些服务的官方客户端。


### iOS 版本更新

设置 → 版本更新可查看本版更新日志、检查 PaneKit GitHub Releases 并下载新版 IPA。自签用户需用相同签名及应用标识覆盖安装，更新前备份账号；不支持静默安装未签名包。


[Apache-2.0 许可证](LICENSE)
