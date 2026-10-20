# 升级记录：Sub2API v0.2.13-custom -> v0.2.17-custom

日期：2026-10-20

## 结论

生产 Sub2API 已从 `v0.2.13-custom` 升级到官方 `v0.2.17` 基线上的 `v0.2.17-custom`。生产 `sub2api` 容器运行正常，硬验收 `0 failure(s)`；PostgreSQL、Redis、Caddy 和 6 个闲鱼容器保持运行。应用升级没有改动 Caddy 或闲鱼配置。

## 版本身份

- 官方稳定 tag：`v0.2.17`
- tag 对象：`6d6c4e701a463dcf83c261e8428e93423d6c0b3e`
- 官方最终提交：`060d0160417782cd962a0c7f460f6cd4565d4916`
- 候选分支：`upgrade/v0.2.17-custom`
- 运行镜像 tag：`sub2api:v0.2.17-custom-candidate`
- 运行镜像 ID：`sha256:ec331ac5ccef37ec3e131116abe10b55e4f93779bd0a81a4a77f5658421dfe47`
- 镜像内应用版本：`Sub2API v0.2.17-custom (commit: c2e282e8e, built: 2026-10-19T14:28:18Z)`
- 运行二进制身份：与同 tag 候选镜像内 `/app/sub2api` 完全一致，由硬验收脚本逐字节 SHA-256 核验；该摘要作为证据存在，不在本文重复记录

镜像构建来源 commit 是 `c2e282e8e`。后续候选提交只改审计、文档和验收脚本，不改变运行二进制。最终候选验证脚本提交为 `63c23b42a`。

## 回滚

- 回滚镜像 tag：`sub2api:rollback-before-v0.2.17-20261020`
- 升级前镜像：`sub2api:feature-20261009-image-priority`
- 升级前镜像 ID：`sha256:d6bdcc116942...`，完整 ID 保留在服务器 Docker 元数据中
- 回滚镜像在升级后仍存在
- 生产数据库已完成 `242` 到 `245` 迁移；旧镜像在新 schema 上曾运行并保持健康。数据库恢复仍以备份和独立验证为准，不能把回滚镜像当成数据库降级。

## 数据库备份

- 路径：`/opt/sub2api/backups/sub2api-before-v0.2.17-20261020-003424.dump`
- 大小：`32,316,120` bytes
- SHA-256：`b147060d2de0f6d8025aeb8ceaa80bad64e2971b121fd99543d1eabc139cecc8`
- 备份在正式生产切换前完成，并以 `pg_restore --list` 验证可读

## 迁移

数据库 `schema_migrations.filename` 已确认存在：

- `242_drop_platform_check_constraints.sql`
- `242_group_i18n.sql`
- `243_gemini_cached_contents.sql`
- `244_gemini_cached_contents_channel_usage.sql`
- `245_gemini_cached_contents_mutation_lease.sql`

验收脚本按文件名前缀确认 `242`、`243`、`244`、`245`，不依赖不存在的 `version` 列。

## 定制保留证据

候选镜像二进制中包含以下本站关键标记：

- `生图工作台`
- `视频工作台`
- `创作画布`
- `商品换背景`
- `继续改这张`
- `服务器每位用户仅保留最近 2 个视频`
- `image_studio_model_priority`

行为契约和每项源码位置见 `CUSTOMIZATIONS.md` 与 `customization-manifest.json`；逐项决策见 `REPLAY_LEDGER_v0.2.17.md`。

## 硬验收结果

命令使用镜像模式：

```text
ROLLBACK_IMAGE=sub2api:rollback-before-v0.2.17-20261020 \
  sudo -E bash /opt/sub2api-build-v0.2.17/scripts/sub2api/verify-upgrade.sh \
  v0.2.17-custom \
  https://43.128.2.235.sslip.io \
  docker:sub2api:v0.2.17-custom-candidate
```

结果：`Verification passed.`，`0 failure(s)`。

已核验：

- `sub2api` 状态 `running`，health `healthy`。
- 运行镜像 ID 与候选镜像 ID 一致。
- 运行二进制与候选镜像二进制 SHA-256 一致。
- `/health`、`/`、`/image-studio`、`/video-studio`、`/image-canvas` 均返回 HTTP 200。
- CSP 包含 `media-src 'self' blob: data: https:`。
- `sub2api-postgres`、`sub2api-redis` 均运行且 healthy。
- `sub2api-caddy` 运行；Caddy 配置校验通过。
- `xianyu-websocket`、`xianyu-frontend`、`xianyu-scheduler`、`xianyu-backend-web`、`xianyu-redis`、`xianyu-mysql` 均运行且 healthy。
- 回滚镜像仍存在。

## 已知问题

验收时最近 10 分钟日志包含定时账号测试失败：

- 请求模型 `gpt-5.4` 返回 404 或上游 `upstream_error`。
- 请求模型 `gpt-5.5` 返回 503“服务器更新”。

这些是账号/上游模型可用性问题，不影响应用启动、路由、迁移、定制标记或容器健康门禁。后续应按账号运营流程检查对应上游账号和模型配置，不要通过删除数据卷或重建数据库解决。

## 事故预防

早期候选验证曾使用共享 Compose 服务名并执行 `docker compose down`，误删生产 `sub2api` 容器；随后用旧镜像恢复并确认健康。以后隔离候选必须：

1. 使用唯一 `container_name`。
2. 不发布端口。
3. 清理只执行 `docker kill <unique-name>` 和 `docker rm -f <unique-name>`。
4. 禁止执行 `docker compose down`，即使不带 `-v`。
5. 禁止对 `sub2api` 使用通配符清理。

## 权威文件

- `UPGRADE_WORKFLOW.md`
- `CUSTOMIZATIONS.md`
- `customization-manifest.json`
- `DEPLOYMENT_AND_ROLLBACK.md`
- `CANDIDATE_REPLAY_RUNBOOK.md`
- `REPLAY_LEDGER_v0.2.17.md`
- `EVIDENCE_INDEX.md`
- `CANDIDATE_VERIFICATION_20261019.md`

本记录不包含 SSH 密码、数据库密码、JWT Secret、API Key、Cookie 或 token。
