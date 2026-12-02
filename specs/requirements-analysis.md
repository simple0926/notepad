---
handoff_contract: business-prototype-handoff/1.0.0
stage: flows
artifact: requirements-analysis
status: ready
baseline_version: v0.1-p0
inputs:
  - SRC-001
  - SRC-002
  - SRC-003
unresolved: []
next_stage: business-prototype-specification
---

# Requirements Analysis — Mac 原生版 Notepad++（代号：MacPad++）

| Stage | Section or artifact | Result | Evidence or blocker |
|---|---|---|---|
| Evidence | §2 | ready | `SRC-001` ~ `SRC-003` 已盘点，冲突与边界清晰 |
| Requirements | §1, §3, §4 | ready | `DEC-001` 锁定 5 项 P0 与延后清单 |
| Modeling | §5, §6 | ready | 单角色折叠模型 + 文档标签页状态机（`DEC-002`） |
| Flows | §7 | ready | 主流程与 3 条核心异常分支已确认 |

## 1. Baseline and scope

- **Objective**：为从 Windows 切换到 macOS 的老 Notepad++ 用户，打造一款几 MB 体积、毫秒级启动、保留核心肌肉记忆的原生 macOS 轻量文本工具。
- **Business source of truth**：同事真实反馈（`SRC-001`）与作者产品裁剪确认（`DEC-001` ~ `DEC-003`）。
- **Visual source of truth**：现代 macOS 原生极简风（Apple HIG，去 Win32 复古工具栏，`DEC-003`）。
- **Current approved version**：`v0.1-p0`（2026-12-02）

### 1.1 Scope baseline

| Item | Scope decision (included / deferred / out of scope) | Source | DEC / OQ |
|---|---|---|---|
| 未保存多标签草稿自动持久化与重启恢复 | included | SRC-002 | DEC-001, DEC-002 |
| 秒开纯文本、行号显示与常见语法高亮 | included | SRC-002 | DEC-001 |
| 查找与替换（普通/正则、全部高亮、跨标签查找） | included | SRC-002 | DEC-001 |
| 编码切换（UTF-8 / GBK / UTF-16）与行处理（去重/去空行/排序） | included | SRC-002 | DEC-001 |
| 纯本地单窗多标签零负担体验（浅/深色跟随系统） | included | SRC-002 | DEC-001, DEC-003 |
| JSON/XML 一键格式化与代码折叠 | deferred (P1) | SRC-002 | DEC-001 |
| 分屏双视图与文本对比（Diff） | deferred (P1) | SRC-002 | DEC-001 |
| 列编辑（多光标块选） | deferred (P2) | SRC-002 | DEC-001 |
| 插件商店 / 宏录制 / FTP / 复杂自定义主题 | out of scope | SRC-002 | DEC-001 |

### 1.2 Deployment and compliance constraints

| Constraint | Content | Source | Effect on the prototype |
|---|---|---|---|
| 纯离线本地运行 | 零登录、零联网请求、零云端同步，所有草稿快照与配置文件仅存本机沙盒/应用支持目录 | SRC-002 | 无账号体系、无服务端接口、无权限审批流 |
| 原生桌面交付 | 本项目跳出 `business-prototype-design` 阶段 6–8 的 HTML 原型，直接进入 Swift/SwiftUI 原生 macOS App 开发 | SRC-003 | 阶段 5 规格需补充原生菜单、快捷键与文件 I/O 约束 |

## 2. Source register

| SRC | Source | Type | Authority or precedence | Version or date | Relevant scope | Conflicts or access limits |
|---|---|---|---|---|---|---|
| SRC-001 | 同事原话：“就是之前在 Windows 使用习惯了，现在换到 Mac 上想接着用” | User interview | 原始痛点触发源（非直接功能清单） | 2026-12-02 | 整体目标与真实使用场景 | 表层表达较泛，需经产品抽象裁剪 |
| SRC-002 | 作者与助手 `/grill-me` 决策记录（MVP 5 条核心、状态规则、视觉风格） | Author confirmation | 最高优先级（权威业务与视觉基准） | 2026-12-02 | 全部 P0/P1 边界、状态机、界面风格 | 无 |
| SRC-003 | `direction-and-log.md` 公众号素材与交付计划 | Project plan | 约束交付形态与验证方式 | 2026-12-02 | 原生 App 交付 + 同事真机试用验收 | 跳过 HTML 原型封装阶段 |

