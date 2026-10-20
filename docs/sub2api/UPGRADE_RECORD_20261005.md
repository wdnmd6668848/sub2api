# 升级记录：Sub2API 0.2.4 -> v0.2.13-custom

日期：2026-10-05

## 版本

- 旧版本：`0.2.4`
- 旧运行镜像：`sub2api:feature-20261004g`
- 旧镜像 ID：`sha256:5d2e99b2abdbd4e4c8f5d47ca0cd7811996a36faf3cadbfcb7baed1451447287`
- 新版本：`v0.2.13-custom`
- 新运行镜像：`sub2api:feature-20261005-v0.2.13`
- 新镜像 ID：`sha256:1d6381b120fd273f34ac3b1b39a40c5b65f4e48973226ecae2b682a12683c26e`
- 官方目标 tag：`v0.2.13`
- 集成源码 commit：`3839752a8`（运行镜像）
- 源码分支：`main`，生产源码含文档和部署快照

## 备份

- PostgreSQL dump：`/opt/sub2api/backups/sub2api-before-v0.2.13-20261005-014656.dump`
- dump 大小：32 MB
- dump sha256：`96fdc44bdd7b68c1b67c7562f32a687d2d6fa129590344231945efad61de04aa`
- Git bundle：`/opt/sub2api/backups/sub2api-pre-v0.2.13.bundle`
- 升级前补丁：`/opt/sub2api/backups/customizations-before-v0.2.13.patch`
- 回滚镜像 tag：`sub2api:rollback-before-v0.2.13`

## 升级方式

1. 从官方 tag `v0.2.13` 建立干净候选 worktree。
2. 只叠加本站定制，不整文件覆盖官方新版前端。
3. 保留官方模型广场、插件管理、审计等新入口。
4. 在服务器隔离构建候选镜像。
5. 备份 PostgreSQL、Compose 和 Caddyfile。
6. 只重建 `sub2api` 服务。
7. 执行前端资源 hash、定制关键词、CSP、数据库与闲鱼容器硬验收。

## 验证结果

- `sub2api` 容器 healthy。
- 版本输出为 `v0.2.13-custom`。
- `/`、`/image-studio`、`/video-studio`、`/image-canvas` 返回 200。
- 公网入口 JS hash 与候选 `dist` 完全一致。
- 公网资源包含以下关键词：
  - 生图工作台
  - 视频工作台
  - 创作画布
  - 商品换背景
  - 继续改这张
  - 服务器每位用户仅保留最近 2 个视频
- CSP 包含 `media-src 'self' blob: data: https:`。
- PostgreSQL、Redis 未重建，状态 healthy。
- `image-history` 和 `video-history` 数据目录保留。
- 最新数据库迁移已应用到 241。
- 6 个闲鱼容器全部保持 healthy。

## 当前数据目录

- `/opt/sub2api/deploy/data`
- `/opt/sub2api/deploy/postgres_data`
- `/opt/sub2api/deploy/redis_data`

## 后续注意

- 不要在升级时执行 `docker compose down -v`。
- 不要用旧版顶层 `zh.ts` / `en.ts` 覆盖 `v0.2.13` 的模块化词库。
- 图片请求自动切换上游账号已由官方 `v0.2.13` 原生实现，不要再重复加一套。
- 视频工作台、图片历史、视频缓存和严格生图分组限制仍是本站必保定制。
