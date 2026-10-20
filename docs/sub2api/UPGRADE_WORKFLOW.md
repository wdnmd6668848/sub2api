# Sub2API 安全升级工作流

更新时间：2026-10-19

当前已部署版本：官方稳定版 `v0.2.17` 的定制镜像 `v0.2.17-custom`，tag 对象 `6d6c4e7`，最终提交 `060d0160417782cd962a0c7f460f6cd4565d4916`。本次上线证据见 [UPGRADE_RECORD_20261020.md](UPGRADE_RECORD_20261020.md)。不可变版本身份与证据边界见 [EVIDENCE_INDEX.md](EVIDENCE_INDEX.md)；版本影响见 [CUSTOMIZATION_AUDIT_20261019.md](CUSTOMIZATION_AUDIT_20261019.md)；候选目录操作与文件冲突矩阵见 [CANDIDATE_REPLAY_RUNBOOK.md](CANDIDATE_REPLAY_RUNBOOK.md)；当前逐项重放表见 [REPLAY_LEDGER_v0.2.17.md](REPLAY_LEDGER_v0.2.17.md)。

这份手册给完全不了解本站的 AI 或维护者使用。目标只有一个：升级官方 Sub2API 时，保留本站定制，同时不让数据库、闲鱼服务或用户流量受损。

## 1. 先记住四层结构

升级时不要把下面四层混为一谈：

1. 官方源码层：`Wei-Shaw/sub2api` 的稳定 tag，例如 `v0.2.13`。
2. 本站定制层：图片工作台、视频工作台、创作画布、图片历史、视频缓存、账号恢复逻辑等。
3. 部署层：`/opt/sub2api/deploy`、Docker Compose、Caddy、数据目录、镜像 tag。
4. 数据层：PostgreSQL、Redis、`deploy/data`，以及同一台服务器上的闲鱼容器和 MySQL/Redis。

开始前读取 `AGENTS.md` 指定的四份权威材料。当前本地集成快照不代表线上现况；只有在已验证 SSH 会话中确认服务器身份、源码 HEAD/工作区、运行镜像 ID 和部署配置后，才能将预检推进为生产升级。来源或状态无法确认时，只做本地审计/候选准备，不切换生产。

升级源码或镜像不等于升级数据层；替换 `sub2api` 容器也不等于可以碰闲鱼容器。

## 2. 绝对禁止

- 禁止执行 `docker compose down -v`。
- 禁止删除 `deploy/postgres_data`、`deploy/redis_data`、`deploy/data`。
- 禁止在唯一源码目录上 `git reset --hard`、`git clean -fdx` 或直接覆盖工作区。
- 禁止默认追 `origin/main`；先确认官方最新稳定 tag。
- 禁止在未备份数据库前启动会执行迁移的新容器。
- 禁止用 `docker compose up -d` 在全项目范围重建；只针对 `sub2api` 服务。
- 禁止用 `docker compose down` 验证隔离候选；Compose 项目名或服务名重叠时，它可能删除生产 `sub2api` 容器。
- 禁止把“容器 healthy”或“登录页 200”当成升级完成的唯一证据。

## 3. 每阶段门禁

每次接手先运行只读审计和服务器基线采集：

```bash
bash scripts/sub2api/audit-customizations.sh <source-root> <target-tag>
sudo bash scripts/sub2api/collect-server-baseline.sh
```

把两份输出保存在升级工作目录。审计脚本必须证明目标 tag、目标提交、来源路径和 JSON 清单一致；基线采集只记录非敏感事实，不读取或打印 secret 值。任何一项无法执行都不是“跳过”，而是停止生产切换的门禁失败。

### Gate 0：确认目标版本

在服务器执行：

```bash
cd /opt/sub2api
git -c safe.directory=/opt/sub2api fetch --no-tags origin tag <TAG>
git show -s --format='%H %ad %s' --date=iso-strict <TAG>
```

确认 tag 是官方 stable release，而不是任意分支；同时保存 release API 的 `draft`/`prerelease` 字段和 tag 解析后的提交。写入升级记录：

```text
old_version=0.2.4
target_tag=v0.2.17
target_tag_object=6d6c4e701a463dcf83c261e8428e93423d6c0b3e
target_commit=060d0160417782cd962a0c7f460f6cd4565d4916
```

### Gate 1：冻结现场

先运行只读基线采集，并把输出保存到 `backups/baselines/`。如果 SSH 主机身份无法确认，不能把公网 200、旧聊天记录或本地快照作为替代证据。

必须记录：

- `git status --short --branch`
- 当前 HEAD、当前 tag、本地分支
- 运行容器名、镜像名、镜像 ID、health
- PostgreSQL 容器名和启动时间
- 公网首页 HTTP 状态和 CSP
- 当前前端入口资源文件名
- 闲鱼容器数量和 health

