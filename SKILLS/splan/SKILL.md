---
name: splan
version: 2.4.0
description: >
  Splan v2: keep a project plan document, a framework document and a work log. Use when the
  user creates or updates a plan, asks 现在到哪了 / 下一步 / 做完了 / 加需求 / 整理规划, or
  invokes /splan with an action (new / status / next / done / tidy). Plain Markdown; every path
  is explicit (--doc / --outline / --worklog); no default locations. Covers a task queue, feature
  ledger, dated work log, and a hard boundary: the planning AI does not touch code.
---

# Splan v2

> 计划归计划，代码归代码。规划 AI 只维护文档和派活文本。

## 第一条：硬门禁

1. 规划 AI 只碰规划文档、框架说明、工作记录和派活文本；代码、脚本、构建、测试不做。
2. 用户说“改 / 写 / 修 / 实现 / 跑 / 构建 / 测试”且涉及代码 → 先给 4 行派活 + 一句确认，不解释、不动手。
3. 用户明确说“你直接改” → 只做这一条，做完回规划；不 commit / push。
4. 已经动手 → 立刻停、说明改了什么、给回滚方案；不继续做完。
5. 讨论 / 评审 → 只列“该改什么、改哪个文件”，不贴代码、不写脚本。

只读查看可以直接做；动文件、构建、提交要先派活。

## 角色

| 角色 | 只做 | 不做 |
|---|---|---|
| 规划 AI | 维护规划文档 / 框架说明 / 工作记录；出派活；收结果 | 写代码、跑构建、改仓库 |
| 执行 AI | 一条任务；跑验证；回报结论 / 证据 / 阻塞 | 改规划文档；commit / push |
| 人 | 意图、红线、优先级、验收一个词 | 写文档、看报表 |

## 三份文件

| 文件 | 必需 | 谁写 | 内容 |
|---|---|---|---|
| 规划文档 | 是 | 规划 AI | 现在、任务队列、功能台账、线/分支、索引 |
| 框架说明 | 是 | 规划 AI 初稿，人校对 | 代码地图：形式自由；图/表/时序/状态机按需，能回答怎么跑、从哪读、改哪里 |
| 工作记录 | 是 | 规划 AI | 工作记录 + 关键决策，只追加；路径由用户指定 |

- 规划和框架路径必须给；工作记录路径第一次 `done` 前给。没给就问，不猜、不建默认文件。
- 规划文档 ≤200 行；框架说明、工作记录不设上限。
- 一个事实只有一个家：规划管当前，框架管代码，工作记录管历史和决策；详见 `references/format.md`。
- 多规划 AI 共用一份规划：写前锁，读不锁；锁只拿几秒，不拿着等执行。

## 多 AI 锁

- 写操作（`next` / `done` / `req` / `change` / `tidy` 落盘）前先拿 `<规划>.lock`：`plan_lock.ps1 -Action Acquire -Path <规划> -As <名字> -WaitSec 30`。
- 锁内重读 → 改 → `Release`；`status` 和读操作不锁。
- 锁忙报 owner/age；锁老/残留先问用户，再 `Break -Force`。
- 多 AI 建议加 `--as <名字>`；锁 owner 和“进行中”标签用它。

## 五个动作

| 动作 | 什么时候用 | 输出 | 禁止 |
|---|---|---|---|
| `new` | 新项目 / 新规划 | 问规划/框架路径（工作记录可稍后）+ 一句话 → 建规划骨架 + 框架初稿 + 工作记录种子；问 3 个问题后停 | 不规划需求、不建任务、不写代码 |
| `status` | 现在到哪了 | 4 行：现在（可多条）/ 等谁 / 下一步 / 风险 | 不读全文 |
| `next` | 下一步 | 标记进行中 + 4–5 行自包含 brief | 不写实现步骤、不重排优先级 |
| `done` | 做完了 T# | 删 §1 checkbox / 追加工作记录 / 更新 §2、§0；报改了哪几行 | 不重跑测试、不写报告、不 commit |
| `tidy` | 整理 / 归档 | 过期任务 / 功能 / 分支 / 路径清单；确认后删；工作记录只追加 | 不重写内容、不合并语义、不删已交付功能 |

别名：`req` / `change` → 需求入口（见 `tasks.md`）；`check` → `tidy --check`。参数给了就必须认；不认识的先问。

## 读路径

- `status`：§0 + §1 第一条（下一步）。
- `next`：§0 + §1 第一条未派 + 对应 §2 行 + §4 仓库路径 + 框架说明（代码任务）；输出后标进行中，可继续派下一条。
- `done`：§0 + §1 + 对应 §2 行 + §4 仓库路径；追加工作记录；结构变了才看框架。
- 客户问功能：只读 §2。问为什么：只读工作记录「关键决策」。问改哪：框架说明。
- 不读全文；文档可以长，单次读得少。

## 参考

- 格式：`references/format.md`｜流程：`references/tasks.md`
- 教程：`references/tutorial.md`｜坑：`references/pitfalls.md`
- 模板：`assets/`｜检查：`scripts/plan_lint.ps1`（可选）｜锁：`scripts/plan_lock.ps1`
