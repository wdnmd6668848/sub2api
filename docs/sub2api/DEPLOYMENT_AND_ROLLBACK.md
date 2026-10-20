# Sub2API 部署与回滚边界

更新时间：2026-10-19

当前已部署目标：官方 `v0.2.17`，最终提交 `060d0160417782cd962a0c7f460f6cd4565d4916`，运行镜像 `sub2api:v0.2.17-custom-candidate`。升级包含迁移 `242`-`245`，本次已在备份后完成并验收；证据见 `UPGRADE_RECORD_20261020.md`。

## 1. 生产拓扑

同一台服务器上同时运行两组业务：

- Sub2API：`sub2api`、`sub2api-postgres`、`sub2api-redis`。
- 反向代理：`sub2api-caddy`。
- 闲鱼自动发码：`xianyu-frontend`、`xianyu-backend-web`、`xianyu-scheduler`、`xianyu-websocket`、`xianyu-mysql`、`xianyu-redis`。

升级 Sub2API 时只允许替换 `sub2api` 容器。Postgres、Redis、Caddy 和所有闲鱼容器是边界之外。

## 2. 关键目录与数据

| 路径 | 用途 | 是否可删 |
| --- | --- | --- |
| `/opt/sub2api` | 生产源码仓库 | 否 |
| `/opt/sub2api/deploy` | Compose、Caddyfile、`.env` | 否 |
| `/opt/sub2api/deploy/data` | 应用数据、图片历史、视频缓存 | 否 |
| `/opt/sub2api/deploy/postgres_data` | PostgreSQL 数据 | 绝对禁止 |
| `/opt/sub2api/deploy/redis_data` | Redis 持久化 | 否 |
| `/opt/sub2api/backups` | 升级备份和 bundle | 可轮换，不可在升级中删 |
| `/opt/sub2api-build-<TAG>` | 候选 worktree | 升级验收后可删 |

## 3. 当前 Caddy 定制

注意：当前本地 `deploy/Caddyfile` 是上游示例域名配置，不是生产文件的可靠副本。生产 Caddy 必须先从已验证服务器主机采集并保存校验和；历史快照见提交 `26d9e2c20`。应用升级只替换 `sub2api` 容器，不随镜像升级改写 Caddy。

- HTTPS 域名：`43.128.2.235.sslip.io`
- 静态资源带 hash 时使用 immutable 缓存。
- `/xianyu-recovery/*` 转发到宿主机 `127.0.0.1:8787`。
- 上游代理包含真实客户端头和 Cloudflare 头。
- 请求体上限目前为 100 MB。

修改 Caddy 前必须先执行：

```bash
docker exec sub2api-caddy caddy validate --config /etc/caddy/Caddyfile
docker exec sub2api-caddy caddy fmt --diff /etc/caddy/Caddyfile
```

升级 Sub2API 镜像时不要改 Caddy。

## 4. 数据库迁移流程

1. 记录当前 schema migration 数量和最后一条迁移；目标 `v0.2.17` 预期引入 `242`-`245`，实际结果以迁移日志和数据库查询为准。
2. `pg_dump -Fc` 备份到 `/opt/sub2api/backups`。
3. 记录 dump 大小和 sha256。
4. 启动候选 `sub2api` 容器，只让应用执行迁移。
5. 检查日志中 migration 状态和错误。
6. 再执行外部硬验收。

回滚镜像不等于回滚数据库。若新版本已执行不兼容迁移，旧镜像可能无法直接启动。备份是灾难恢复依据，不等于自动降级脚本；旧应用启动时也可能再次执行官方迁移。只有在隔离数据库恢复验证通过、并确认旧镜像不会破坏新 schema 后，才可以把恢复与旧镜像启动组合成完整回滚。

## 5. 回滚边界

- 仅前端错误：优先确认旧镜像可读同一数据库，再回滚镜像。
- 后端启动失败：回滚旧镜像。
- 数据库迁移失败：停止候选容器，保留 Postgres 日志和数据，按迁移日志处理。
- 闲鱼容器异常：停止 Sub2API 操作，先恢复闲鱼；不要重建其数据卷。
- 磁盘不足：先清理构建缓存和旧候选镜像；禁止清理数据库、视频缓存和闲鱼卷。

## 6. 证据保留

所有升级证据保存在 `/opt/sub2api/backups/baselines/` 和升级工作目录，至少包括：

- 服务器基线与主机身份。
- 候选源码审计输出。
- Replay Ledger。
- PostgreSQL dump 的路径、大小和 SHA-256。
- 新镜像 ID、候选 commit、旧镜像回滚 tag。
- Caddy、Compose 和 `.env` 键集合的采集结果（不记录 secret 值）。
- 迁移日志、硬验收输出和最终升级记录。

这些文件不得包含密码、API Key、JWT、Cookie 或 token。

## 7. 部署前预检

```bash
sudo bash scripts/sub2api/preflight-upgrade.sh
```

预检只读，不修改服务器。

候选容器验证必须使用唯一 `container_name` 且不发布端口。禁止用 `docker compose down` 清理候选，因为同名服务可能连带删除生产 `sub2api` 容器。

## 8. 部署后验收

```bash
ROLLBACK_IMAGE=sub2api:rollback-before-<TAG>-<date> \
  sudo -E bash scripts/sub2api/verify-upgrade.sh \
    <TAG>-custom \
    https://43.128.2.235.sslip.io \
    docker:sub2api:<TAG>-custom
```

镜像模式会核对运行镜像 ID、二进制 SHA-256 和定制标记；目录模式还会核对入口静态资源 hash。验收脚本任何一项失败都返回非零退出码。