只读脚本：

```bash
sudo bash scripts/sub2api/preflight-upgrade.sh
```

如果脚本发现源码脏、磁盘不足、容器不健康或数据库未备份，停止升级。

### Gate 2：建立独立工作区

不要复制当前工作区后直接改。使用干净 worktree：

```bash
cd /opt/sub2api
git -c safe.directory=/opt/sub2api worktree add \
  /opt/sub2api-build-<TAG> \
  <TAG>
```

然后在候选目录里建立集成分支。官方文件作为底稿，只叠加本站自定义。

### Gate 3：重放本站定制

定制按以下优先级处理：

1. 独立新增文件：直接复制，例如图片/视频工作台、图片历史接口、视频结果缓存。
2. 小范围共享修改：先读取官方同文件，再只插入本站逻辑，例如 CSP、路由、侧栏、账号恢复。
3. 官方已经实现的能力：不要重复造逻辑，只保留本站行为差异。
4. 部署层修改：Caddy、Compose、镜像 tag、数据目录和闲鱼转发单独处理；`.env` 只允许键名审计和受控脱敏副本，见 `SECRET_SAFE_ENV_HANDLING.md`。
5. 数据库迁移：只允许官方迁移和明确的本地迁移；升级前必须能备份和回滚。

详细项目清单见同目录 `CUSTOMIZATIONS.md`，机器可读清单见 `customization-manifest.json`。

逐项比较目标官方 tag 与清单所指行为：保留本站行为而非盲目 cherry-pick 文件；官方已经等价实现的项目标记为上游原生，不重复移植。未确认来源的项目（例如合规确认/审计模块）必须先比较官方基线再分类。记录每项的来源证据、目标版本实现位置、采用/重放决定和验证结果。

每次共享文件合并后执行：

```bash
git -c safe.directory=/opt/sub2api-build-<TAG> diff --check
git -c safe.directory=/opt/sub2api-build-<TAG> status --short
```

### Gate 4：候选源码验证

在构建前运行：

```bash
cd /opt/sub2api-build-<TAG>
bash scripts/sub2api/audit-customizations.sh "$PWD" <TAG>
REQUIRE_REPLAY_EVIDENCE=true bash scripts/sub2api/audit-customizations.sh "$PWD" <TAG> > candidate-audit-final.txt
```

先运行普通审计收集缺口，再填写 manifest 每项的 `replay_evidence`，最后运行严格模式；严格模式失败时不得构建上线。候选必须同时包含官方目标路由和本站路由。特别检查 `v0.2.17` 的分组 i18n 改动是否保留，不能拿旧 `GroupsView.vue` 覆盖官方新版。共享文件只做最小叠加。

### Gate 5：隔离构建

在候选 worktree 构建新镜像，不替换线上容器：

```bash
cd /opt/sub2api-build-<TAG>
docker build \
  --build-arg VERSION=<TAG>-custom \
  --build-arg COMMIT="$(git rev-parse --short HEAD)" \
  --build-arg DATE="$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  -t sub2api:<TAG>-custom .
```

低内存服务器注意：

- 前端构建和 `vue-tsc` 必须分步执行，避免同时占满内存。
- 候选构建成功不代表类型检查成功；类型检查需要单独通过。
- 构建失败时修复候选 worktree，不能把半成品推到生产。

### Gate 6：镜像自检

上线前至少验证：

```bash
docker run --rm sub2api:<TAG>-custom /app/sub2api -version
docker image inspect sub2api:<TAG>-custom --format '{{.Id}}'
```

若需要启动候选做隔离验证，必须同时满足：

- 使用唯一 `container_name`，例如 `sub2api-candidate-<TAG>-<nonce>`。
- 不配置任何 `ports`，通过容器网络或临时文件验证。
- 不运行 `docker compose down`；清理只能执行 `docker kill <unique-name>` 和 `docker rm -f <unique-name>`。
- 清理命令不得使用通配符，也不得出现 `sub2api` 这个生产容器名。

候选镜像内嵌前端必须包含这些关键词：

- 生图工作台
- 视频工作台
- 创作画布
- 商品换背景
- 继续改这张
- 服务器每位用户仅保留最近 2 个视频

### Gate 7：数据库备份

在创建 dump 前先记录当前 schema 版本和数据库容器启动时间；备份后还要检查 dump 可被 `pg_restore --list` 读取。仅文件非空不等于备份可用。

备份必须在切换容器之前完成：

```bash
cd /opt/sub2api/deploy
dump="/opt/sub2api/backups/sub2api-before-<TAG>-$(date +%Y%m%d-%H%M%S).dump"
docker exec sub2api-postgres sh -lc \
  'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > "$dump"
test -s "$dump"
docker exec -i sub2api-postgres sh -lc 'pg_restore --list' < "$dump" >/dev/null
sha256sum "$dump"
```

