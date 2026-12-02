---
handoff_contract: business-prototype-handoff/1.0.0
stage: specification
artifact: prototype-spec
status: ready
baseline_version: v0.1-p0
inputs:
  - requirements-analysis.md
  - DEC-001
  - DEC-002
  - DEC-003
unresolved: []
next_stage: native-swift-build
---

# Prototype & Native Surface Specification — Mac 原生版 Notepad++（MacPad++）

## 1. Module boundary

- **Primary user outcome**：Windows 转 Mac 的老 Notepad++ 用户打开即用，享受零弹窗草稿恢复、秒开纯文本与高亮、正则/跨标签查找替换、防乱码编码切换和行清洗。
- **Included actors**：`ROLE-001`（本地用户）、`ROLE-SYS`（本地生命周期与文件监听）
- **Included US**：`US-001` ~ `US-005`
- **Included journeys**：`FLOW-001` ~ `FLOW-003`
- **Exclusions**：JSON 格式化/折叠（P1）、分屏/Diff（P1）、列编辑（P2）、插件/宏/FTP（Out of Scope）；跳过网页 HTML 原型封装，直接交接 Swift/SwiftUI 原生开发。

### 1.1 Visual target (one per surface)

| Surface (web admin / dashboard / app) | Selected visual target | Source | Status |
|---|---|---|---|
| macOS Native App | 现代 macOS 原生极简风（Apple HIG，参考 CotEditor 的清爽度，彻底去除 Win32 密排图标工具栏，系统浅/深色自适应） | DEC-003 | confirmed |

## 2. Page and dialog inventory

| PAGE | Name | Type (page / dialog) | Surface | REQ and US | Actor | Entry | Exit | Status context | Editability |
|---|---|---|---|---|---|---|---|---|---|
| PAGE-001 | 主编辑窗口（标签栏 + 编辑画布 + 状态栏） | page | macOS Native App | REQ-001~005, REQ-008~009, REQ-011 / US-001, US-002, US-004, US-005 | ROLE-001 | 启动 App / 拖入文件 | `Cmd+Q` 退出或关闭窗口 | 全部状态 | editable |
| PAGE-002 | 查找与替换浮层 + 跨标签结果面板 | dialog / overlay | macOS Native App | REQ-006, REQ-007 / US-003 | ROLE-001 | `Cmd+F` / `Cmd+Option+F` / `Cmd+Shift+F` | `Esc` 或点关闭 | 非空/任意标签 | editable |
| PAGE-003 | 未保存标签关闭确认弹窗 | dialog (Sheet) | macOS Native App | REQ-003 / US-001 | ROLE-001 | 手动关闭 `STATE-002` 或 `STATE-004` | 保存 / 不保存 / 取消 | STATE-002, STATE-004 | confirmation |
| PAGE-004 | 外部文件变更提示弹窗 | dialog (Alert/Banner) | macOS Native App | REQ-010 / US-002 | ROLE-001, ROLE-SYS | 监听到外部磁盘修改或删除 | 重新加载 / 保留当前 | STATE-005 | confirmation |

## 3. Page specifications

### PAGE-001 主编辑窗口

- **Business scenario**：核心工作台，承载多标签切换、文本编辑、语法高亮、编码/语言状态展示与快捷切换。
- **Supporting REQ and US**：`REQ-001`, `REQ-002`, `REQ-003`, `REQ-004`, `REQ-005`, `REQ-008`, `REQ-009`, `REQ-011` (`US-001`, `US-002`, `US-004`, `US-005`)
- **Primary actor**：`ROLE-001`
- **Layout regions**：
  1. **顶部轻量多标签栏（Height ~34pt）**：水平滚动标签项（文件名 + 脏状态圆点 + 悬停显示关闭 `×`）+ 右侧 `+` 新建按钮；支持拖拽排序。
  2. **主编辑画布**：左侧等宽行号槽（Gutter，随滚动同步）+ 主文本编辑区（基于 `NSTextView` 封装，支持大文本流畅滚动、当前行淡高亮、基础语法高亮、自动缩进、拖入文件打开）。
  3. **底部紧凑状态栏（Height ~24pt）**：左侧显示 `Ln X, Col Y` 与总字数/行数；右侧为 3 个可点选弹出菜单：`语法高亮语言`、`换行符 (LF/CRLF)`、`文件编码 (UTF-8 / GB18030 / UTF-16)`。

