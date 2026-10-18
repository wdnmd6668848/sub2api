# Candidate Verification Report: v0.2.17-custom

日期：2026-10-19

候选 worktree：`.studio-work/upgrade-v0.2.17`

分支：`upgrade/v0.2.17-custom`

基础官方提交：`060d0160417782cd962a0c7f460f6cd4565d4916`

候选代码提交：`b05006826589980dfdf050f8d7fbd235fd164a00`。完整候选 HEAD 以 worktree 当前 `git rev-parse HEAD` 为准。

当前候选代码提交：`b05006826589980dfdf050f8d7fbd235fd164a00`（代码；后续提交只改文档/门禁）

其后还有只涉及文档、manifest、审计脚本和 `.gitignore` 的提交。实际候选 HEAD 以 `git -C .studio-work/upgrade-v0.2.17 rev-parse HEAD` 为准。

## 已通过

- 干净官方 tag worktree 建立成功。
- 前端依赖安装成功。
- `pnpm run typecheck`（`vue-tsc --noEmit`）通过。
- `pnpm run check:i18n`：3/3 测试通过。
- `pnpm exec vite build` 通过。
- 构建产物包含：生图工作台、视频工作台、创作画布、商品换背景、继续改这张、服务器每位用户仅保留最近 2 个视频。
- 前端设置相关测试 4 个文件、61/61 通过。
- 严格候选审计（`REQUIRE_REPLAY_EVIDENCE=true`）退出码 0。
- 审计报告：`candidate-audit-20261019.txt`，6837 bytes，SHA-256 `575148AA78D0B203AFFD75B72EAF03E6C379EC097ACAD0B914C147B2404852F9`。

## 仍未通过 / 不能宣称完成

- 本机没有 Go 工具链，未运行后端 `go test` / `go build`。
- 本机 Docker daemon 未启动，未构建候选镜像、未做容器内嵌资源检查。
- 生图模型优先链对 `v0.2.17` 的 `openai_images.go` 是高风险合并（309 行新增、234 行删除），必须先通过 Go 编译、聚焦网关测试和真实模型切换验证。
- 图片历史、视频缓存、账号恢复、严格分组与视频绕过均需 Go 测试和运行时验证。
- 没有可信 SSH 主机级基线，不能确认线上源码 HEAD、镜像 ID、迁移状态、Caddy 文件或闲鱼边界。
- 因此未创建生产数据库备份、未切换生产容器、未执行线上硬验收。

## 下一步服务器门禁

1. 用服务器上的 Go/Docker 环境构建此候选。
2. 运行后端测试与前端检查，并保存原始日志。
3. 启动候选容器，验证三个工作台和 API。
4. 完成 PostgreSQL 备份与 `pg_restore --list` 可读性检查。
5. 核验 `242`-`245` 迁移、CSP、静态资源 hash、闲鱼容器和回滚镜像。
