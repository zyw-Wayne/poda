# Poda（泊达）

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-brightgreen" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-5.9-orange" alt="Swift 5.9">
  <img src="https://img.shields.io/badge/dependencies-zero-blue" alt="Zero Dependencies">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License">
</p>

**Poda**（泊达）是一款 macOS 菜单栏番茄钟工具。专注、休息、白噪音、本地音乐 —— 全在菜单栏下拉面板中完成，不占用 Dock 栏空间。

> **小体积 · 零依赖 · AI 友好**

![Poda 截图](https://img.shields.io/badge/screenshot-coming_soon-lightgrey)

---

## 功能

- **🍅 番茄钟计时** — 专注 / 短休息 / 长休息三阶段，循环计数（圆点指示器）
- **⏱️ 环形进度** — 可视化剩余时间，专注橙色 / 休息绿色
- **🔊 白噪音** — 内置 5 种环境音：森林、篝火、溪流、雷雨、海浪，AVAudioEngine 低内存循环播放
- **🎵 本地音乐** — 选择任意文件夹，随机播放（支持 mp3/m4a/aac/wav/flac/ogg/wma）
- **🔇 音频互斥** — 白噪音与本地音乐互斥播放，专注时自动恢复
- **🔔 系统通知** — 阶段切换时播放系统提示音 + 推送通知（含累计统计）
- **⚙️ 可配置时长** — 专注 1–99 分钟、短休息 1–60 分钟、长休息 1–99 分钟、周期数 1–20
- **🌐 中文本地化** — 默认简体中文，完整 Localizable.xcstrings
- **🏖️ 休息自动静音** — 可选开关：休息时自动暂停所有音频，专注时自动恢复
- **📊 累计统计** — 通知中显示累计专注 / 休息时间

---

## 安装

### 方式一：GitHub Releases（推荐）

从 [GitHub Releases](https://github.com/zyw-Wayne/poda/releases) 下载最新 `.app` 压缩包，解压后拖入 `Applications` 文件夹。

首次启动请在 **系统设置 → 通知 → Poda** 中允许通知提醒。

### 方式二：Homebrew（待发布）

```bash
brew install --cask poda
```

---

## 从源码构建

环境要求：**macOS 14+**、**Xcode 15+**（或 Swift 5.9+ 命令行工具）。

### 直接构建运行

```bash
cd poda
./build-and-run.sh
```

脚本会自动编译 release 版本、安装到 `/Applications/Poda.app`、签名并启动。

### 使用 Xcode

```bash
cd poda
xed .
```

### 命令行构建

```bash
cd poda
swift build -c release
# 二进制在 .build/arm64-apple-macosx/release/Poda
```

---

## 技术栈

| 层面 | 技术 |
|------|------|
| 语言 | Swift 5.9 |
| UI 框架 | SwiftUI + MenuBarExtra (macOS 13+) |
| 音频引擎 | AVAudioEngine（白噪音循环播放）、AVAudioPlayer（本地音乐） |
| 本地存储 | `@AppStorage` / UserDefaults |
| 通知 | UserNotifications + NSSound 系统提示音 |
| 最低系统 | macOS 14 Sonoma |
| 外部依赖 | **零**（纯 Swift Package Manager） |

---

## 项目结构

```
Poda
├── Package.swift              # Swift 5.9 包定义
├── Info.plist                 # 应用元信息 (LSUIElement = true，无 Dock 图标)
├── build-and-run.sh           # 一键构建 → 安装 → 启动脚本
├── generate-sounds.sh         # 源音频 → AAC 循环片段转换脚本
├── Sources/
│   ├── PodaApp/PodaApp.swift   # @main 入口：MenuBarExtra 场景
│   ├── Pomodoro/
│   │   ├── PomodoroEngine.swift   # 核心计时引擎（可观测单例）
│   │   ├── PomodoroView.swift     # 菜单栏下拉面板主视图
│   │   └── WhiteNoise/
│   │       ├── NoiseGenerator.swift  # AVAudioEngine 白噪音播放器
│   │       ├── NoiseType.swift       # 5 种环境音枚举
│   │       └── Envelope.swift        # ADSR 包络工具
│   ├── Shared/
│   │   ├── AppConstants.swift       # 应用常量
│   │   ├── PomodoroSettings.swift    # UserDefaults 持久化设置
│   │   ├── MusicPlayer.swift         # 本地音乐文件夹播放器
│   │   ├── NotificationManager.swift # 系统通知 + 提示音
│   │   ├── KeyboardShortcuts.swift   # 快捷键定义
│   │   └── LocalizationManager.swift # 本地化管理器
│   └── Resources/
│       ├── Assets.xcassets           # 应用图标
│       ├── Localizable.xcstrings     # 中文本地化字符串
│       └── Sounds/                   # 5 个 AAC 环境音文件
└── Tests/
    ├── PomodoroTests/
    │   ├── PomodoroEngineTests.swift  # 计时引擎单元测试
    │   └── WhiteNoiseTests.swift      # 包络算法测试
    └── PomodoroTests.xctestplan
```

---

## 设计要点

- **无 Dock 图标**：`LSUIElement = true`，应用完全驻留菜单栏
- **低内存音频**：白噪音使用 `AVAudioEngine.scheduleFile` 按需重排而非 PCM 缓冲，内存占用约 16KB 而非 ~53MB
- **音频独占**：白噪音与本地音乐互斥，任一启动自动停止另一路
- **阶段自动恢复**：休息时暂停的音频在重新专注时自动恢复播放
- **无缝循环**：白噪音源文件通过 ffmpeg 裁剪为 300 秒 + 首尾淡入淡出

---

## 白噪音源

| 音效 | 来源 |
|------|------|
| 🌲 森林鸟鸣 | [Nils Vega — Birds singing in early summer (Pixabay)](https://pixabay.com/sound-effects/birds-singing-in-early-summer-359446/) |
| 🔥 篝火 | [SoundReality — Bonfire in the spring forest (Pixabay)](https://pixabay.com/sound-effects/bonfire-in-the-spring-forest-327436/) |
| 🌊 溪流 | [Nils Vega — Forest river summer (Pixabay)](https://pixabay.com/sound-effects/forest-river-sammer-450696/) |
| ⛈️ 雷雨 | [Kanematsutei — Strong rain (Pixabay)](https://pixabay.com/sound-effects/strong-rain-145334/) |
| 🌊 海浪 | [RMultimediaEU — Ocean waves sound 01 (Pixabay)](https://pixabay.com/sound-effects/ocean-waves-sound-01-321570/) |

所有音效来自 [Pixabay](https://pixabay.com/)，可免费使用。

---

## 发布 Release

### 前置准备

- **Apple Developer 账号**（$99/年）— 用于开发者签名和公证，用户安装时不会收到 Gatekeeper 警告
- 如果只是自用或小范围分发，**ad-hoc 签名**（`codesign --sign -`）即可，但用户首次运行需右键 → 打开

### 手动发布步骤

#### 1. 更新版本号

编辑 `Info.plist` 中的两个字段：

| Key | 示例 |
|-----|------|
| `CFBundleShortVersionString` | `1.1.0`（面向用户的版本号） |
| `CFBundleVersion` | `2`（构建序号，每次递增） |

#### 2. 打 Git Tag

```bash
git tag -a v1.1.0 -m "v1.1.0"
git push origin v1.1.0
```

#### 3. 构建 Release 二进制

```bash
cd poda
swift build -c release
```

#### 4. 打包 .app Bundle

```bash
# 创建 .app 目录结构
BINARY=".build/arm64-apple-macosx/release/Poda"
APP_BUNDLE="Poda.app"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# 拷贝二进制
cp "$BINARY" "$APP_BUNDLE/Contents/MacOS/Poda"

# 拷贝资源
cp Info.plist "$APP_BUNDLE/Contents/Info.plist"
cp Sources/Resources/Localizable.xcstrings "$APP_BUNDLE/Contents/Resources/"
cp -r Sources/Resources/Assets.xcassets "$APP_BUNDLE/Contents/Resources/"
cp Sources/Resources/Sounds/*.aac "$APP_BUNDLE/Contents/Resources/"
```

#### 5. 签名（二选一）

**开发者证书签名 + 公证（推荐，适合公开发布）：**

```bash
# 签名
codesign --force --deep --sign "Developer ID Application: YOUR NAME (TEAMID)" \
  --timestamp --options runtime "$APP_BUNDLE"

# 公证（需提前在 Apple Developer 后台生成 App-Specific Password）
ditto -c -k --keepParent "$APP_BUNDLE" "$APP_BUNDLE.zip"
xcrun notarytool submit "$APP_BUNDLE.zip" \
  --apple-id "your@apple.id" \
  --team-id "TEAMID" \
  --password "app-specific-password" \
  --wait

# 公证通过后 stapling
xcrun stapler staple "$APP_BUNDLE"
rm "$APP_BUNDLE.zip"
```

**Ad-hoc 签名（适合自用或快速分发）：**

```bash
codesign --force --deep --sign - "$APP_BUNDLE"
```

#### 6. 压缩分发

```bash
ditto -c -k --keepParent "$APP_BUNDLE" "Poda-v1.1.0.zip"
rm -rf "$APP_BUNDLE"
```

#### 7. 创建 GitHub Release

在 [GitHub Releases 页面](https://github.com/zyw-Wayne/poda/releases) 点击 **Draft a new release**：

- 选择刚推送的 tag（`v1.1.0`）
- 填写 Release 标题和更新说明
- 上传 `Poda-v1.1.0.zip`
- 点击 **Publish release**

### 自动化方案（CI/CD）

可在 `.github/workflows/release.yml` 配置 GitHub Actions，每次推送 tag 时自动构建、签名、公证并上传 Release。示例工作流流程：

1. `swift build -c release`
2. 组装 `.app` bundle
3. `codesign` + `notarytool` 公证
4. 压缩为 `.zip`
5. 用 `gh release create` 上传到 GitHub Releases

---

## 灵感来源

- [TomatoBar](https://github.com/ivoronin/TomatoBar) — macOS 菜单栏番茄钟的启发
- [MacMusicPlayer](https://github.com/samzong/MacMusicPlayer) — 本地音乐播放功能的参考

---

## License

MIT — 详见 [LICENSE](./LICENSE) 文件。
