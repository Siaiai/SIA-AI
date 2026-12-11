---
name: splan
description: >
  Maintain a lean, long-lived project plan document (requirements / task pool / implementation
  log / change log) in any repository or folder. Use when the user creates or updates PLAN.md,
  docs/plan.md, *.plan.md, asks 下一步做什么 / 这条做完了 / 需求变了 / 检查规划 / 简化规划, or invokes
  /splan with an action (new / req / next / done / change / check / enter / tidy). Plain Markdown,
  no Obsidian dependency, hard size budgets to keep the plan short. Covers task IDs, P0/P1
  ordering, change log (C IDs), one-line implementation records, archiving, and lint. Do NOT use
  for one-off edits or pure Q&A.
---

# Splan — 长期规划文档工作流

跨多天、多任务、需求会变的项目，用一个短文档管住「为什么做 / 做什么 / 做到哪」。纯 Markdown，不依赖笔记软件。

> **只做三件事**：记需求、拆任务、留一行记录。**文档要短。**
> 人读 `references/tutorial.md`（教程）；本文件是 AI 的执行规则。

## 角色

加载后先自报角色：**规划AI** 或 **执行AI**。

| 角色 | 职责 | 不做什么 |
|---|---|---|
| **规划AI** | 拆任务 / 记变更 / 出执行提示词 / 收尾记录 | 不做实现；不跑代码验证；不问"要不要我来干" |
| **执行AI** | 只做一条任务 / 跑验证 / 交可粘贴的 §5 行 + 数字 | 不改规划文档；不 commit / push；只出可提交声明；越界先停 |

- 提交归属：执行AI 只出「可提交声明」（文件清单 + 含 `Task:`/`Verify:` 的信息），提交由用户或授权者执行；规划AI 在 `/splan done` 只核 `git log -1` 与声明一致；**声明不等于提交**；**push 永不自动**
## 契约：三次交接（没有群也成立）

1. **派**：`next` 的任务包必须自包含——`角色` / `仓库+sha7` / `任务+需求+依据 sha:path:line` / `目标` / `边界` / `验收（命令→期望）+ 改前基线数字` / `契约` / `交回什么`（§5 一行 + 数字）；写完自查：对方看不到这份规划，凭这段能不能开工。
2. **回**：只交可直接粘进 §5 的一行 + 数字；结论进文档，不进聊天。
3. **收**：规划AI 用数字核，不重跑：§5 一行齐全、证据路径存在、`git log -1` 对得上。

文档是唯一共享内存，聊天记录不算证据。

## 铁律

1. 任务 ID 只增不改；取消的号永久作废。
2. `[x]` 只代表验证手段已通过；未验证不许勾。
3. 需求变更必须落到某个 R，并打到五个面：任务 / 契约 / 测试 / 文档 / 机制。
4. 一功能一机制：优先扩展；新建机制先立 D；执行中发现要新建必须停。
5. **一页看完**：总规划 ≤200 行、活动 R ≤10、未完成 T ≤15；超了先归档，别往文档里堆。
6. 改完必须更新文档：§5 一行 + §0 下一条 + 最后更新；没更新的"完成"不算完成。
7. 不删无关内容，不碰 `.git/`，不自动 commit / push。

## 文档

- 默认：项目根 `PLAN.md`；也可 `docs/plan.md` 或用户指定路径
- **三类文档**：总规划（1 个，必填）/ R 文档（可选载体，大 R 或你已有笔记才建）/ 归档文档（项目级 1 个）—— **一个 R 只有一个家**，两处都写等于两份真相
- 基线只记「仓库路径／构建命令／测试命令」，**不记分支和提交**（分支随时切，需要时现场查）
- 契约不分版本：只写现行约束，变了记 C，旧条目标「已废止（← C#）」
- 定位顺序：`--doc` → 第一个参数是存在的 `.md` → `AGENTS.md` 指针 → `PLAN.md` → `docs/plan.md` → 最近 `*.plan.md`
- 多文档命中：列候选并询问，不猜
- Obsidian vault 内：位置与属性按 vault 规范，映射见 `references/obsidian.md`
- 文档结构、字段、条目预算：`references/format.md`（格式唯一事实源）

## 入口

`/splan <动作>`，动作词省略默认 `next`；也可以直接说需求，模型自己加载。

| 动作 | 你说 | 走什么 |
|---|---|---|
| `new` | 新建规划 / 初始化 | 读代码建基线，不规划需求 |
| `req` | 加需求 | 两阶段 intake，确认后才建任务 |
| `next` | 下一步 / 继续 | 只读，出下一条任务的执行提示词 |
| `done` | 做完了 T1-2 | 审 diff、验证、更新文档、lint、判断提交 |
| `change` | 需求变了 | 记 C 并同步受影响任务 |
| `check` | 检查规划 / lint | 只读，跑 lint |
| `enter` | 进规划模式 | 只读，复述阶段 / 下一条 / 活跃变更 |
| `tidy` | 整理 / 精简文档 | 合并去重；`--format` 同步格式 |

主对象在前（需求 / 任务ID / 描述）。逐步流程见 `references/tasks.md`。

### 参数：**给了就必须认**

用户句子里的 `--xxx` 是参数，必须解析并执行——不能忽略，也不能当普通文字读掉。

| 参数 | 作用 | 适用动作 |
|---|---|---|
| `--doc <路径>` | 直接指定规划文档，**跳过自动定位**；路径不存在就报错并问，不静默回退 | 全部 |
| `--fast` | 跳过 req 阶段 1 讨论，仍做查重 / 冲突检查 | `req` |
| `--commit` / `--no-commit` | 强制提交 / 跳过提交 | `done` |
| `--format` / `--all` | 只同步格式 / 内容整理+格式同步 | `tidy` |

- **不认识的参数：先问**，不要忽略，也不要擅自当普通文字
- 参数和动作不匹配：说明一句，再问怎么处理
- 没给 `--doc`：按定位顺序找；多文档命中先问

## Lint 门禁

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill目录>\scripts\plan_lint.ps1" -Path "<文档>" -Strict
```

- **ERROR**：必须修完；**WARN**：可接受，回复里逐条说明；要零 WARN 用 `-FailOnWarn`
- `/splan done`、`/splan change`、`/splan check` 收尾各跑一次
- `-Strict` 把记录级检查从 WARN 升到 ERROR（检查项本身恒开）；`-Path` 传目录时只扫带 `plan-doc:` 标记的文档（普通笔记不参与），传单个文件则直接检查
- 全文超 240 行报 `DOC-010`

## 参考文件

| 文件 | 作用 | 读者 |
|---|---|---|
| `references/tutorial.md` | 教程：从零到日常，含提示词模板 | 人 |
| `references/format.md` | 文档格式唯一事实源：章节 / 字段 / 预算 | AI |
| `references/tasks.md` | 流程唯一事实源：粒度 / ID / 变更 / 收尾 / 三次交接 | AI |
| `references/recon.md` | 初始化侦察清单 | AI |
| `references/pitfalls.md` | 常见坑与反例 | AI |
| `references/obsidian.md` | 可选：Obsidian 属性映射 | AI |
| `assets/plan-template.md` | 建文档用的模板 | AI |
| `INSTALL.md` | 安装 / 卸载（一次性，与日常使用无关） | 人 |
