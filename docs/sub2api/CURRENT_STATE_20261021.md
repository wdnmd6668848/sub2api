# Sub2API 当前恢复点

日期：2026-10-21

## 当前生产

- 版本：`Sub2API v0.2.17-custom`
- 镜像：`sub2api:v0.2.17-custom-candidate`
- 镜像 ID：`sha256:ec331ac5ccef37ec3e131116abe10b55e4f93779bd0a81a4a77f5658421dfe47`
- 容器：`sub2api`，`running/healthy`
- 回滚镜像：`sub2api:rollback-before-v0.2.17-20261020`
- 回滚镜像 ID：`sha256:d6bdcc1169426e7be43f31243b062167157f449319de99958aea6b2d75f2e016`
- 数据库迁移：`242` 到 `245` 已应用
- 公共路由：`/health`、`/`、`/image-studio`、`/video-studio`、`/image-canvas` 均为 HTTP 200
- 边界服务：PostgreSQL、Redis、Caddy 与 6 个 `xianyu-*` 容器保持运行

## 权威证据

- `UPGRADE_RECORD_20261020.md`：升级、备份、迁移和验收详情。
- `CUSTOMIZATIONS.md`：本站定制行为说明。
- `customization-manifest.json`：20 条机器可读条目，均有 `replay_evidence`。
- `UPGRADE_WORKFLOW.md`：新手 Agent 的升级门禁。
- `CANDIDATE_REPLAY_RUNBOOK.md`：候选隔离与重放步骤。
- `DEPLOYMENT_AND_ROLLBACK.md`：数据与服务边界。

## 最终候选

- 分支：`upgrade/v0.2.17-custom`
- 提交：`b9ec510a62524a7c2a6285e890097129ba3682ef`
- 本地 bundle：`D:\Codex\tools\bundle-final-2\sub2api-candidate-v0.2.17-final.bundle`
- 服务器 bundle：`/opt/sub2api/backups/upgrades/sub2api-candidate-v0.2.17-final.bundle`
- 服务器可用 `sha256sum /opt/sub2api/backups/upgrades/sub2api-candidate-v0.2.17-final.bundle` 复核 bundle；哈希随文档提交更新，不在本文内固定，避免自我引用。

## 服务器证据

- PostgreSQL 备份：`/opt/sub2api/backups/sub2api-before-v0.2.17-20261020-003424.dump`
- 备份大小：`32,316,120` bytes
- 备份 SHA-256：`b147060d2de0f6d8025aeb8ceaa80bad64e2971b121fd99543d1eabc139cecc8`
- 最终硬验收：`/opt/sub2api/backups/upgrades/final-verification-20261020-2.txt`
- 最终验收 SHA-256：`8e5583ca7e8b3b7b887743cf9f9ea81882329c1cabe4d01e650ff68c3e336080`
- 最新只读基线：`/opt/sub2api/backups/baselines/sub2api-baseline-20261020-232325.txt`

## 已知限制

硬验收证明版本、镜像与二进制身份、路由、CSP、迁移、边界容器和关键定制标记。真实登录用户生图、视频任务、视频缓存淘汰、快速 Key、价格展示、严格分组 403、账号恢复等行为仍需按清单做人工功能验收，不能由容器健康状态替代。

## 升级入口

新 Agent 先读项目 `AGENTS.md`，再使用 skill：

`D:\Codex\.codex\skills\sub2api-upgrade\SKILL.md`

候选隔离必须使用唯一容器名、无端口映射，并用唯一名称清理。任何情况下都不得用 `docker compose down` 验证候选。
