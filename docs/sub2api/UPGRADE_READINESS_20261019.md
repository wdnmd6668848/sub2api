# Sub2API v0.2.17 Upgrade Pre-Mutation Report

生成时间：2026-10-19

结论：**历史准备报告**。第一、第二项交付已完成；第三项生产升级已在 2026-10-20 执行并通过硬验收，当前事实以 [UPGRADE_RECORD_20261020.md](UPGRADE_RECORD_20261020.md) 为准。本文保留当时的候选和阻断证据，不再代表当前生产状态。

## 目标与来源

- 官方稳定版：`v0.2.17`，发布于 2026-10-16T04:41:43Z，非 draft、非 prerelease。
- tag 对象：`6d6c4e701a463dcf83c261e8428e93423d6c0b3e`。
- tag 最终提交：`060d0160417782cd962a0c7f460f6cd4565d4916`。
- 本地源码依据：`.studio-work/integrated-v0.2.13`，HEAD `6adad67c0`，另有未提交的生图模型优先顺序实现。

## 已完成的源码盘点

- 相对于官方 `v0.2.13`，集成记录包含 45 个文件差异，覆盖三个工作台、图片历史、视频缓存、严格生图门禁、视频分组绕过、账号调度恢复、i18n、CSP、Caddy、Compose 和低内存构建。
- 生图模型优先顺序增加管理员 UI、设置持久化、网关侧模型循环和可降级错误分类。
- 纠正旧文档：用户生图工作台当前只有 1 张参考图；图片历史 API 才允许 1-4 张结果。
- 当前本地 `deploy/Caddyfile` 是示例配置；真实生产 Caddy 来源需从服务器和提交 `26d9e2c20` 核对。
- `v0.2.17` 仍没有严格生图分组与 `schedulable` 恢复补丁，必须重放；图片账号 failover 继续采用上游实现。
- `v0.2.13..v0.2.17` 改动 552 个文件，包含迁移 `242`-`245`。共享文件冲突点在 `Dockerfile`、`config.go`、`GroupsView.vue`。

## 本次新增或更新的权威文件

- `docs/sub2api/CUSTOMIZATION_AUDIT_20261019.md`：证据、目标差异、风险与事实纠正。
- `docs/sub2api/CUSTOMIZATIONS.md`：行为契约与源码定位。
- `docs/sub2api/customization-manifest.json`：20 条机器可读条目。
- `docs/sub2api/UPGRADE_WORKFLOW.md`：九道生产门禁与 Replay Ledger 要求。
- `docs/sub2api/CANDIDATE_REPLAY_RUNBOOK.md`：陌生 Agent 的候选重放操作手册。
- `docs/sub2api/REPLAY_LEDGER_v0.2.17.md`：当前逐项升级决策表。
- `docs/sub2api/DEPLOYMENT_AND_ROLLBACK.md`：迁移和回滚边界。
- `docs/sub2api/EVIDENCE_INDEX.md`：不可变版本证据和完整产物索引。
- `docs/sub2api/TAKEOVER_DRILL.md`：陌生 Agent 的只读接管演练。
- `docs/sub2api/SECRET_SAFE_ENV_HANDLING.md`：Compose/`.env` 脱敏规则。
- `scripts/sub2api/audit-customizations.sh`：候选目标、来源和定制锚点审计。
- `scripts/sub2api/collect-server-baseline.sh`：秘密安全、只读的生产基线采集。
- `scripts/sub2api/preflight-upgrade.sh`：加入候选审计和服务器基线证据门禁。
- `scripts/sub2api/verify-upgrade.sh`：加入迁移号与更严格版本验收。
- `D:\Codex\.codex\skills\sub2api-upgrade\SKILL.md`：陌生 Agent 的统一入口 skill。

## Skill 分发副本

为了避免服务器项目目录被新候选覆盖后 skill 断链，当前权威文档、脚本和 manifest 也已复制到 skill 包内：

- `references/`：审计、定制、部署、工作流、replay ledger 和 readiness report 的副本。
- `scripts/`：四个升级/审计脚本的副本。

更新任何权威文件后，必须运行 skill 包的自检，确认服务器项目与 skill 包内容仍一致。

## 公网只读观察（2026-10-19）

从本机直接访问 `https://43.128.2.235.sslip.io`：