## 3. User stories and priority

| US | Actor | Trigger or context | Intended action | Business outcome | Acceptance conditions | Source | Priority | Rationale and omission impact | Dependencies | Scope decision |
|---|---|---|---|---|---|---|---|---|---|---|
| US-001 | ROLE-001 | 临时粘贴日志、SQL、会议碎片不想起文件名 | 直接新建多个未保存标签页并随时退出 App | 重启后所有草稿原样恢复，零焦虑 | `Cmd+Q` 零弹窗退出；重启后标签顺序、内容与光标位置完整恢复 | SRC-002 | P0 | Notepad++ 最核心肌肉记忆，缺失则失去平替价值 | 无 | included |
| US-002 | ROLE-001 | 查看纯文本、日志或代码片段 | 拖入/打开本地文件并浏览 | 秒开不卡、带行号和基础语法高亮 | 常见后缀自动识别高亮；支持状态栏手动切换语言 | SRC-002 | P0 | 基础阅读效率保障 | 无 | included |
| US-003 | ROLE-001 | 在长日志或多段文本中定位/批量修改内容 | 使用查找/替换面板（普通、正则、跨标签） | 快速定位所有命中项并精准替换 | 支持全部高亮、正则合法性校验、跨当前所有打开标签搜索 | SRC-002 | P0 | Notepad++ 高频刚需 | US-002 | included |
| US-004 | ROLE-001 | 打开来自 Windows 的 GBK 文件或整理杂乱清单 | 一键切换编码重新解释或执行行去重/去空行/排序 | 立刻消除乱码、秒级清洗文本 | 支持 UTF-8 / GBK / UTF-16 重新读取与另存；行操作支持 `Cmd+Z` 撤销 | SRC-002 | P0 | Windows 换 Mac 最高频痛点之一 | US-002 | included |
| US-005 | ROLE-001 | 日常轻量记录与多文档切换 | 在现代 macOS 极简界面下无负担使用 | 像原生 Mac 工具一样顺手，不背 Win32 视觉包袱 | 顶部标签栏 + 底部状态栏 + 系统浅/深色自适应 | SRC-002 | P0 | 决定同事是否愿意长期留用 | 无 | included |

## 4. Requirement coverage

| REQ | US | Requirement | Priority | Scope decision | Source | Coverage | Evidence or gap | DEC / OQ |
|---|---|---|---|---|---|---|---|---|
| REQ-001 | US-001 | 新建未保存标签页自动命名为 `new 1`、`new 2` 递增；编辑时防抖自动落盘到本地会话快照目录 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001, DEC-002 |
| REQ-002 | US-001 | 退出整个 App（`Cmd+Q`）时不弹保存确认框，静默保存所有标签页快照与元数据，下次启动原样恢复 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-002 |
| REQ-003 | US-001 | 手动关闭单个非空未保存标签页（`Cmd+W` 或点 `×`）时，弹出三选一确认（保存 / 不保存丢弃 / 取消）；空标签直接关闭 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-002 |
| REQ-004 | US-002 | 支持文件拖拽、菜单打开、拖到 Dock 图标打开；显示行号、当前行高亮、自动缩进 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001 |
| REQ-005 | US-002 | 按文件扩展名自动匹配基础语法高亮（Plain Text / JSON / XML / HTML / SQL / Markdown / YAML / Shell / Swift / Python / JS / Log），支持状态栏手动切换 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001 |
| REQ-006 | US-003 | 浮层查找/替换条（`Cmd+F` / `Cmd+Option+F`）：支持大小写敏感、整词匹配、正则表达式、全部命中高亮、上一个/下一个、替换/全部替换 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001 |
| REQ-007 | US-003 | 支持在“当前所有已打开标签页”中查找并列出命中结果列表，点击结果直接跳转对应标签页与行号 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001 |
| REQ-008 | US-004 | 状态栏显示当前文件编码与换行符（LF/CRLF），支持以 UTF-8 / GB18030(GBK) / UTF-16 重新解码读取或转换编码后保存 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001 |
| REQ-009 | US-004 | 菜单栏提供高频行处理动作：去除重复行、删除空行、按字典序升序/降序排列；所有操作可单步 `Cmd+Z` 撤销 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-001 |
| REQ-010 | US-002 | 监听已关联本地磁盘文件的外部修改事件：若外部变更，弹窗提示用户选择「重新加载」或「保留当前编辑内容」 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-002 |
| REQ-011 | US-005 | 界面遵循现代 macOS 极简风：顶部轻量多标签栏、主编辑区、底部状态栏；浅色/深色自动跟随系统 | P0 | included | SRC-002 | pending confirmation (for build) | 待 Swift 实现验证 | DEC-003 |