#### 3.1 关键交互与操作规则（替代 CRUD 列表表）

| Action | Trigger / Shortcut | Visible / Enabled when | Confirmation or input | Success, next state & feedback | Failure & recovery |
|---|---|---|---|---|---|
| 新建标签页 | `Cmd+N` 或点 `+` | 始终可用 | 无 | 创建 `new N` (`STATE-001`) 并聚焦光标 | 无 |
| 打开文件 | `Cmd+O` 或拖入窗口/Dock | 始终可用 | 系统文件选择器（拖入免选） | 新标签打开 (`STATE-003`)，自动检测 UTF-8/GBK 与语法 | 无权限/二进制文件提示错误不崩溃 |
| 保存 / 另存为 | `Cmd+S` / `Cmd+Shift+S` | 始终可用 | `STATE-001/002` 首次保存弹系统保存框 | 写回磁盘→`STATE-003`，清脏圆点与临时快照 | 目标编码字符丢失时警告并允许取消 |
| 切换标签页 | 点击标签 / `Ctrl+Tab` / `Cmd+1~9` | 标签数 ≥ 2 | 无 | 切换活动标签，保留各自滚动与光标位置 | 无 |
| 关闭当前标签 | `Cmd+W` 或点 `×` | 始终可用 | 仅 `STATE-002/004` 弹 `PAGE-003` | 关闭→`STATE-006`；若关掉最后一个标签自动新建 `new 1` | 无 |
| 退出整个 App | `Cmd+Q` | 始终可用 | **零弹窗** | 立即刷盘所有快照与会话元数据并退出 | 快照写入异常时才弹窗警告 |
| 编码重新读取 / 转换 | 点击状态栏编码菜单 | 始终可用 | 若 `STATE-004` 选择“重新读取”先提示会覆盖未保存修改 | 立即以新编码刷新显示或标记待转换保存 | 无法解码时提示并保持原编码 |
| 行处理（去重/去空行/排序） | 原生菜单栏「编辑 → 行操作」 | 当前标签非空 | 无 | 立即生效→`STATE-004`，整体打包为单步 Undo（`Cmd+Z` 可一键撤回） | 无 |

#### 3.2 States and exceptions

| State | What is shown | Source (evidence or ASM) |
|---|---|---|
| Normal | 顶部至少 1 个标签页，画布正常显示行号、文本与高亮，底部状态栏实时更新行列与编码 | DEC-003 |
| Empty (首次冷启动) | 自动创建一个空白 `new 1` (`STATE-001`)，光标直接落入编辑区可敲字 | DEC-001 |
| Large File (>20MB) | 顶部显示轻量提示“大文件已自动切换纯文本模式以保证流畅”，关闭语法高亮，保留行号与基础搜索 | ASM-001 |
| Error (读取/写入失败) | macOS 原生 Alert 提示具体文件系统原因（权限不足/只读/文件损坏），不关闭原标签 | SRC-002 |

---

### PAGE-002 查找与替换浮层（+ 跨标签结果面板）

- **Business scenario**：快速在当前标签或全部已打开标签中搜索、高亮、正则替换文本。
- **Supporting REQ and US**：`REQ-006`, `REQ-007` (`US-003`)
- **Layout regions**：
  - 浮于编辑区右上角（类似 macOS 原生搜索条），包含：查找输入框 + 3 个切换开关（`Aa` 大小写 / `W` 整词 / `.*` 正则）+ 命中计数（`3 / 28`）+ 上一个/下一个 + 「跨所有标签查找」按钮；
  - 展开第二行显示替换输入框 + 「替换」/「全部替换」按钮；
  - 触发「跨所有标签查找」时，窗口底部滑出可折叠结果面板，按标签页分组列出 `行号 + 命中行预览`，点击即跳转。

