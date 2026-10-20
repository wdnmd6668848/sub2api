# Upgrade Evidence Index

生成日期：2026-10-19

本页集中记录不可变版本身份和证据边界，方便陌生维护者复核。

## 版本身份

| 项目 | 值 |
| --- | --- |
| 官方仓库 | `https://github.com/Wei-Shaw/sub2api` |
| 当前历史基线 | `v0.2.13` |
| 当前历史基线 commit | `3040209f205472038c1ba745a1bedd2edd9053b1` |
| 目标官方 release | `v0.2.17` |
| 目标 release 时间 | 2026-10-16T04:41:43Z |
| 目标 tag 对象 | `6d6c4e701a463dcf83c261e8428e93423d6c0b3e` |
| 目标最终 commit | `060d0160417782cd962a0c7f460f6cd4565d4916` |
| 目标 commit 时间 | 2026-10-16T12:28:11+08:00 |
| 本地集成 HEAD | `6adad67c064e2a1f41184f1486d16a20dc7f0029` |
| 本地定制记录 | `c374773a30178a0f1ae085a33d2af17bac66926b` |

官方 release API 已确认目标版本 `draft=false`、`prerelease=false`。tag 对象哈希不能代替最终提交哈希；两类值都保留在升级记录中。

## 证据边界

- A 级：官方 tag 与本地源码直接差异，可复核行为。
- B 级：历史部署记录、历史提交或补丁，但不证明今天的服务器状态。
- C 级：临时脚本、旧文档或推断，只能作为调查线索。
- 本地 `v0.2.13` 快照有未提交改动；不能只看 Git 历史恢复全部行为。
- 当前服务器状态仍需可信、实时、只读采集。

## 硬门禁摘要

1. 官方稳定 release 与 tag 最终 commit 已确认。
2. 候选必须从干净 worktree 建立，并通过唯一清单和候选审计。
3. 全部定制条目必须有 replay 决定与验收证据。
4. PostgreSQL 备份必须非空并记录大小与 SHA-256。
5. 目标迁移 `242`-`245` 必须实际确认应用。
6. 只替换 `sub2api` 容器，不碰持久化数据、Caddy 或闲鱼容器。
7. 回滚前必须确认旧应用能读取迁移后的 schema，不能盲目恢复数据库。

## 权威文件清单

升级相关文档与脚本都在 `docs/sub2api/` 和 `scripts/sub2api/`：

- `EVIDENCE_INDEX.md`：版本身份与证据边界。
- `CUSTOMIZATION_AUDIT_20261019.md`：完整盘点与冲突分析。
- `CUSTOMIZATIONS.md`：面向维护者的行为说明。
- `customization-manifest.json`：机器可读的 20 条定制/门禁条目（其中 15 条应用定制、2 条部署约束、1 条上游原生、2 条升级门禁）。
- `UPGRADE_WORKFLOW.md`：生产升级门禁。
- `CANDIDATE_REPLAY_RUNBOOK.md`：候选 worktree 与重放操作。
- `REPLAY_LEDGER_v0.2.17.md`：当前升级逐项决定表。
- `DEPLOYMENT_AND_ROLLBACK.md`：部署与回滚边界。
- `UPGRADE_READINESS_20261019.md`：历史准备阶段的 ready / blocked 记录。
- `TAKEOVER_DRILL.md`：陌生 Agent 的只读接管演练。
- `CANDIDATE_VERIFICATION_20261019.md`：v0.2.17 候选的历史测试记录。
- `UPGRADE_RECORD_20261020.md`：本次生产升级的权威结果、备份和验收证据。
- `CURRENT_STATE_20261021.md`：当前恢复点、最终候选、证据哈希和已知限制。
- `SECRET_SAFE_ENV_HANDLING.md`：Compose/`.env` 的脱敏与键集合审计。

这些文件的副本在 skill 的 `references/`，脚本副本在 `scripts/`；`check-package-sync.sh` 比较项目权威文件与 skill 副本。项目根的 `AGENTS.md` 仍规定任何升级前必须读取四份核心文件。

## Release 证据

官方 release API 查询：