## 5. Roles and permissions（工具类轻量折叠）

> **适配说明**：本产品为纯本地单人工具，无多角色协同与 RBAC 审批流，按单角色 + 系统事件触发器折叠建模。

### 5.1 Roles and data scope

| ROLE | Name | Responsibility | Data scope | Pages | Exceptions owned | Source | Status |
|---|---|---|---|---|---|---|---|
| ROLE-001 | 本地用户（同事 / 个人使用者） | 全部文本编辑、文件打开/保存、查找替换、编码与行处理 | 本机可访问的本地文件与应用草稿快照 | PAGE-001 ~ PAGE-004 | 全部用户确认型异常（丢弃草稿、外部冲突重载、无效正则） | SRC-001, SRC-002 | confirmed |
| ROLE-SYS | 本地系统（macOS 文件监控与生命周期） | 自动防抖快照落盘、应用退出保存会话、监听外部磁盘文件变更 | 应用沙盒快照目录与已打开文件句柄 | 无 UI（触发 PAGE-004） | 磁盘写入失败提示 | SRC-002 | confirmed |

### 5.2 Permission matrix

单角色本地应用，ROLE-001 对全部功能拥有完全权限，无受限角色与权限拒绝状态。

## 6. States and operations

### 6.1 States（核心对象：文档标签页 `DocumentTab`）

| STATE | Canonical state | Role-facing state | Owning object | Responsible actor | Terminal or recoverable | Meaning | Source |
|---|---|---|---|---|---|---|---|
| STATE-001 | `unsaved_empty` | 新建空白（无红点） | DocumentTab | ROLE-001 | recoverable | 刚新建未输入内容，无关联磁盘路径 | SRC-002 |
| STATE-002 | `unsaved_draft` | 未保存草稿（标题带圆点） | DocumentTab | ROLE-001 | recoverable | 无关联磁盘路径但已有内容，已自动写入本地快照 | SRC-002, DEC-002 |
| STATE-003 | `file_clean` | 已保存文件（无圆点） | DocumentTab | ROLE-001 | recoverable | 已关联磁盘路径，内存内容与磁盘一致 | SRC-002 |
| STATE-004 | `file_dirty` | 已修改未保存（标题带圆点） | DocumentTab | ROLE-001 | recoverable | 已关联磁盘路径，有未写回磁盘的改动（同时受快照保护） | SRC-002, DEC-002 |
| STATE-005 | `external_conflict` | 外部已变更（顶部提示条/弹窗） | DocumentTab | ROLE-001 / ROLE-SYS | recoverable | 磁盘文件被外部进程修改或删除，等待用户选择重载或保留 | SRC-002, DEC-002 |
| STATE-006 | `closed` | 已关闭 | DocumentTab | ROLE-001 | terminal | 标签页已从会话移除，关联临时快照已清理 | SRC-002 |

### 6.2 Operations and transitions