| Field / Control | Type | Default | Validation / Edge behavior | REQ |
|---|---|---|---|---|
| 查找关键词 | TextField | 选中文本（若呼出时有选区）或上次关键词 | 开启 `.*` 时实时编译正则；非法正则显示红色边框与简短报错，禁用执行按钮 | REQ-006 |
| 替换文本 | TextField | 空 | 支持正则捕获组（`$1` 等）；全部替换打包为单步 `Cmd+Z` 可撤销 | REQ-006 |
| 跨标签结果列表 | Collapsible List | 收起 | 仅扫描当前已打开的全部标签（不扫描磁盘目录），点击项激活对应标签并滚动居中 | REQ-007 |

---

### PAGE-003 未保存标签关闭确认弹窗

- **Trigger**：仅在用户手动关闭 `STATE-002`（非空草稿）或 `STATE-004`（已修改文件）时触发（`Cmd+Q` 绝不触发）。
- **Buttons**：`保存`（默认高亮，`Enter`）/ `不保存`（销毁性动作，直接丢弃并清理快照）/ `取消`（`Esc`）。

---

### PAGE-004 外部文件变更提示弹窗

- **Trigger**：`ROLE-SYS` 监测到 `STATE-003` 或 `STATE-004` 对应的磁盘文件被外部修改或删除。
- **Buttons**：
  - 外部修改：`重新加载`（覆盖内存→`STATE-003`）/ `保留当前`（维持编辑器内容→`STATE-004`）。
  - 外部删除：`保留为草稿`（解除路径绑定→`STATE-002`）/ `关闭标签`（→`STATE-006`）。

---

## 4. 原生桌面端专属约束（为 Swift/SwiftUI 开发补齐的契约区）

> 注：此节为本次实测 `business-prototype-design` 后主动补充的“原生桌面工具规范区”，弥补原模板面向网页原型缺少桌面约束的短板。

- **会话快照存储路径**：`~/Library/Application Support/MacPadPlus/sessions/`（`session.json` 存标签顺序、路径、编码、光标/滚动位置；每个脏标签独立存 `<uuid>.txt`）。
- **性能底线（验收参考）**：冷启动 < 0.5s；`.app` 安装包体积 < 15MB；打开 20MB 纯文本日志不卡死主线程。
- **核心快捷键对齐 macOS 习惯**：`Cmd+N` 新建、`Cmd+O` 打开、`Cmd+S` 保存、`Cmd+W` 关标签、`Cmd+Q` 静默退出、`Cmd+F` 查找、`Cmd+Option+F` 替换、`Cmd+Shift+F` 跨标签查找、`Cmd+Z` / `Cmd+Shift+Z` 撤销重做。

---

## 5. Acceptance criteria（AC 清单）

