# 部署记录：生图模型优先顺序与自动降级

时间：2026-10-09

## 目标

管理员在后台勾选并排序生图模型；用户生图时按该顺序请求，当前模型失败时自动切换到下一个模型。

## 变更

后端：

- `backend/internal/service/domain_constants.go`：新增 `SettingKeyImageStudioModelPriority`。
- `backend/internal/service/image_studio_models.go`：默认顺序、解析、归一化、读取。
- `backend/internal/service/gateway_image_model_priority.go`：网关侧读取入口。
- `backend/internal/service/openai_images_model_fallback.go`：可降级错误分类。
- `backend/internal/service/setting_parse.go` / `setting_update.go` / `settings_view.go`：设置读写与解析。
- `backend/internal/handler/openai_images.go`：按管理员顺序逐个模型尝试，未写出响应时才切换。
- `backend/internal/handler/admin/setting_handler*.go`、`dto/settings.go`：管理员设置接口与审计。

前端：

- `frontend/src/views/admin/SettingsView.vue`：新增“生图模型优先顺序”卡片。
  - 复选框选择模型，选中项进入优先顺序列表。
  - 列表支持上移、下移、移除，也可手动输入补充模型。
- `frontend/src/views/admin/imageStudioModelCandidates.ts`：可勾选的模型清单。
- `frontend/src/i18n/locales/{zh,en}/admin/settings.ts`：中英文文案。
- `frontend/src/views/user/ImageStudioView.vue`：不再写死 `gpt-image-2`，交由网关按优先顺序处理。

## 部署

- 新镜像：`sub2api:feature-20261009-image-priority`（sha256 `d6bdcc116942…`）
- 回滚镜像：`sub2api:rollback-before-checkbox-priority`（上一版，纯手输界面）
- 更早回滚点：`sub2api:feature-20261005-v0.2.13`、`sub2api:rollback-before-priority`
- 数据库备份：`/opt/sub2api/backups/sub2api-before-priority-20261009-060808.dump`
  - sha256：`cb467ee187479a8bca5101ff907ff127cbc95302fa4365246b90a989ba2454ee`

只重建了 `sub2api` 容器；PostgreSQL、Redis、Caddy 与全部闲鱼容器未改动。

## 验收

- 容器 healthy，`/health` 返回 200。
- `/`、`/image-studio`、`/video-studio`、`/image-canvas` 均返回 200。
- 镜像内嵌资源包含 `image_studio_model_priority`、`model_failover`。
- 线上实际加载的前端分片（`index-FQbF4eIw.js`）含新增勾选界面文案，且与本地构建产物一致。
- 闲鱼容器全部保持 healthy。
- 回滚镜像存在。
- 后端 `go build ./...` 通过；前端 `vue-tsc`、i18n 完整性检查、`vite build` 通过。
- 服务层单元测试（优先顺序解析/归一化、可降级错误分类）通过；设置 API 契约测试通过。

## 默认值

未在后台保存过时，运行时默认顺序为 `gpt-image-2.5` → `gpt-image-2`。

## 已知说明

- 用户显式指定模型时保持原行为，不套用优先链。
- 内容审核、参数错误等请求级失败不会跨模型重试。
- 本文件不含任何密钥、密码或 Token。