| ACT | Operation | Actor (ROLE) | From STATE | Trigger | Guard | To STATE | Next actor | Side effects | REQ / evidence |
|---|---|---|---|---|---|---|---|---|---|
| ACT-001 | 新建标签页 | ROLE-001 | — | `Cmd+N` 或点 `+` | 无 | STATE-001 | ROLE-001 | 分配递增名称 `new N` | REQ-001 |
| ACT-002 | 编辑内容 | ROLE-001 | STATE-001 / STATE-002 | 键入或粘贴非空文本 | 内容非空 | STATE-002 | ROLE-001 | 500ms 防抖写入本地快照 | REQ-001 |
| ACT-003 | 编辑已关联文件 | ROLE-001 | STATE-003 / STATE-004 | 键入、替换或行处理 | 内容与磁盘不一致 | STATE-004 | ROLE-001 | 500ms 防抖写入未保存快照 | REQ-001, REQ-009 |
| ACT-004 | 保存 / 另存为 | ROLE-001 | STATE-001 / STATE-002 / STATE-004 | `Cmd+S` / `Cmd+Shift+S` | 用户选定合法路径且有写权限 | STATE-003 | ROLE-001 | 写回磁盘、清理临时快照、更新标签名 | REQ-001, REQ-008 |
| ACT-005 | 退出整个 App | ROLE-001 | 任意非 terminal 状态 | `Cmd+Q` | 无（不弹窗） | 保持原状态持久化 | ROLE-SYS | 立即刷盘所有快照与标签元数据；下次启动原样恢复 | REQ-002, DEC-002 |
| ACT-006 | 手动关闭空/干净标签 | ROLE-001 | STATE-001 / STATE-003 | `Cmd+W` 或点 `×` | 无未保存内容 | STATE-006 | ROLE-001 | 直接关闭，无弹窗 | REQ-003, DEC-002 |
| ACT-007 | 手动关闭脏标签 | ROLE-001 | STATE-002 / STATE-004 | `Cmd+W` 或点 `×` | 有未保存内容 | 弹窗：保存→STATE-006 / 丢弃→STATE-006 / 取消→原状态 | ROLE-001 | 丢弃时删除对应临时快照 | REQ-003, DEC-002 |
| ACT-008 | 检测到外部修改 | ROLE-SYS | STATE-003 / STATE-004 | 文件系统 mtime/内容变化 | 非本 App 自身保存触发 | STATE-005 | ROLE-001 | 弹出外部变更提示（PAGE-004） | REQ-010, DEC-002 |
| ACT-009 | 解决外部冲突 | ROLE-001 | STATE-005 | 点击「重新加载」或「保留当前」 | 无 | 重载→STATE-003 / 保留→STATE-004 | ROLE-001 | 重载覆盖内存内容；保留则标记脏状态等待用户保存 | REQ-010, DEC-002 |
| ACT-010 | 重新以指定编码读取 | ROLE-001 | STATE-003 | 状态栏选择 GBK/UTF-8 重新解码 | 仅对已关联磁盘且未脏文件直接重读（脏文件先提示） | STATE-003 | ROLE-001 | 按新编码重新解码字节流 | REQ-008 |

### 6.3 Exception and reverse branches

| Scenario (reject / timeout / cancel / retry) | Condition | System handling | Action after recovery | Evidence | Status |
|---|---|---|---|---|---|
| 正则表达式语法错误 | 查找框开启 Regex 且输入非法正则 | 输入框红框提示具体语法错误，禁用“查找/替换”按钮，不崩溃 | 用户修正正则后自动恢复可用 | SRC-002 | confirmed |
| 磁盘文件外部被删除/移动 | `STATE-003/004` 原路径失效 | 触发外部变更提示，告知“原文件已被移动或删除”，允许「保留在编辑器中（转为未保存草稿）」或「关闭」 | 转为 `STATE-002` 或 `STATE-006` | DEC-002 | confirmed |
| 目标编码无法无损保存 | 含特殊字符强制转 GBK 保存 | 弹窗警告有字符将丢失，允许取消或改回 UTF-8 | 回到原状态 `STATE-004` | SRC-002 | confirmed |
| 异常崩溃 / 强杀进程 | 应用非正常退出 | 下次启动自动读取最近一次 500ms 防抖快照恢复所有标签 | 恢复到 `STATE-002` / `STATE-004` | DEC-002 | confirmed |

## 7. Flows

### 7.1 Flow list

| FLOW | Name | Variant | ROLE involved | Nodes map to STATE | Edges map to ACT |
|---|---|---|---|---|---|
| FLOW-001 | 日常多标签记录与无痛退出恢复主流程 | Main | ROLE-001, ROLE-SYS | STATE-001 → STATE-002 → (退出恢复) → STATE-003/006 | ACT-001, ACT-002, ACT-004, ACT-005, ACT-006, ACT-007 |
| FLOW-002 | 外部文件变更冲突处理子流程 | Exception | ROLE-SYS, ROLE-001 | STATE-003/004 → STATE-005 → STATE-003/004 | ACT-008, ACT-009 |
| FLOW-003 | 编码切换与跨标签查找替换子流程 | Subflow | ROLE-001 | STATE-003 ↔ STATE-004 | ACT-003, ACT-010 |

