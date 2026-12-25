<p align="center"><img src="panekit-logo.jpg" width="128" alt="PaneKit 로고" /></p>

<h1 align="center">PaneKit</h1>

<p align="center"><a href="README.md">简体中文</a> | <a href="README.en.md">English</a> | <a href="README.ja.md">日本語</a> | <strong>한국어</strong></p>
<p align="center"><strong>하나의 창에서 AI 작업 공간을 관리하세요.</strong></p>
<p align="center">다중 계정 관리 · 독립적인 로그인 세션 · 네이티브 iOS 창 경험</p>
<p align="center"><img alt="버전" src="https://img.shields.io/badge/PaneKit-V2.8.9-4c76ad"> <img alt="플랫폼" src="https://img.shields.io/badge/iOS-16%2B-black"> <img alt="라이선스" src="https://img.shields.io/badge/License-Apache%202.0-blue"></p>

## PaneKit이란?

여러 AI 서비스나 본인의 여러 계정을 사용하면 반복적인 로그인 때문에 작업이 끊길 수 있습니다. PaneKit은 계정별 작업 공간을 분리하고 계정 관리, 전환, 백업, 협업을 iOS 화면에 모아 제공합니다.

## 주요 기능

| 기능 | 특징 |
| --- | --- |
| **독립적인 계정 세션** | WKWebView의 웹사이트 데이터 저장소를 계정별로 분리해 지원되는 계정을 반복적으로 로그아웃하지 않고 전환할 수 있습니다. |
| **손가락을 따라 움직이는 계정 전환** | 화면 오른쪽 가장자리에서 왼쪽으로 밀면 전환 패널이 손가락의 움직임을 따라 열립니다. 서비스별로 필터링해 선택할 수 있습니다. |
| **전체 화면 작업 공간** | 상단 도구 모음 없이 웹사이트를 직접 표시하며 플로팅 버튼에서 뒤로 가기, 새로 고침, 계정 전환을 할 수 있습니다. |
| **네이티브 Liquid Glass** | 지원되는 UIKit 버전의 시스템 소재를 사용하며 밝은/어두운 모드와 이전 OS의 호환 표시를 지원합니다. |
| **계정 맞춤 설정** | 아바타를 선택하거나 업로드하고, 길게 눌러 드래그해 순서를 바꿀 수 있습니다. 전환 패널과 목록의 순서가 일치합니다. |
| **암호화 백업 및 복원** | 암호가 설정된 백업을 일괄 내보내고 가져오며, 계정 식별자로 중복을 판별합니다. |
| **사용량 대시보드** | 지원되는 계정의 사용량을 확인하고 갱신합니다. 일상 화면에 사용량 정보를 반복해서 표시하지 않습니다. |
| **다중 AI 협업** | 그룹 대화, 병렬 등 협업 모드, 템플릿 및 지원되는 외부 API/CLI 멤버를 이용할 수 있습니다. |
| **4개 인터페이스 언어** | 중국어 간체, 영어, 일본어, 한국어. 처음 실행할 때 또는 설정에서 선택할 수 있습니다. |

## iPhone 실제 기기 화면

V2.8.8의 실제 테스트 화면입니다(영어 UI, 계정 표시 정보 처리 완료).

| 계정 관리 | 계정 전환 | 사용량 대시보드 |
| :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/accounts.png" width="242" alt="계정 관리" /> | <img src="docs/screenshots/panekit-ios/switch-accounts.jpg" width="242" alt="계정 전환" /> | <img src="docs/screenshots/panekit-ios/usage-dashboard.png" width="242" alt="사용량 대시보드" /> |
| 계정 추가 | 전체 화면 창 | 창 빠른 제어 |
| <img src="docs/screenshots/panekit-ios/add-account.png" width="242" alt="계정 추가" /> | <img src="docs/screenshots/panekit-ios/window.png" width="242" alt="전체 화면 창" /> | <img src="docs/screenshots/panekit-ios/window-controls.png" width="242" alt="플로팅 버튼 제어" /> |
| 다중 AI 그룹 대화 | 설정 | — |
| <img src="docs/screenshots/panekit-ios/group-chat.png" width="242" alt="병렬 AI 그룹 대화" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="242" alt="설정" /> | |

### 4개 언어 지원

첫 실행 시 중국어 간체, 영어, 일본어, 한국어를 선택하고 설정에서 언제든 변경할 수 있습니다. 다음은 동일한 설정 페이지를 4개 언어로 표시한 실제 기기 화면입니다.

| 简体中文 | English | 日本語 | 한국어 |
| :---: | :---: | :---: |
| <img src="docs/screenshots/panekit-ios/settings-zh.png" width="180" alt="중국어 간체 설정" /> | <img src="docs/screenshots/panekit-ios/settings.png" width="180" alt="영어 설정" /> | <img src="docs/screenshots/panekit-ios/settings-ja.png" width="180" alt="일본어 설정" /> | <img src="docs/screenshots/panekit-ios/settings-ko.png" width="180" alt="한국어 설정" /> |

## 지원 계정 및 서비스

