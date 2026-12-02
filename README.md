# 记事本 (Notepad)

一款面向 macOS 与 Windows 的轻量级超级文本编辑器：**macOS 采用原生 Swift / SwiftUI + AppKit 架构**（安装包仅 2.1 MB），**Windows 采用 Electron + CodeMirror 6 跨平台架构**，共享统一的 **Quiet Chrome（静默原生秩序）** 设计语言与核心编辑体验。

> 中文系统自动显示为 **记事本**，英文系统自动显示为 **Notepad**。

---

## 核心特性

- **极速启动与无打扰多标签**：自动落盘会话快照，退出零弹窗阻断；单空标签关闭不递增编号（始终归位 `new 1`）。
- **多行矩形列选择与多光标同步编辑**：
  - macOS：`Option (⌥) + 鼠标拖动` 或 `Option (⌥) + Shift (⇧) + 方向键`
  - Windows：`Alt + 鼠标拖动`
  - 框选后支持多行同时打字、删除、按行粘贴（单次撤销），按 `Esc` 退出多光标。
- **Markdown 三模式即时切换**：打开 `.md` / `.markdown` 文件时，顶部标签栏右侧自动出现 **纯编辑 / 分屏边写边看 / 纯阅读预览** 三个切换图标（支持表格、代码块与实时同步）。
- **桌面 / 文件夹右键「新建 TXT 文件」**：
  - macOS：菜单栏「文件 → 安装访达右键『新建 TXT 文件』…」，通过系统快速操作 / 服务在当前目录自动创建 `新建文本文档.txt`（重名自动递增）并直接打开。
  - Windows：菜单栏「文件 → 安装桌面右键『新建 TXT 文件』…」，写入当前用户 `HKCU` 注册表（无需管理员权限），在桌面或文件夹空白处一级右键直接创建并打开。
- **开发者与日志处理工具箱**：
  - **实时日志过滤**（`⌘L` / `Ctrl+L`）：支持普通匹配、正则、反选与一键提取到新标签。
  - **编码识别与切换**：自动识别 `UTF-8` 与 `GB18030 (GBK)`，解决跨平台中文乱码。
  - **格式化与转换**：JSON 格式化/压缩、XML 格式化（macOS）、行去重、删空行、A→Z / Z→A 排序、列编辑器（前缀/后缀/自增编号）、Base64 / URL / Unix 时间戳转换。
  - **命令面板**：`⌘K` / `Ctrl+K` 键盘直达全部功能；macOS 版额外支持本地脚本插件（`.sh` / `.py` / `.js`）。

---

## 双端架构对比

| 维度 | macOS 版（原生） | Windows 版（跨平台） |
| :--- | :--- | :--- |
| 技术栈 | Swift + SwiftUI + AppKit (`NSTextView`) + WebKit | Electron + Vite + CodeMirror 6 + `iconv-lite` |
| 安装包格式 | `.dmg`（Apple Silicon `arm64`） | 单文件便携 `.exe` / 解压免安装 `.zip`（`x64`） |
| 体积 | **2.1 MB**（应用包 3.7 MB） | 72 MB（便携 `.exe`） / 107 MB（免安装 `.zip`） |
| 系统要求 | macOS 14.0+ | Windows 10 / 11（64 位） |
| 桌面右键新建 TXT | 一键安装访达「快速操作 / 服务」 | 一键安装 `HKCU` 桌面一级右键菜单 |

---

## 下载与安装

前往本仓库的 **[Releases](https://github.com/simple0926/notepad/releases)** 页面下载对应平台的安装包：

### macOS (`Notepad-v0.6.3-arm64.dmg`)
1. 打开 `.dmg`，将 **记事本 (`Notepad.app`)** 拖入 `Applications` 文件夹。
2. 因暂未经过 Apple 公证，首次打开若提示「无法验证开发者」：
   - **方式 A**：右键点击 `记事本.app` → 点击「打开」→ 确认打开。
   - **方式 B**：终端执行 `xattr -cr /Applications/Notepad.app`。

### Windows (`Notepad-v0.6.3-win-x64.exe` / `.zip`)
1. 下载单文件绿色版 `Notepad-v0.6.3-win-x64.exe` 双击直接运行（或下载 `.zip` 解压后运行 `Notepad.exe`）。
2. 因暂未购买 Windows EV 代码签名证书，首次运行若触发 Windows SmartScreen 提示，点击 **「更多信息 → 仍要运行」** 即可。

---

## 常用快捷键

| 功能 | macOS | Windows |
| :--- | :--- | :--- |
| 新建 / 关闭标签 | `⌘N` / `⌘W` | `Ctrl+N` / `Ctrl+W` |
| 打开 / 保存 / 另存为 | `⌘O` / `⌘S` / `⌘⇧S` | `Ctrl+O` / `Ctrl+S` / `Ctrl+Shift+S` |
| 命令面板 | `⌘K` | `Ctrl+K` |
| 实时日志过滤 | `⌘L` | `Ctrl+L` |
| Markdown 分屏预览 | `⌘⇧M` | `Ctrl+Shift+M` |
| 多行矩形列选择 | `⌥ + 拖动` / `⌥⇧ + 方向键` | `Alt + 拖动` |
| 列编辑器（前缀/后缀/编号） | `⌥C` | `Alt+C` |
| 格式化 / 压缩 JSON | `⌘⇧J` / `⌘⌥J` | `Ctrl+Shift+J` / `Ctrl+Alt+J` |
| 自动换行 | `⌥Z` | `Alt+Z` |

---

## 本地开发与构建

### 仓库结构

```text
.
├── MacPadDesignSystem/   # macOS 原生 SwiftPM 工程（MacPadCore / MacPadUI / MacPadPlus / Tests）
├── Notepad-Windows/      # Windows 跨平台工程（Electron + Vite + CodeMirror 6 + Tests）
├── assets/               # 应用图标与本地打包产物
├── specs/                # 需求规格与设计文档
└── README.md
```

### 构建 macOS 原生版（需 macOS + Xcode / Command Line Tools）

```bash
cd MacPadDesignSystem
swift test
swift build -c release --product MacPadPlus
```

### 构建 Windows 跨平台版（需 Node.js 20+）

```bash
cd Notepad-Windows
npm install
npm test
npm run pack:win
```

---

## 许可证

请按需替换为你的开源协议（例如 `MIT License`）。
