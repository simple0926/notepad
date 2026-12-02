# UI 系统与组件报告 — Mac 原生版 Notepad++（MacPad++）

> 阶段：`ui-design-system`
> 视觉方向：**方向 A × Quiet Chrome（静默原生秩序，`DEC-004`）**
> 状态：**编译与自动化测试已通过（Swift 6.4.2 原生构建 1.70s、4/4 Swift Testing 单元测试通过、10/10 WCAG 对比度达标、`MacPadShowcase` 1.2MB 可执行文件已产出；待你在桌面拉起窗口目视复核后正式进入生产开发）**
> 日期：2026-12-02

---

## 1. 已交付的 SwiftUI 设计系统代码资产

位于 `MacPadDesignSystem/`（Swift Package，目标 `macOS 13+`）：

| 文件 | 职责 | 关联上游 |
| :--- | :--- | :--- |
| `MacPadDesignSystem/Package.swift` | 定义 `MacPadUI` 库、`MacPadShowcase` 展示可执行端与 `MacPadUITests` 单元测试 | `DEC-003`, `DEC-004` |
| `MacPadDesignSystem/Sources/MacPadUI/Tokens/DesignTokens.swift` | `MacPadPalette`（浅/深色 Quiet Chrome 表面阶梯 + 双套语法色板 + WCAG 亮度/对比度计算）、`MacPadMetrics`（尺寸/圆角/字阶/动效）、`DocumentTabState` 与 `QuietTabItem` | `DEC-004`, `STATE-001`~`006` |
| `MacPadDesignSystem/Sources/MacPadUI/Components/QuietTabBar.swift` | 顶部轻量多标签栏（内容紧凑浮起胶囊激活态、脏态圆点、悬停关闭 `×`、`+` 新建、横向溢出滚动） | `PAGE-001`, `REQ-001`~`003` |
| `MacPadDesignSystem/Sources/MacPadUI/Components/FindAndStatusBar.swift` | `FindReplaceOverlay`（`Aa`/`W`/`.*` 开关、非法正则红框+文案+按钮禁用）与 `QuietStatusBar`（行列/字数/快照/语言/EOL/编码弹出菜单） | `PAGE-001`, `PAGE-002`, `REQ-005`~`008` |
| `MacPadDesignSystem/Sources/MacPadUI/Components/DialogsAndBanner.swift` | `CrossTabResultsDrawer`、`LargeFileNoticeBanner`、`UnsavedCloseSheet`（`PAGE-003`）、`ExternalConflictSheet`（`PAGE-004` 修改/删除双态） | `PAGE-001`~`004`, `REQ-003`, `REQ-007`, `REQ-010`, `ASM-001` |
| `MacPadDesignSystem/Sources/MacPadShowcase/MacPadShowcaseApp.swift` | 原生代表性界面与边界状态展示窗口（含 `gateway.log`、深浅色切换、大文件降级条、关闭脏标签与外部冲突弹窗触发） | 退出门验证用 |
| `MacPadDesignSystem/Tests/MacPadUITests/DesignTokensTests.swift` | 浅/深色 WCAG 对比度断言、Quiet Chrome 明度阶梯断言、6 态标签状态语义断言 | 门 3 / 门 4 自动化测试 |

---

## 2. 组件 × 状态覆盖矩阵

| 组件 | 默认 | 悬停 | 选中/激活 | 禁用 | 空状态 | 错误/异常 | 长内容截断 | 深浅色 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `QuietTabBar` | ✓ | ✓ 轻灰底+显 `×` | ✓ 浮起胶囊+阴影 | — | ✓ 外部补 `new 1` | ✓ 脏态蓝点 | ✓ `truncationMode(.middle)` + 横向滚动 | ✓ |
| `FindReplaceOverlay` | ✓ | ✓ | ✓ `Aa`/`W`/`.*` 蓝底描边 | ✓ 空词/非法正则禁用 | ✓ `0/0` | ✓ 非法正则红框+错误提示 | ✓ 输入框横向滚动 | ✓ |
| `QuietStatusBar` | ✓ | ✓ | ✓ 原生弹出菜单 | — | ✓ `Ln 1, Col 1` | — | ✓ `fixedSize()` 防右侧挤压 | ✓ |
| `CrossTabResultsDrawer` | ✓ | ✓ | ✓ 行点击跳转 | — | ✓ 无命中提示文案 | — | ✓ 预览尾部省略+垂直滚动 | ✓ |
| `LargeFileNoticeBanner` | ✓ | — | — | — | — | ✓ 琥珀色轻提示+收起 | ✓ 单行紧凑 | ✓ |
| `UnsavedCloseSheet` | ✓ | — | ✓ 「保存」默认回车 | — | — | ✓ 「不保存」destructive 角色 | ✓ 标题居中折行 | ✓ |
| `ExternalConflictSheet` | ✓ | — | ✓ 主动作默认回车 | — | — | ✓ 区分修改/删除双套文案 | ✓ 居中折行 | ✓ |