iOS 계정 추가 화면에서 Muse, Hark, Cue, Xiaodou, Dot, Perplexity를 선택할 수 있습니다. Perplexity는 독립적인 웹 로그인으로 지원되며 현재 사용량 대시보드 집계에는 포함되지 않습니다. 사용자 정의 웹사이트와 OpenAI 호환 API/CLI 멤버도 지원 범위 내에서 이용할 수 있습니다. 로그인 및 사용량은 각 서비스의 실제 기능과 정책을 따릅니다. PaneKit은 별도의 계정, 멤버십 또는 추가 사용량을 제공하지 않습니다.

## 시작하기

1. **계정**에서 **+**를 눌러 서비스를 선택하고 사용 권한이 있는 계정으로 로그인합니다.
2. **창**에서 계정을 사용하고 오른쪽 가장자리를 밀어 다른 계정으로 전환합니다.
3. 아바타를 설정하고 길게 눌러 드래그해 순서를 변경합니다. **설정 → 계정 백업**에서 암호화 백업을 내보내 앱 외부의 안전한 장소에 보관하세요.

> 백업에는 민감한 로그인 정보가 포함될 수 있습니다. 암호와 백업 파일을 안전하게 보관하고 실제 인증 정보, 쿠키, 토큰, 백업을 GitHub에 업로드하지 마세요. 일부 서비스는 다시 로그인이 필요할 수 있습니다.

## 설치 및 호환성

- 현재 버전: **V2.8.9**. 공개 설치 패키지는 [GitHub Releases](https://github.com/lejianshidai/PaneKit/releases)에서 확인하세요.
- iPhone ARM64, 배포 대상 iOS 16 이상. 네이티브 글래스 및 일부 영구 저장소 기능에는 해당 기능을 지원하는 iOS 버전이 필요합니다.
- IPA는 미서명 패키지이며 합법적인 자체 서명 방식으로 설치해야 합니다. App Store 공식 배포판이 아닙니다.
- 빌드 및 패키지 무결성을 확인했습니다. 개별 서비스와 실제 기기 환경은 추가 검증이 필요할 수 있습니다.

## V2.8.9 주요 변경 사항

- 그룹 아바타 동기화 및 개인 이름과 사진 설정.
- Muse 잔여 토큰과 사용량 표시 정확도 개선, 만료 정보 정리.
- 클라우드 브라우저 미리보기와 터치·키보드 개선, 손가락에 따라 흐려지는 계정 전환 패널.
- 설정의 업데이트 알림 점과 최신 버전 표시.
- [V2.8.9 릴리스 노트 및 IPA 다운로드](https://github.com/lejianshidai/PaneKit/releases/tag/v2.8.9).

## V2.8.8 주요 변경 사항

- 4개 언어, 초기 실행 언어 선택 및 설정의 언어 바로 가기.
- 손가락을 따라 움직이는 계정 전환, 자동 위치 정렬 및 취소.
- 6개 서비스 선택 항목, 사용자 지정 아바타, 사용량 및 백업 화면 개선.
- 모바일 브라우저 터치 방식, 제어권 인수 상단 표시줄, 키보드 및 작은 화면 입력 폼 개선.
- 앱 내 업데이트 기록과 새 버전 확인. 업데이트 전에 백업하고 동일한 서명 ID 및 번들 ID로 덮어 설치하세요. 미서명 IPA의 자동 설치는 지원하지 않습니다.

## 개발 및 빌드

Tauri, TypeScript, Rust, Swift/UIKit/WebKit을 기반으로 개발되었습니다. `scripts/build-ios-ipa.sh`는 macOS, Xcode, Node.js, Rust를 사용해 iOS ARM64 미서명 IPA를 빌드합니다. 배포 전에 번들 메타데이터 및 SHA-256을 검증하세요.

[원본 프로젝트](https://github.com/ldjx7/multi-agent-account-manager) 및 [기준 커밋](https://github.com/ldjx7/multi-agent-account-manager/commit/c34fa71f1afbf6fddc6d0edad078e15e9cf360df)을 참고하세요.

## 개인정보 및 보안

계정 세션의 분리는 익명화나 타사 플랫폼의 제한 우회를 의미하지 않습니다. 본인이 사용 권한을 가진 계정만 이용하세요. 인증 정보, 쿠키, API 키와 백업 비밀 정보는 코드 저장소에 커밋하지 마세요.

## 원본 작성자, 라이선스 및 감사

**PaneKit은 원본 작성자 [ldjx7](https://github.com/ldjx7)의 GitHub 오픈소스 프로젝트 [Multi-Agent Account Manager(叠号)](https://github.com/ldjx7/multi-agent-account-manager)를 기반으로 iOS 사용 경험과 디자인을 독립적으로 개선한 프로젝트입니다.** 원본 작성자 및 모든 업스트림 기여자에게 감사드립니다. Apache-2.0 라이선스, 저작권 고지 및 작성자 표기를 유지합니다. 타사 서비스명 및 상표는 각 권리자에게 귀속되며 PaneKit은 해당 서비스의 공식 클라이언트가 아닙니다.

[Apache-2.0 라이선스](LICENSE)