- `/health`、`/`、`/image-studio`、`/video-studio`、`/image-canvas` 均返回 HTTP 200。
- 响应头存在 `media-src 'self' blob: data: https:`，并由 Caddy 代理。
- DNS 将 `43.128.2.235.sslip.io` 解析到 `43.128.2.235`；22 端口可连通。

这证明公网服务和定制路由至少仍可达，但不证明当前源码 HEAD、镜像 ID、数据库 schema、Caddy 文件或闲鱼容器状态。

## 验证现状

- JSON manifest 可解析且 ID 唯一。
- 四个 Bash 脚本通过 Git Bash `bash -n` 语法检查。
- skill 通过官方 `quick_validate.py`。
- 当前 v0.2.13 快照运行候选审计会按设计失败，因为它不包含 v0.2.17 提交和迁移；这个失败不能当作生产故障，只表示历史快照不是有效候选。独立的 v0.2.17 候选已通过严格静态审计，报告与指纹见 `CANDIDATE_VERIFICATION_20261019.md`。

## 用户/维护者下一步

在本机 `$HOME\.ssh`（Windows 为 `C:\Users\<你>\.ssh`）配置服务器对应的私钥，或用已授权的终端会话保持登录；建议先在本地终端成功执行一次不带写操作的 `ssh ubuntu@43.128.2.235 hostname`。后续 Agent 使用现有 identity 即可，不需要在聊天中提供密码。

## 本地候选进展

已在独立 worktree `.studio-work/upgrade-v0.2.17` 建立并提交 `upgrade/v0.2.17-custom` 候选；测试过的候选标签 `candidate-v0.2.17-20261019` 指向 `0183d895d0b02c631a39a2d5390add23c71d2eee`；分支 HEAD 可能包含后续文档提交。前端 `vue-tsc`、i18n 完整性、生产构建、相关设置测试 61/61、Go `cmd/server` 编译、`internal/service` / `internal/handler` 全包测试及串行 `go test ./...` 均通过；严格静态审计也通过。Linux 发布二进制已交叉编译并核验；镜像构建、真实功能和可信生产门禁仍未通过。候选详细证据见 `CANDIDATE_VERIFICATION_20261019.md`。

Go 测试/编译与全仓 `go vet` 已完成；本机 Docker 在最终链接阶段崩溃，镜像构建仍未通过，也未做真实工作台功能测试。本机再次复核没有新增 SSH 私钥；现有 `known_hosts` 只证明历史主机记录。生产切换仍未发生。

## 阻断项

1. 未建立经过主机身份确认的服务器 SSH 会话。
2. 未采集服务器实时 HEAD、运行镜像 ID、Compose、Caddy、数据库迁移和闲鱼状态。
3. 本地 v0.2.17 候选已通过源码测试，但尚未在服务器构建候选镜像或完成真实功能验证。
4. 未创建并校验生产 PostgreSQL 备份。
5. 因此没有构建生产候选镜像、没有切换容器、没有执行上线硬验收、没有生成生产升级记录。

下一步只需要一条可信、非交互的服务器访问通道（不使用旧脚本硬编码或 Xshell 密码字段），就可以从 `collect-server-baseline.sh` 开始继续。不要告诉用户把凭据粘贴到聊天中；应在本机配置 SSH identity，或直接建立已授权会话。拦截条件是“可信主机与状态基线缺失”，不是本地盘点缺少更多文档。

## 当前恢复点（2026-10-19）

- 盘点、权威文档、20 条 manifest、升级 skill 和本地 `v0.2.17` 候选均已完成。
- 测试标签：`candidate-v0.2.17-20261019`，代码基线提交 `0183d895d0b02c631a39a2d5390add23c71d2eee`。
- 串行全仓 Go 测试、`go vet ./...`、前端类型/i18n/生产构建和严格候选审计均通过。
- Linux `amd64` release 二进制已核验并包含全部 7 个定制锚点。
- 该恢复点当时生产未变更。2026-10-20 已通过可信 `ubuntu` 会话和 `sudo -n` 完成服务器候选验证、数据库备份、切换与硬验收；当前生产事实见 `UPGRADE_RECORD_20261020.md`。
- 不得复用旧脚本、Xshell 密码字段或聊天中的认证信息；不得删除数据卷、重建闲鱼容器或执行 `docker compose down -v`。
