<p align="center"><img src="panekit-logo.jpg" width="128" alt="PaneKit ロゴ" /></p>

<h1 align="center">PaneKit</h1>

<p align="center"><a href="README.md">简体中文</a> | <a href="README.en.md">English</a> | <strong>日本語</strong> | <a href="README.ko.md">한국어</a></p>
<p align="center"><strong>AI ワークスペースをひとつのウィンドウで管理。</strong></p>
<p align="center">複数アカウント管理 · 独立したログインセッション · iOS ネイティブのウィンドウ体験</p>
<p align="center"><img alt="バージョン" src="https://img.shields.io/badge/PaneKit-V2.8.9-4c76ad"> <img alt="プラットフォーム" src="https://img.shields.io/badge/iOS-16%2B-black"> <img alt="ライセンス" src="https://img.shields.io/badge/License-Apache%202.0-blue"></p>

## PaneKit とは？

複数の AI サービスや自分のアカウントを使い分けると、ログインし直す手間が作業を中断させてしまいます。PaneKit はアカウントごとの作業環境を分離し、管理、切り替え、バックアップ、コラボレーションを iOS の画面にまとめます。

## 主な機能

| 機能 | 特徴 |
| --- | --- |
| **独立したアカウントセッション** | WKWebView の Web サイトデータストアをアカウントごとに分離し、対応アカウントを再ログインせずに切り替えられます。 |
| **指の動きに追従するアカウント切り替え** | 画面右端から左にスワイプすると切り替えパネルが指の動きに合わせて開きます。サービス別に絞り込んで選択できます。 |
| **全画面のワークスペース** | 常設の上部ツールバーを使わずにサイトを表示。フローティングボタンから戻る、再読み込み、アカウント切り替えができます。 |
| **ネイティブ Liquid Glass** | 対応する UIKit ではシステム素材を使用。ライト・ダーク表示と旧 OS 向けの互換表示に対応します。 |
| **アカウントのカスタマイズ** | アバターを選択・アップロードでき、長押ししてドラッグで並べ替えできます。切り替えパネルにも順序を反映します。 |
| **暗号化バックアップと復元** | パスフレーズ付きのバックアップを一括エクスポート・インポートし、アカウント識別子で重複を判定します。 |
| **利用枠ダッシュボード** | 対応サービスの利用枠を確認・更新します。日常画面に利用枠の情報を繰り返し表示しません。 |
| **複数 AI のコラボレーション** | グループチャット、並列などの協力モード、テンプレート、対応する外部 API/CLI メンバーを利用できます。 |
| **4 言語の表示** | 簡体字中国語、英語、日本語、韓国語。初回起動時または設定から選択できます。 |

## iPhone 実機スクリーンショット

V2.8.8 の実機画面です（英語表示、アカウントの表示情報は処理済み）。

| アカウント管理 | アカウント切り替え | 利用枠ダッシュボード |
| :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/accounts.png" width="242" alt="アカウント管理" /> | <img src="docs/screenshots/panekit-ios/switch-accounts.jpg" width="242" alt="アカウント切り替え" /> | <img src="docs/screenshots/panekit-ios/usage-dashboard.png" width="242" alt="利用枠ダッシュボード" /> |
| アカウント追加 | 全画面ウィンドウ | ウィンドウ操作 |
| <img src="docs/screenshots/panekit-ios/add-account.png" width="242" alt="アカウント追加" /> | <img src="docs/screenshots/panekit-ios/window.png" width="242" alt="全画面ウィンドウ" /> | <img src="docs/screenshots/panekit-ios/window-controls.png" width="242" alt="操作メニュー" /> |
| 複数 AI のグループチャット | 設定 | — |
| <img src="docs/screenshots/panekit-ios/group-chat.png" width="242" alt="並列グループチャット" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="242" alt="設定" /> | |

### 4 言語に対応

簡体字中国語・英語・日本語・韓国語を初回起動時に選択でき、あとから設定で変更できます。同じ設定ページの実機画面です。

| 简体中文 | English | 日本語 | 한국어 |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/settings-zh.png" width="180" alt="簡体字中国語の設定" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="180" alt="英語の設定" /> | <img src="docs/screenshots/panekit-ios/settings-ja.png" width="180" alt="日本語の設定" /> | <img src="docs/screenshots/panekit-ios/settings-ko.png" width="180" alt="韓国語の設定" /> |