### 7.2 Main flow & Diagrams

```mermaid
stateDiagram-v2
    [*] --> STATE_001_unsaved_empty: ACT-001 新建标签
    STATE_001_unsaved_empty --> STATE_002_unsaved_draft: ACT-002 键入内容(500ms快照)
    STATE_001_unsaved_empty --> STATE_006_closed: ACT-006 关闭空标签(无弹窗)
    STATE_002_unsaved_draft --> STATE_003_file_clean: ACT-004 首次保存
    STATE_002_unsaved_draft --> STATE_006_closed: ACT-007 手动关闭(确认保存/丢弃)
    STATE_003_file_clean --> STATE_004_file_dirty: ACT-003 编辑/替换/行处理
    STATE_004_file_dirty --> STATE_003_file_clean: ACT-004 保存写回磁盘
    STATE_003_file_clean --> STATE_005_external_conflict: ACT-008 外部修改文件
    STATE_004_file_dirty --> STATE_005_external_conflict: ACT-008 外部修改文件
    STATE_005_external_conflict --> STATE_003_file_clean: ACT-009 选择重新加载
    STATE_005_external_conflict --> STATE_004_file_dirty: ACT-009 选择保留当前
    STATE_003_file_clean --> STATE_006_closed: ACT-006 关闭干净标签
    STATE_004_file_dirty --> STATE_006_closed: ACT-007 手动关闭(确认保存/丢弃)
```

> 退出整个 App（`ACT-005`，`Cmd+Q`）对所有非终态均**零弹窗静默持久化**，下次启动恢复至退出前的完全一致状态。

## 8. Confirmed decisions

| DEC | Date | Confirmed rule | Affected artifacts | Supersedes |
|---|---|---|---|---|
| DEC-001 | 2026-12-02 | 锁死 5 项核心为 P0；JSON格式化/折叠、分屏/Diff 放 P1；列编辑放 P2；插件/宏/FTP/复杂主题 Out of Scope | requirements-analysis.md, prototype-spec.md | 无 |
| DEC-002 | 2026-12-02 | 还原 Notepad++ 退出逻辑：`Cmd+Q` 零弹窗静默快照恢复；仅手动关闭单个非空未保存标签页时弹确认；外部改文件弹窗提示重载 | requirements-analysis.md, prototype-spec.md | 无 |
| DEC-003 | 2026-12-02 | 现代 macOS 原生极简风（Apple HIG）：顶部轻量多标签栏 + 底部可点选状态栏 + 浮层查找替换，去 Win32 复古工具栏；采用 Swift/SwiftUI 原生实现 | prototype-spec.md | 无 |

## 9. Pending, deferred, and excluded items

### 9.1 Deferred and out of scope

| Item | REQ | Classification | Reason | Reassess when | DEC / OQ |
|---|---|---|---|---|---|
| JSON/XML 格式化与代码折叠 | — | deferred (P1) | 不阻塞首版可用性，避免膨胀 | 同事试用 P0 满 1 周后 | DEC-001 |
| 双标签分屏与文本对比（Diff） | — | deferred (P1) | 显著增加窗口布局复杂度 | 同事试用 P0 满 1 周后 | DEC-001 |
| 列编辑（多光标块选） | — | deferred (P2) | 低频高复杂度 | P1 完成后 | DEC-001 |
| 插件商店 / 宏录制 / FTP | — | out of scope | 违背轻量工具定位 | 不计划引入 | DEC-001 |

### 9.2 Assumptions

| ASM | Content | Impact if wrong | Who confirms |
|---|---|---|---|
| ASM-001 | 同事日常打开的单文件体量主要在 50MB 以内，超过 20MB 时可自动降级关闭语法高亮以保流畅 | 若同事经常开 500MB+ 日志，需要流式分页读取引擎 | 作者 / 同事试用验证 |

### 9.3 Open questions

无阻塞性未决问题（所有阶段 1–4 门禁已通过）。

## 10. Traceability matrix

阶段 5 已建立维护版追溯矩阵，统一见 [prototype-spec.md](prototype-spec.md#6-traceability-matrix)。
