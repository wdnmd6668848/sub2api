# Candidate Verification Report: v0.2.17-custom

日期：2026-10-19

候选 worktree：`.studio-work/upgrade-v0.2.17`

分支：`upgrade/v0.2.17-custom`

基础官方提交：`060d0160417782cd962a0c7f460f6cd4565d4916`

候选代码提交：`b05006826589980dfdf050f8d7fbd235fd164a00`。完整候选 HEAD 以 worktree 当前 `git rev-parse HEAD` 为准。

## 构建产物指纹

| 文件 | SHA-256 |
| --- | --- |
| `index.html` | `8BACF1892B6A2CC4C80C870D3C76026F1A4632CFF0A3197F45461190BFF1206B` |
| `ImageStudioView-8xpis2Hr.js` | `EEDB347A276B1900B07FBE9B9ED9E024AE24F80EDD1E38DA1714A4E05C76E359` |
| `VideoStudioView-swZhWJv-.js` | `9EBF3FE889C21FFB81762869D2EF823DB91B681AFFFE7A6A1C7266A1390B1EF0` |
| `ImageCanvasView-pV7vta4h.js` | `31DFF80B19A3B96E4BFFEC5BFFF74F44E38E965CC2D6C337D96EF1F8203CBF0C` |
| `SettingsView-DhbdjBSH.js` | `FB2C74E8DE8C044D2D3BCDED5900D354B5B008ABA0FA242215E20E158BF5B8C6` |

## 已通过

- 干净官方 tag worktree 建立成功。
- 前端依赖安装成功。
- `pnpm run typecheck`（`vue-tsc --noEmit`）通过。
- `pnpm run check:i18n`：3/3 测试通过。
- `pnpm exec vite build` 通过。
- 构建产物包含：生图工作台、视频工作台、创作画布、商品换背景、继续改这张、服务器每位用户仅保留最近 2 个视频。
- 前端设置相关测试 4 个文件、61/61 通过。
- 使用 Go `go1.27.2 windows/amd64`：`go build -o %TEMP%\sub2api-server-v0217.exe ./cmd/server` 通过。
- `go test ./internal/service -count=1` 全包通过。
- `go test ./internal/handler -count=1` 全包通过，耗时约 43 秒。
- Linux release 交叉编译成功：`GOOS=linux GOARCH=amd64 CGO_ENABLED=0 go build -tags embed`；二进制 123,957,408 bytes，SHA-256 `E26249A281A58FF81C32545447210180490609AF294A16B01316632800E38412`。
- `go version -m` 确认 `go1.27.2`、`GOOS=linux`、`GOARCH=amd64`、`-tags=embed`；记录 `vcs.revision=0183d895d0b02c631a39a2d5390add23c71d2eee`、`vcs.modified=false`，该提交是二进制代码基线，后续提交只改文档。二进制内嵌资源包含全部 7 个关键定制锚点。
- 严格分组策略相关的上游测试已更新为显式使用 `生图专用-GPT-image2` 分组。
- `go vet ./...` 全仓通过。
- 严格候选审计（`REQUIRE_REPLAY_EVIDENCE=true`）退出码 0。
- 审计报告：`candidate-audit-20261019.txt`，6948 bytes，SHA-256 `37BFD20C49C1B012A2B17D983E2B2F1ED0CEF116C85385D2D019D1094E96F8CD`。

## 仍未通过 / 不能宣称完成

- 本机已使用隔离 Go 1.27.2 跑通 `cmd/server` 编译、`internal/service` 和 `internal/handler` 全包测试。
- 并行全仓测试受 Windows 内存限制；加入 Git 自带 `sh` 后，串行 `go test ./... -p 1` 完整通过。
- 全仓 `go vet ./...` 已通过。
- 本机 Docker daemon 已启动并完成实际构建尝试，但 Windows Docker Desktop 的 Alpine `apk` 解包反复出现 I/O error；候选镜像尚未构建成功，容器内嵌资源检查未完成。
- Dockerfile 已增加可选 `ALPINE_MIRROR` 构建参数，并在本地使用镜像源重试；源码编译/测试不依赖该参数。
- 生图模型优先链对 `v0.2.17` 的 `openai_images.go` 是高风险合并（309 行新增、234 行删除）；已通过编译和 service 测试，仍需真实模型切换与镜像内验证。
- 图片历史、视频缓存、账号恢复、严格分组与视频绕过已通过 Go 单元测试；仍需真实用户级运行时验证。
- 没有可信 SSH 主机级基线，不能确认线上源码 HEAD、镜像 ID、迁移状态、Caddy 文件或闲鱼边界。
- 因此未创建生产数据库备份、未切换生产容器、未执行线上硬验收。


## 本地 Docker 构建记录

- BuildKit + Docker Hub frontend：在拉取 `docker/dockerfile:1.7` 时超时，已通过移除本地 Dockerfile 的 syntax frontend 依赖规避。
- 使用已拉取的 Node 24 Alpine、Postgres 18 Alpine、Alpine 3.21 与 Go 1.27.2 Alpine 基础层构建。
- 前端构建阶段成功；运行层依赖安装成功；清理 BuildKit 缓存后，Go 构建层 Alpine 依赖安装成功并下载 Go modules。
- 最终 Go release 编译阶段 Docker Desktop daemon 异常退出（Windows 进程退出码 1073807364），未生成可用镜像。
- 结论：源码层已通过，镜像构建需要换到服务器或更稳定的 Docker 存储环境重跑，不能把 Windows 本地失败当作代码通过或失败。

## 下一步服务器门禁

1. 用服务器上的 Go/Docker 环境构建此候选。
2. 运行后端测试与前端检查，并保存原始日志。
3. 启动候选容器，验证三个工作台和 API。
4. 完成 PostgreSQL 备份与 `pg_restore --list` 可读性检查。
5. 核验 `242`-`245` 迁移、CSP、静态资源 hash、闲鱼容器和回滚镜像。