要求：

- dump 文件非空。
- 记录文件大小和 sha256。
- 不把数据库密码写入文档、命令历史或聊天。

### Gate 8：切换生产

只替换 `sub2api` 服务：

```bash
cd /opt/sub2api/deploy
docker tag sub2api:<OLD_IMAGE> sub2api:rollback-before-<TAG>
# 修改 compose 中 sub2api.image 为 sub2api:<TAG>-custom
docker compose -f docker-compose.local.yml up -d --no-deps --force-recreate sub2api
```

不要执行 `down` 或全量 `up`。切换后立即查看：

```bash
docker logs --since=5m sub2api
docker ps --filter name=sub2api
```

### Gate 9：硬验收

```bash
ROLLBACK_IMAGE=sub2api:rollback-before-<TAG>-<date> \
  sudo -E bash scripts/sub2api/verify-upgrade.sh \
    <TAG>-custom \
    https://<域名> \
    docker:sub2api:<TAG>-custom
```

验收必须同时满足：

- `/app/sub2api -version` 是目标版本。
- 候选源码审计、服务器基线采集、迁移日志与数据库备份证据均已保存。
- `sub2api` 容器 healthy。
- `/`、`/image-studio`、`/video-studio`、`/image-canvas` 返回 200。
- 运行镜像 ID 与候选镜像 ID 一致，且 `/app/sub2api` 的 SHA-256 一致。
- 候选二进制中可以搜到工作台、画布、模板、视频保留和生图模型优先顺序等关键定制标记。
- 若使用目录模式，新入口资源 hash 与候选 `dist` 一致，公网资源中可以搜到关键定制文本。
- CSP 包含 `media-src 'self' blob: data: https:`。
- PostgreSQL、Redis、Caddy 未重建或未丢失。
- 闲鱼容器仍为原状态且 healthy。
- 回滚镜像仍存在。

任一硬门禁失败，进入回滚判断。

## 4. 常见事故

### 构建成功但页面没变化

原因通常是镜像 tag 没变、`up -d` 没重建、浏览器/CDN 缓存，或构建产物没有嵌入。官网版本、Compose image、`docker inspect` 的 image ID 与应用 `-version` 要同时一致，不能只凭容器 healthy 判断。

处理：比对候选 dist 的入口文件名、镜像内嵌资源和公网实际加载资源 hash。三者不一致就不算上线。

### 旧 hash 资源残留

`vite build` 必须执行 `emptyOutDir`；Dockerfile 必须从干净的 frontend-builder 复制 `dist`。不要手工把新文件覆盖到旧 `dist`。

### 数据库迁移失败

立即停止切换。保留数据库容器和日志，不要删除或替换数据库卷。根据官方迁移 README 和错误信息决定是修复候选镜像还是进入灾难恢复；数据库恢复必须先在隔离实例验证，并明确旧镜像启动后不会再次迁移成不兼容 schema。

### 回滚后数据库版本不兼容

数据库迁移可能不可逆。回滚旧镜像前必须确认旧版本能读取新 schema。不能确认时，应先从备份恢复到独立数据库验证，再决定。

## 5. 回滚决策表

| 现象 | 首选动作 |
| --- | --- |
| 容器启动失败、health 不通过 | 旧镜像回滚 |
| 版本仍是旧版 | 检查镜像 tag 和 `--force-recreate` |
| 新页面 404 但其他功能正常 | 先检查前端 dist，再回滚 |
| 关键定制丢失 | 回滚，重新合并候选 |
| 数据库迁移失败 | 停新容器，保留数据，按迁移日志处理 |
| 闲鱼容器异常 | 立即停止升级，恢复闲鱼服务台账，不碰其数据 |
| 仅个别非关键前端文案异常 | 记录问题，评估是否热修 |

## 6. Replay Ledger

在切换生产前建立一份表，逐条覆盖 `customization-manifest.json`。每条至少记录：

- ID、目标 tag 中是否已有等价行为、源码位置。
- 重放方式：直接新增、共享文件最小叠加、采用上游、部署层保留。
- 对应测试或人工验收。
- 仍未解释的差异。

任何没有决定的条目都阻止生产切换。不得只写“保留所有定制”这种无法验证的总结。升级记录必须包含候选 commit、镜像 ID、备份路径和 sha256、实际迁移号、回滚镜像和硬验收结果。

## 7. 升级结束后的记录

在 `deploy/upgrade-records/` 新增一条记录，至少包含：

- 升级时间
- 旧版本和新版本
- 旧镜像 ID 和回滚 tag
- 新镜像 ID
- 数据库备份路径和 sha256
- 验收脚本输出
- 已知问题

不要把任何密钥、密码、token、cookie 写入记录。