- URL：`https://api.github.com/repos/Wei-Shaw/sub2api/releases/tags/v0.2.17`
- tag：`v0.2.17`
- 发布时间：`2026-10-16T04:41:43Z`
- `draft=false`、`prerelease=false`
- `target_commitish=main`
- tag 对象：`6d6c4e701a463dcf83c261e8428e93423d6c0b3e`
- 解析后提交：`060d0160417782cd962a0c7f460f6cd4565d4916`

## 源码证据命令

可在本地集成仓库复现主要盘点结果：

```bash
git diff --name-status v0.2.13..c374773a3
git diff --stat v0.2.13..c374773a3
git diff v0.2.13..v0.2.17 -- Dockerfile backend/internal/config/config.go frontend/src/views/admin/GroupsView.vue
git diff --name-status v0.2.13..v0.2.17 -- backend/migrations
```

生图模型优先顺序在 `integrated-v0.2.13` 工作区中尚未提交，必须直接读取工作区文件与 diff，不能只运行 `git show HEAD`。

## 本地候选结果

候选目录：`.studio-work/upgrade-v0.2.17`

- 候选分支：`upgrade/v0.2.17-custom`。
- 候选代码基线：`b05006826589980dfdf050f8d7fbd235fd164a00`（后续只改文档/门禁，无产品代码变更）。
- 候选标签：`candidate-v0.2.17-20261019` → `0183d895d0b02c631a39a2d5390add23c71d2eee`（完成源码测试、Linux 发布二进制和严格审计；后续只追加文档）。
- 分支 HEAD 可能包含后续文档提交；使用测试过的候选代码时以该 tag 为准。
- 官方基础：`060d0160417782cd962a0c7f460f6cd4565d4916`。
- 前端类型检查、i18n 测试、生产构建通过。
- 前端设置相关测试 61/61 通过。
- 严格静态候选审计通过。
- 生产状态：2026-10-20 已在服务器构建镜像、切换并硬验收通过；真实登录用户的生图、视频和账号恢复操作仍属单独的人工功能验收。
- `go test ./... -p 1` 与 `go vet ./...` 已通过。
- 严格审计报告：`candidate-audit-20261019.txt`，6948 bytes，SHA-256 `37BFD20C49C1B012A2B17D983E2B2F1ED0CEF116C85385D2D019D1094E96F8CD`。
- 构建产物指纹见 `CANDIDATE_VERIFICATION_20261019.md` 的 `构建产物指纹`。
- Linux amd64 release 二进制已通过 go version -m 架构/commit/embed 检查，并包含全部定制资源；SHA-256 见候选报告。

详情：`CANDIDATE_VERIFICATION_20261019.md`。

## 候选版本锚点

- 测试标签创建时间可用 `git log -1 --format=%ad --date=iso-strict candidate-v0.2.17-20261019` 复核。

- 测试标签：`candidate-v0.2.17-20261019`。
- 测试标签提交：`0183d895d0b02c631a39a2d5390add23c71d2eee`（也是 Linux 发布二进制的 vcs.revision）。
- 分支 HEAD 可继续更新文档；构建代码应固定使用该测试标签或记录实际构建 HEAD。
- 分支 `upgrade/v0.2.17-custom` 的 HEAD 可能继续包含文档提交；生产候选构建应优先使用测试标签或记录实际 HEAD。

## 待补强证据

- 在服务器构建候选镜像（本机 Docker Desktop 在最终链接阶段异常退出）。
- 真实用户级生成、历史、视频、账号恢复测试。
- 可信主机基线与生产切换。
- 候选镜像 ID 与 `COMMIT` 构建参数。
- 服务器候选 Docker build 完整输出。
- PostgreSQL dump 大小与 SHA-256。
- 生产 schema migration 实际结果。
- Caddy 与 Compose 的生产文件校验和。
- 线上入口静态资源的本地/远端 SHA-256 对比。
- 升级后 Postgres、Redis、Caddy、闲鱼容器的启动时间/health 对比。

## 结果状态

本地盘点、文档、manifest 和 skill 已完成；`v0.2.17-custom` 已于 2026-10-20 上线并通过硬验收。生产版本、镜像 ID、数据库备份、迁移、边界容器和回滚镜像证据见 `UPGRADE_RECORD_20261020.md`。`UPGRADE_READINESS_20261019.md` 只保留历史准备阶段的阻断记录。