## 対応アカウント・サービス

iOS のアカウント追加画面では Muse、Hark、Cue、Xiaodou、Dot、Perplexity を選択できます。Perplexity は独立した Web ログインに対応し、現時点ではダッシュボードの利用枠集計に含まれません。カスタムサイトや OpenAI 互換 API/CLI メンバーも対応範囲内で利用できます。ログインや利用枠は各サービスの仕様・ポリシーに従います。PaneKit はアカウント、会員特典、追加利用枠を提供しません。

## 使い始めるには

1. **アカウント** の **+** からサービスを選び、利用権限のあるアカウントでログインします。
2. **ウィンドウ** で利用を開始し、右端からスワイプしてアカウントを切り替えます。
3. アバターを設定し、長押し・ドラッグで並べ替えます。**設定 → アカウントのバックアップ** から暗号化したバックアップをエクスポートし、アプリ外の安全な場所に保存してください。

> バックアップには機密性の高いログイン情報が含まれる場合があります。ファイルとパスフレーズを安全に保管し、実際の認証情報、Cookie、トークン、バックアップを GitHub にアップロードしないでください。一部のサービスでは再ログインが必要です。

## インストールと互換性

- 現在のバージョン：**V2.8.9**。配布パッケージは [GitHub Releases](https://github.com/lejianshidai/PaneKit/releases) を参照してください。
- iPhone ARM64、デプロイメントターゲット iOS 16 以降。ネイティブガラスや一部の永続的なデータストア機能には対応 OS が必要です。
- IPA は未署名です。正規の自己署名方法でインストールしてください。App Store の公式配信ではありません。
- ビルドとパッケージの整合性は確認済みです。端末や各サービスでの実際の動作は追加検証が必要な場合があります。

## V2.8.9 の主な変更

- グループのアバター同期、自分の名前と画像の設定。
- Muse の残りトークンと使用率を正確に表示、有効期限表示の改善。
- クラウドブラウザのプレビュー、タッチ、キーボードと、指に追従する背景ぼかしを改善。
- 設定に更新通知バッジと最新版の番号を表示。
- [V2.8.9 のリリースノートと IPA ダウンロード](https://github.com/lejianshidai/PaneKit/releases/tag/v2.8.9)。

## V2.8.8 の主な変更

- 4 言語、初回起動時の言語選択、設定ページの言語切り替え。
- 指に追従するアカウント切り替え、スナップとキャンセル。
- 6 種類のサービス入口、カスタムアバター、利用枠・バックアップ画面。
- モバイルブラウザーのタッチ操作、操作引き継ぎバー、キーボードと小画面フォームの改善。
- アプリ内で変更履歴と更新を確認できます。更新前にバックアップし、同じ署名 ID とバンドル ID で上書きインストールしてください。未署名 IPA のサイレントインストールには対応していません。

## 開発とビルド

Tauri、TypeScript、Rust、Swift/UIKit/WebKit を使用しています。`scripts/build-ios-ipa.sh` は macOS、Xcode、Node.js、Rust で iOS ARM64 の未署名 IPA を構築します。配布前にバンドルのメタデータと SHA-256 を確認してください。

[上流プロジェクト](https://github.com/ldjx7/multi-agent-account-manager) と [元のコミット](https://github.com/ldjx7/multi-agent-account-manager/commit/c34fa71f1afbf6fddc6d0edad078e15e9cf360df) を参照してください。

## プライバシーと安全性

アカウントセッションの分離は匿名化やサービス制限の回避を意味しません。使用権限のあるアカウントのみ利用してください。認証情報、Cookie、API キー、バックアップの秘密情報はリポジトリにコミットしないでください。

## 原作者・ライセンス・謝辞

**PaneKit は原作者 [ldjx7](https://github.com/ldjx7) の GitHub オープンソースプロジェクト [Multi-Agent Account Manager（叠号）](https://github.com/ldjx7/multi-agent-account-manager) を基に、iOS の操作性とデザインを独自に改良したものです。** 原作者とすべての上流の貢献者に感謝します。Apache-2.0 ライセンス、著作権表示、作者の帰属情報を保持しています。第三者のサービス名・商標はそれぞれの権利者に帰属し、PaneKit は各サービスの公式クライアントではありません。

[Apache-2.0 ライセンス](LICENSE)