| AC | REQ | Verification (visual / runtime) | Observable criterion | Fields or source |
|---|---|---|---|---|
| AC-001 | REQ-001, REQ-002 | runtime | 新建 3 个未保存标签输入不同中文/日志内容，`Cmd+Q` 退出时零弹窗；重新启动后 3 个标签名、内容与顺序 100% 恢复 | DEC-002 |
| AC-002 | REQ-003 | runtime | 手动关闭空白 `new 1` 无弹窗直接关闭；手动关闭非空未保存标签弹出 `PAGE-003`，点「不保存」后重启不再恢复该标签 | DEC-002 |
| AC-003 | REQ-004, REQ-005 | visual + runtime | 拖入 `.json` / `.sql` / `.log` 文件秒开，左侧行号对齐，语法自动高亮且可通过状态栏手动切换语言 | DEC-001 |
| AC-004 | REQ-006 | runtime | 开启正则查找合法模式可全部高亮并批量替换且 `Cmd+Z` 一键撤销；输入非法正则（如 `[abc`）红框提示且不崩溃 | SRC-002 |
| AC-005 | REQ-007 | runtime | 在 3 个打开的标签页中执行跨标签查找，底部面板列出所有命中行，点击任意条目准确切换标签并定位行 | SRC-002 |
| AC-006 | REQ-008 | runtime | 打开 Windows 生成的 GBK 编码 `.txt` 文件，状态栏切换 GB18030 重新读取后中文正常显示，另存为 UTF-8 后乱码消除 | SRC-002 |
| AC-007 | REQ-009 | runtime | 对含重复行和空行的文本依次执行「去重」「去空行」「排序」，结果准确且均支持单步 `Cmd+Z` 撤回 | SRC-002 |
| AC-008 | REQ-010 | runtime | 在终端用 `echo` 修改已打开文件，App 弹出 `PAGE-004`；点「重新加载」显示新内容，点「保留当前」不丢失编辑 | DEC-002 |
| AC-009 | REQ-011 | visual | 窗口符合现代 macOS 极简风（无 Win32 复古图标栏），切换系统浅色/深色模式时界面与高亮配色自动适配 | DEC-003 |

## 6. Traceability matrix

| REQ | US | ROLE | STATE / ACT | FLOW | PAGE | Prototype element | AC | Result | Evidence |
|---|---|---|---|---|---|---|---|---|---|
| REQ-001 | US-001 | ROLE-001, ROLE-SYS | STATE-001/002 / ACT-001,002 | FLOW-001 | PAGE-001 | 标签栏 + 快照服务 | AC-001 | pending | 待 Swift 实现 |
| REQ-002 | US-001 | ROLE-001, ROLE-SYS | 全部非终态 / ACT-005 | FLOW-001 | PAGE-001 | App 生命周期钩子 | AC-001 | pending | 待 Swift 实现 |
| REQ-003 | US-001 | ROLE-001 | STATE-001~004 / ACT-006,007 | FLOW-001 | PAGE-001, PAGE-003 | 关闭按钮 + 确认弹窗 | AC-002 | pending | 待 Swift 实现 |
| REQ-004 | US-002 | ROLE-001 | STATE-003 / ACT-003 | FLOW-001 | PAGE-001 | 行号槽 + NSTextView | AC-003 | pending | 待 Swift 实现 |
| REQ-005 | US-002 | ROLE-001 | STATE-003 / — | FLOW-001 | PAGE-001 | 语法高亮器 + 状态栏语言菜单 | AC-003 | pending | 待 Swift 实现 |
| REQ-006 | US-003 | ROLE-001 | STATE-003/004 / ACT-003 | FLOW-003 | PAGE-002 | 浮层查找替换条 | AC-004 | pending | 待 Swift 实现 |
| REQ-007 | US-003 | ROLE-001 | STATE-003/004 / — | FLOW-003 | PAGE-002 | 底部跨标签结果列表 | AC-005 | pending | 待 Swift 实现 |
| REQ-008 | US-004 | ROLE-001 | STATE-003 / ACT-004,010 | FLOW-003 | PAGE-001 | 状态栏编码菜单 | AC-006 | pending | 待 Swift 实现 |
| REQ-009 | US-004 | ROLE-001 | STATE-003/004 / ACT-003 | FLOW-003 | PAGE-001 | 菜单栏行操作 | AC-007 | pending | 待 Swift 实现 |
| REQ-010 | US-002 | ROLE-SYS, ROLE-001 | STATE-005 / ACT-008,009 | FLOW-002 | PAGE-004 | 文件监听 + 冲突提示 | AC-008 | pending | 待 Swift 实现 |
| REQ-011 | US-005 | ROLE-001 | 全部 / — | FLOW-001 | PAGE-001 | 整体窗口布局与深浅色主题 | AC-009 | pending | 待 Swift 实现 |