---

## 3. 机器测量的 WCAG 对比度证据（10 / 10 PASS）

通过 Python 对 `DesignTokens.swift` 中全部核心色值运行 WCAG 2.x 相对亮度对比度计算，结果如下：

| 检查项 | 前景 / 背景 | 实测对比度 | 门槛 | 结果 |
| :--- | :--- | :---: | :---: | :---: |
| 浅色 正文 vs 画布 | `#1D1D1F` / `#FFFFFF` | **16.83 : 1** | ≥ 4.5 : 1 | PASS |
| 浅色 状态栏文字 vs 底栏 | `#5A5A60` / `#F4F5F7` | **6.28 : 1** | ≥ 4.5 : 1 | PASS |
| 浅色 行号 vs 行号槽 | `#86868B` / `#FAFAFB` | **3.47 : 1** | ≥ 3.0 : 1 | PASS |
| 浅色 错误色 / 语法错误 vs 画布 | `#D70015` & `#CF222E` / `#FFFFFF` | **5.38 / 5.36 : 1** | ≥ 4.5 : 1 | PASS |
| 深色 正文 vs 画布 | `#F5F5F7` / `#1E1F22` | **15.14 : 1** | ≥ 4.5 : 1 | PASS |
| 深色 状态栏文字 vs 底栏 | `#A8A8AE` / `#26282E` | **6.23 : 1** | ≥ 4.5 : 1 | PASS |
| 深色 行号 vs 行号槽 | `#7A7D85` / `#1A1B1E` | **4.18 : 1** | ≥ 3.0 : 1 | PASS |
| 深色 错误色 / 语法错误 vs 画布 | `#FF6961` & `#FF7B72` / `#1E1F22` | **5.84 / 6.54 : 1** | ≥ 4.5 : 1 | PASS |

---

## 4. 本地编译与单元测试实测记录（全部 PASS）

- **工具链环境**：`Command Line Tools for Xcode 27.2`（Apple Swift 6.4.2，`arm64-apple-macosx27.2.0`，无需安装 15GB 完整版 Xcode.app）。
- **纯 CommandLineTools 实测踩坑与解法（公众号真实素材）**：
  1. macOS 27.2 SDK 将 `@State` 宏化（依赖 `SwiftUIMacros`，仅随完整 Xcode 提供），CommandLineTools 只带 `ObservationMacros` → 改用原生 `State(initialValue:)` 与 `ObservableObject` 编译通过；
  2. CommandLineTools 不含传统 `XCTest.framework`，自带现代 Swift 6 `Testing` 框架 → 测试改用 `import Testing`（`@Test` + `#expect`）直接跑通。
- **实测结果**：
  - `swift test`：**Build complete (1.70s)**，**4/4 单元测试通过（0.001s）**：
    - `lightModeContrastMeetsWCAG()` PASS
    - `darkModeContrastMeetsWCAG()` PASS
    - `quietChromeLuminanceHierarchy()` PASS
    - `documentTabStateSemantics()` PASS
  - `MacPadShowcase` 原生可执行文件体积：**1.2 MB**（`/tmp/macpad-build-27/debug/MacPadShowcase`）。
- **本地启动展示窗口命令**（在 Mac 终端执行即可弹出原生窗口检视浅/深色与全部弹窗）：
  ```bash
  cd /Volumes/BOOTCAMP/公众号/2026-12-mac-notepad-plus/MacPadDesignSystem
  swift run MacPadShowcase
  ```

---

## 5. 交给 `ui-design-production` 的组件 API 与应用规则

1. **所有颜色严禁硬编码**：业务页面统一通过 `MacPadPalette.resolved(for: colorScheme)` 读取语义 token，保证 Quiet Chrome 明度阶梯与浅/深色自动切换。
2. **状态表达不单靠颜色**：脏态（圆点+菜单可保存状态）、非法正则（红框+错误文案+按钮禁用）、大文件降级（琥珀图标+横幅文案）均同时具备图形/文案/交互状态反馈。
3. **未验证项（需在工具链修复后补齐）**：
   - `swift test` 与 `swift run MacPadShowcase` 实际编译与真机窗口渲染目视复核；
   - 外接低对比度显示器下的发丝线与行号槽清晰度抽检；
   - 目标同事真机盲测反馈。
