# Candidate Worktree and Replay Runbook

本页给接手者一条可执行路径。细节以 `UPGRADE_WORKFLOW.md` 和 `CUSTOMIZATIONS.md` 为准；这里只聚焦如何从官方 tag 得到候选源码，以及如何判断一个订制是否真的重放成功。

## 1. 准备

1. 使用已验证的服务器会话，确认 `/opt/sub2api` 是预期主机和仓库。
2. 运行 `sudo bash scripts/sub2api/collect-server-baseline.sh`，保存输出。
3. 从 release API 或可信 tag 查询确认稳定版本；当前规划目标是 `v0.2.17`。
4. 确认目标 tag 的最终 commit 是 `060d0160417782cd962a0c7f460f6cd4565d4916`。
5. 确认磁盘空间、Docker 健康状态和数据库可用性。

## 2. 创建干净候选

```bash
cd /opt/sub2api
git -c safe.directory=/opt/sub2api fetch --no-tags origin tag v0.2.17
git -c safe.directory=/opt/sub2api worktree add \
  /opt/sub2api-build-v0.2.17 v0.2.17
cd /opt/sub2api-build-v0.2.17
git switch -c upgrade/v0.2.17-custom
```

不要复制旧工作区的整个目录，也不要在唯一生产工作区上 reset/clean。生成候选时必须把当前权威文档、manifest 与脚本带进候选，再按清单重放行为；候选中的脚本也要接受同一审计。

应用镜像的 Caddyfile 应与生产部署配置分开：本项目历史 Caddyfile 可能不是服务器真实文件，不能作为生产切换的自动来源。

隔离候选容器时不得复用生产 Compose 项目和服务身份。必须设置唯一 `container_name`，不发布端口，并使用唯一名称清理。绝对不要用 `docker compose down` 做候选验证；共享服务名时它可能连带删除生产 `sub2api` 容器。

## 3. 文件处理矩阵

| 类型 | 做法 | 验证 |
| --- | --- | --- |
| 独立新增工作台、历史、缓存 | 从已核验的定制源复制文件 | 文件存在、默认值与接口一致 |
| 共享 UI、路由、服务文件 | 先读目标官方文件，再插入最小行为 | 目标版本功能仍在，diff 不含整文件回退 |
| 上游已有能力 | 不重复添加 | 搜索目标 tag 并做回归测试 |
| 部署层 Caddy/Compose | 单独保存、单独验证 | 不随应用镜像切换改写无关容器 |
| 数据库 schema | 只使用官方迁移或明确本地迁移 | 备份、迁移日志、schema 版本一致 |

## 4. 必查冲突

`v0.2.13` 到 `v0.2.17` 的共享文件中有三处最值得人工审查：

- `Dockerfile`：上游升级 Go 镜像；本站只叠加低内存参数和镜像源策略。
- `backend/internal/config/config.go`：上游增加新 Gateway 默认值；本站只添加 CSP 媒体规则。
- `frontend/src/views/admin/GroupsView.vue`：上游新增分组 i18n 字段，必须保留组件和状态结构，只重放视频价格单位文案。

目标新增迁移 `242`-`245` 必须在实际数据库中确认已应用。

## 5. 候选审计

```bash
bash scripts/sub2api/audit-customizations.sh "$PWD" v0.2.17 \
  | tee "$PWD/candidate-audit-$(date +%Y%m%d-%H%M%S).txt"
```

审计通过只证明源码上必需锚点存在；最终还要以 `REQUIRE_REPLAY_EVIDENCE=true` 重跑，确保 manifest 中没有空的 `replay_evidence`。如果脚本位于项目根目录之外，设置 `MANIFEST=/path/to/customization-manifest.json` 后再运行。仍要单独运行 Go 测试、前端类型检查/i18n 检查、构建和镜像内关键词检查。

## 6. 常见错误

- 只看页面文件名，不检查路由、侧栏、API 和服务接线。
- 把翻译键当成已实现的多图参考图；当前工作台实际只有单张参考图。
- 用旧的 Caddyfile 覆盖生产配置；本地快照可能是官方示例域名。
- 将官方图片账号 failover 与本站模型优先链混为一谈。
- 只回滚镜像，不确认迁移后的数据库是否兼容旧版本。
