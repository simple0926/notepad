# `business-prototype-design` Skill 实战体检与优化报告

> 实测场景：用 `business-prototype-design` 跑「Mac 原生版 Notepad++」阶段 1–5 规范设计
> 体检日期：2026-12-02
> 检查对象：`/Users/fantexi/.gemini/config/skills/business-prototype-design/`

---

## 一、版本核查（事实）

- **Skill 本体版本**：**未声明**（`SKILL.md` frontmatter 与 `agents/openai.yaml` 均无 `version` 字段；本地文件落盘时间 `2026-11-26 12:22`）。
- **交接契约版本**：`business-prototype-handoff/1.0.0`（见 `references/handoff-contract.md` 第 3–4 行）。
- **架构世代**：属于“总编排器 + 8 个独立子 Skill + 本地 fallback + 自动化校验脚本（`validate-traceability.py` / `build-standalone.mjs` / `validate-standalone-html.py`）”的模块化编排架构。

---

## 二、实战中验证出的核心优点

1. **强 ID 追溯体系非常抗返工**：`SRC → US → REQ → DEC → STATE/ACT → FLOW → PAGE → AC` 一条线串起来，写完阶段 5 后能一眼看出每条需求落在了哪个界面、对应哪条验收标准，几乎不会漏掉边界条件（比如这次通过 `STATE-005` 立刻锁住了“外部修改/删除文件冲突”分支）。
2. **门禁清晰、不强行仪式化**：支持从最早未满足的门禁切入，且明确“合并成最小文档集（`requirements-analysis.md` + `prototype-spec.md`）”，不会为了流程感生成 8 个碎片文件。
3. **单题高影响追问纪律好**：规则明确只问“会改变数据模型、状态语义、页面清单或系统边界”的问题，和 `/grill-me` 配合体感顺滑。
4. **编排器自包含容错强**：即使某个子 Skill 没装或规则有差异，总编排器都能靠 `references/` 本地 fallback 兜底跑通。

---

## 三、实战中撞出来的 5 个具体缺点（附证据）

| 编号 | 缺点 | 本次实战中的具体撞墙现场 | 严重度 |
| :--- | :--- | :--- | :---: |
| **CON-1** | **强绑定「多角色 ToB 后台 CRUD」，缺少「单角色/工具类轻量轨」** | 做 Mac 版 Notepad++ 时，模板强行带出 `§5.2 Permission matrix`、`§3.2 15列表单字段`、`§3.4 Filters, table, and operations`、`§4 Web admin / Dashboard / App`。文本编辑器没有审批角色、分页列表和 CRUD 表单，只能手动折叠改写模板。 | 高 |
| **CON-2** | **校验脚本 `validate-traceability.py` 只能在阶段 8 跑，且硬编码英文表头** | 查看 `scripts/validate-traceability.py`（L59-70, L142）：① 必须传 `acceptance-report.md`，无法在阶段 5 结束时提前校验 `requirements-analysis.md ↔ prototype-spec.md` 的 ID 闭环；② 表头匹配硬编码英文小写（如 `confirmed input`、`artifact/version`），中文表头会静默漏检。 | 高 |
| **CON-3** | **原型边界与原生工程落地存在断层** | `SKILL.md` 将架构与生产代码完全排除，阶段 5 `prototype-spec.md` 模板里没有「桌面/原生交互约束区」（快捷键矩阵、本地持久化路径、崩溃恢复、大文件性能底线），本次不得不手动新增 §4 补齐。 | 中 |
| **CON-4** | **Skill 本体缺少版本号与 Changelog** | 只有 `handoff-contract.md` 标了 `1.0.0`，`SKILL.md` 没写 `version`，后续你自己迭代升级 Skill、给公众号写《更新日志》时难以追踪哪一版修了什么。 | 中 |
| **CON-5** | **未提供「阶段 6–8 切出到原生开发」的标准收口契约** | 当用户决定跳过网页 HTML 原型直接写 Swift/SwiftUI 时，`handoff-contract.md` 的 `next_stage` 枚举只认 `business-prototype-build` 或 `none`，缺少对外部工程 Skill/开发的标准 handoff 状态说明。 | 低 |

---

## 四、具体可落地的优化方案（按优先级排序）

### P0（最值得马上改）
1. **在 `references/process-and-gates.md` 增加「Utility / Single-Actor Track（工具类轻量模式）」**
   - 触发条件：单角色、无审批流、无 RBAC 权限矩阵的个人工具/桌面端/小工具。
   - 折叠规则：阶段 3 自动将「角色权限矩阵」替换为「核心对象状态机 + 系统生命周期事件」；阶段 5 将「列表筛选/15列表单」替换为「画布区域 + 快捷键/操作矩阵 + 本地 I/O 约束」。
2. **给 `scripts/validate-traceability.py` 增加 `--stage spec` 模式**
   - 允许在阶段 5 刚结束时就跑一次机器门禁：校验 `requirements-analysis.md` 里所有 `included` 的 `REQ-*` 是否 100% 映射到 `prototype-spec.md` 的 `PAGE-*` 和 `AC-*`，不用等到阶段 8 才发现漏需求；同时兼容中英双语表头别名映射。

### P1（建议下一版补齐）
3. **在 `SKILL.md` frontmatter 增加 `version` 字段**（例如 `version: 1.1.0`），并在仓库根目录维护精简 `CHANGELOG.md`，把“契约版本”与“Skill 行为版本”解耦。
4. **在 `assets/delivery-templates/prototype-spec.md` 增加可选的「原生/桌面端交互约束节」**（快捷键表、本地存储路径、性能与降级底线），让它不仅能交付 HTML 原型，也能直接作为 Swift/Electron/Tauri 开发的精准输入。

### P2（锦上添花）
5. **扩展 `handoff-contract.md` 的 `next_stage` 说明**：允许填写 `external-engineering-handoff`（当用户明确跳过阶段 6–8 原型封装、直接进入生产开发时），保持 8 阶段看板和契约状态语义一致。
