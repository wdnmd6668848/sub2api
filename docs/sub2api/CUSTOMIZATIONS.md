# Sub2API 本站定制项目说明

更新时间：2026-10-19

适用目标：官方稳定版 `v0.2.17`；历史部署基线是 `v0.2.13-custom`。

## 2026-10-19 审计入口

完整版本核验、上游迁移影响、实际行为纠正和证据可信度见 [CUSTOMIZATION_AUDIT_20261019.md](CUSTOMIZATION_AUDIT_20261019.md)。本清单负责定义必须保留的行为契约；同类信息只在本页维护一次。

## 证据范围与可信度

本清单基于本地集成快照 `.studio-work/integrated-v0.2.13`、仓库内的历史维护记录和部署文档整理。该快照的 `origin` 指向官方仓库 `Wei-Shaw/sub2api`，其基线标记为 `v0.2.13`，但当前快照存在未提交修改。它不是服务器当前源码的证明。

因此，以下条目描述的是**本站定制/部署约束**。2026-10-20 已在可信服务器会话中确认生产运行 `v0.2.17-custom`、镜像 ID、二进制哈希、迁移 `242`-`245`、边界容器和回滚镜像，证据见 `UPGRADE_RECORD_20261020.md`。本清单仍以行为契约为准；以后每次升级都要重新采集服务器基线，不能把这次结果当作下次升级的免检证明。

状态含义（完整升级证据另见 manifest 的 `replay_evidence`）：

- `本地确认定制`：本地集成快照或有明确修复记录支持，升级时必须核对并保留其行为；不代表服务器现况已确认。
- `上游原生`：官方 `v0.2.13` 基线已包含，不要重复移植。
- `部署层约束`：配置/数据/服务边界，不一定属于应用源码补丁。
- `来源未确认`：缺少与官方基线的可靠差异证据，先比较，不能直接列为本站新增功能。

这份文档面向以后接手升级的 AI 或维护者。它回答三个问题：

1. 哪些功能不是官方 Sub2API 原生功能？
2. 每个功能的源码和验证点在哪里？
3. 升级官方版本时，哪些内容必须重放，哪些已经由上游吸收？

权威基线：官方稳定 tag `v0.2.13`。

## 5 分钟速读

本站最不能丢的定制集中在四块：

1. 图片创作：生图工作台、用户工作台当前单张参考图、4 个新手模板、4 个风格预设、草稿记忆、最近 10 次历史、无限创作画布。
2. 视频创作：视频工作台、视频价格展示、快速创建 Key、进度提示、Blob 预览/下载、服务器保留最近 2 个视频。
3. 网关行为：严格限制只有 `生图专用-GPT-image2` 分组可生图；视频分组不被生图权限误拦截；账号测试恢复时重新打开调度。
4. 部署与界面：CSP 媒体放行、中英文模块化词库、GroupsView 视频价格中文化、低内存构建适配、Caddy 与闲鱼恢复转发。

官方 `v0.2.13` 已经包含图片请求上游账号故障切换、视频分辨率价格字段、账号测试定时测试与 `auto_recover` 基础实现。升级时先确认目标 tag 的实现，再只保留本站行为差异。合规确认、审计等模块在本地快照中可见，但尚未逐项完成来源差异核验，不计入已确认本站定制。

## 定制总表

| ID | 功能 | 类型 | 权威路径 | 升级处理 |
| --- | --- | --- | --- | --- |
| image-studio | 生图工作台 | 独立页面 | `frontend/src/views/user/ImageStudioView.vue` | 必须保留 |
| image-reference | 用户工作台当前单张参考图 | 页面行为 | `ImageStudioView.vue` | 必须保留 |
| image-model-priority | 生图模型优先顺序与自动降级 | 前后端 | `image_studio_models.go`、`openai_images.go`、`SettingsView.vue` | 必须保留 |
| image-presets | 新手模板、风格和草稿记忆 | 页面数据 | `frontend/src/views/user/studioPresets.ts` | 必须保留 |
| image-history | 最近 10 次图片历史 | 前后端 | `image_history_handler.go`、`ImageStudioView.vue` | 必须保留 |
| image-canvas | 无限创作画布 | 独立页面 | `frontend/src/views/user/ImageCanvasView.vue` | 必须保留 |
| video-studio | 视频工作台 | 独立页面 | `frontend/src/views/user/VideoStudioView.vue` | 必须保留 |
| video-pricing-ui | 视频价格与预计费用 | 前后端 UI | `VideoStudioView.vue`、`GroupsView.vue` | 必须保留 |
| video-quick-key | 快速创建视频 Key | 页面行为 | `VideoStudioView.vue` | 必须保留 |
| video-blob | Bearer 下载与 Blob 预览 | 页面行为 | `VideoStudioView.vue` | 必须保留 |
| video-cache | 服务器保留最近 2 个视频 | 后端服务 | `backend/internal/service/video_result_cache.go` | 必须保留 |
| media-csp | 视频 Blob CSP 放行 | 配置 | `backend/internal/config/config.go` | 必须保留 |
| image-group-gate | 严格生图分组限制 | 网关权限 | `backend/internal/service/image_generation_intent.go` | 必须保留 |
| video-group-bypass | 视频分组绕过生图门禁 | 网关权限 | `backend/internal/handler/grok_media.go` | 必须保留 |
| account-recover | 测试成功后恢复 schedulable | 账号状态 | `account_repo.go`、`ratelimit_service.go` | 必须保留 |
| i18n-modules | 工作台中英文词库 | 前端模块 | `frontend/src/i18n/locales/{zh,en}/*Studio.ts` | 必须保留 |
| deploy-caddy | Caddy 域名、缓存、闲鱼转发 | 部署层 | `deploy/Caddyfile` | 服务器侧保留 |
| low-memory-build | 2 GB 服务器低内存构建 | 构建层 | `Dockerfile`、`vite.config.ts` | 建议保留 |
| upstream-image-failover | 图片请求自动切换上游账号 | 上游已实现 | `openai_images.go`、`openai_images_failover_test.go` | 不要重复实现 |
| scheduled-test-auto-recover | 定时账号测试及 auto_recover 基础能力 | 上游原生 | `backend/internal/service/scheduled_test*`、迁移 `066`/`070` | 以目标 tag 为准，不重复移植 |
| compliance-audit | 合规确认/审计相关能力 | 来源未确认 | 本地快照中的 compliance/audit 模块 | 与目标官方 tag 比较后再分类 |

## 一、图片创作

### 1. 生图工作台

用户路径：`/image-studio`

主要源码：

- `frontend/src/views/user/ImageStudioView.vue`
- `frontend/src/router/index.ts`
- `frontend/src/components/layout/AppSidebar.vue`
- `frontend/src/api/index.ts`
- `frontend/src/api/user.ts`

功能：

- 使用用户自己的 API Key 发起文字生图和参考图生图。
- 参考图当前单张，单张最大 20 MB，支持 PNG、JPG、WebP。
- 尺寸默认 `auto`，优先遵从提示词里的尺寸要求。
- 质量默认 `high`，因为生图按张计费。
- 生成结果支持预览、下载、继续改图和复用设置。
- 侧栏入口只对登录用户显示。

升级要求：官方 `v0.2.13` 和本次核验的 `v0.2.17` 都没有这个用户端工作台，不能删除。

验证：

- 普通用户登录后能打开 `/image-studio`。
- 选择生图专用组的 Key 后能生成图片。
- 参考图当前只能选择 1 张；历史保存接口另可接收 1-4 张。
- `size=auto` 和 `quality=high` 是默认值。

### 2. 新手模板、风格和草稿

### 2.1 生图模型优先顺序与自动降级

管理员路径：`/admin/settings` → 功能开关 → 生图模型优先顺序。

源码：

- `backend/internal/service/image_studio_models.go`
- `backend/internal/service/gateway_image_model_priority.go`
- `backend/internal/service/openai_images_model_fallback.go`
- `backend/internal/handler/openai_images.go`
- `backend/internal/service/domain_constants.go`（`SettingKeyImageStudioModelPriority`）
- `frontend/src/views/admin/SettingsView.vue`
- `frontend/src/views/user/ImageStudioView.vue`

行为：

- 管理员通过复选框勾选生图模型（候选清单见 `imageStudioModelCandidates.ts`），选中项进入优先顺序列表。
- 列表支持上移、下移、移除；也可手动输入候选清单以外的模型名补充。
- 默认顺序为 `gpt-image-2.5` → `gpt-image-2`。
- 用户端生图请求不再写死模型；未显式指定模型时，网关按管理员顺序逐个尝试。
- 当前模型不可用或返回“未执行生图”类错误且尚未向客户端写出响应时，自动切换到下一个模型。
- 内容审核、参数错误等请求级失败不会跨模型重试，避免无意义地消耗额度。
- 管理员显式指定模型时保持原行为，不套用优先链。

验证：

- 后台能勾选、排序并保存，刷新后顺序保持。
- 无显式模型的生图请求按顺序命中模型；第一个模型失败时自动尝试下一个。

升级要求：`v0.2.13` 无此功能，必须整组保留。

源码：`frontend/src/views/user/studioPresets.ts`

四个模板：

- 商品换背景
- 头像照片
- 宣传海报
- AI 改图

四个简单风格：

- 摄影写实
- 动漫插画
- 水彩
- 简洁商业

同时把提示词、模式、尺寸、质量、张数和风格保存为浏览器草稿，最多 32KB。模板和风格只填充起始内容，不替代用户输入。升级时与 `ImageStudioView.vue` 一起保留。

### 3. 最近 10 次图片历史

前端：

- `ImageStudioView.vue`
- `frontend/src/api/user.ts`

后端：

- `backend/internal/handler/image_history_handler.go`
- `backend/internal/handler/image_history_handler_test.go`
- `backend/internal/handler/user_handler.go`
- `backend/internal/server/routes/user.go`

接口：

- `GET /api/v1/user/image-history`
- `POST /api/v1/user/image-history`
- `GET /api/v1/user/image-history/:generation_id/:image_id`

数据目录：

- `/app/data/image-history/<user_id>/`
- Compose 中对应 `deploy/data/image-history/`

保留策略：每位用户最近 10 次生成。历史图片通过受保护的用户接口下载，不依赖上游临时 URL。

升级要求：这是本站新增接口和文件存储，必须整组保留。

### 4. 无限创作画布

用户路径：`/image-canvas`

源码：`frontend/src/views/user/ImageCanvasView.vue`

功能：

- 多张创作卡片。
- 拖拽、平移、滚轮缩放。
- 单张图上传和替换。
- 在卡片内写提示词并生成变体。
- 大图预览。
- 浏览器本地保存布局，最多 12 个节点。

画布只选择名字以“生图专用”开头的分组 Key。它不创建额外服务器文件。

## 二、视频创作

### 5. 视频工作台

用户路径：`/video-studio`

源码：

- `frontend/src/views/user/VideoStudioView.vue`
- `frontend/src/router/index.ts`
- `frontend/src/components/layout/AppSidebar.vue`

功能：

- 文字生视频。
- 参考图生视频。
- 异步提交、轮询状态、进度显示。
- 只显示视频分组 Key。
- 没有视频 Key 但存在可用视频分组时，可以快速创建默认 Key。
- 支持分辨率、时长、画面比例和模型选择。
- 展示当前分组每秒价格和本次预计费用。
- 生成成品在浏览器和服务端都最多保留最近 2 条。
- 浏览器侧使用 IndexedDB 缓存最近视频 Blob，便于刷新后优先秒开。

### 6. 视频价格展示

前端：

- `VideoStudioView.vue`
- `frontend/src/views/admin/GroupsView.vue`

后端字段：

- `video_price_480p`
- `video_price_720p`
- `video_price_1080p`
- `video_model_prices`

价格读取顺序：

1. 优先读 `video_model_prices[模型系列][分辨率]`。
2. 没有模型级价格时回退到分辨率平面价。
3. 价格 `0` 是有效配置，不能当作未设置。

模型别名会归并，例如 `grok-imagine-video-1.5-preview` 与 `grok-video-1.5` 归为同一系列。

`v0.2.13` 已包含字段和后端计费基础能力；本站必须保留用户工作台的价格展示与中文化。

### 7. 快速创建视频 Key

源码：`VideoStudioView.vue`

行为：

- 用户没有视频 Key 时显示“快速创建密钥”。
- 存在可用视频分组时，创建默认 Key。
- 不设置额度、过期时间和速率限制。
- 创建后自动选中。

这是降低小白用户门槛的定制，不是官方功能。

### 8. Bearer 下载、Blob 预览和 CSP

前端：`VideoStudioView.vue`

后端：`backend/internal/config/config.go`

背景：视频内容接口需要 `Authorization: Bearer`，浏览器的 `<video>` 标签不能自动带这个请求头。

实现：

- 前端用 `fetch` 携带 Bearer Key 拉取视频。
- 转成 Blob URL 用于预览和下载。
- 上游返回 `application/octet-stream` 时按 `video/mp4` 处理。
- 后端 CSP 必须包含：

```text
media-src 'self' blob: data: https:;
```

### 9. 服务器端视频成品缓存

源码：

- `backend/internal/service/video_result_cache.go`
- `backend/internal/service/grok_media.go`

存储：

- `/app/data/video-history/<user_id>/`
- 对应宿主机 `deploy/data/video-history/`

限制：

- 每位用户最多 2 个视频。
- 单个视频最大 64 MB。
- 只占数据卷，不写数据库。

当上游视频过期、失败或内容地址失效时，服务端先尝试返回本地缓存。成功拉取新视频时会顺手保存并清理最早成品。

## 三、网关行为

### 10. 严格生图分组限制

源码：`backend/internal/service/image_generation_intent.go`

本站规则：

- 只有分组名严格等于 `生图专用-GPT-image2`，并且分组开启生图权限时，才允许生图。
- 未分组 Key 不允许生图。

这是有意的业务限制。升级后如果官方改成更宽泛的判断，必须用本站测试覆盖。

### 11. 视频分组不被生图权限误拦截

源码：`backend/internal/handler/grok_media.go`

处理：

- 视频生成请求先识别为视频端点。
- 视频创建跳过图片生成专用组和图片并发槽判断。
- 图片生成仍走严格生图权限。

### 12. 账号测试成功后恢复调度

源码：

- `backend/internal/repository/account_repo.go` 的 `ClearError`
- `backend/internal/service/ratelimit_service.go` 的 `RecoverAccountState`

问题背景：

- 失败时账号会被设为 `status=error` 和 `schedulable=false`。
- 旧恢复流程只清错误，没重新打开 `schedulable`，造成“active 但永远不调度”的半死状态。

本站修复：

- `ClearError` 同时设置 `schedulable=true`。
- 成功恢复时，对非管理员禁用账号重新打开调度。
- 管理员明确禁用的账号不能被自动启用。

### 13. 图片请求自动切换上游账号

结论：`v0.2.13` 已经原生实现，不需要再写一套。

权威源码：

- `backend/internal/handler/openai_images.go`
- `backend/internal/handler/openai_images_failover_test.go`
- `backend/internal/service/openai_images.go`
- `backend/internal/service/openai_images_balance.go`

升级时只做回归验证：第一个账号失败时，请求能切换到下一个可用账号。

## 四、界面和词库

### 14. 模块化中英文词库

源码：

- `frontend/src/i18n/locales/zh/imageStudio.ts`
- `frontend/src/i18n/locales/zh/videoStudio.ts`
- `frontend/src/i18n/locales/zh/imageCanvas.ts`
- `frontend/src/i18n/locales/en/imageStudio.ts`
- `frontend/src/i18n/locales/en/videoStudio.ts`
- `frontend/src/i18n/locales/en/imageCanvas.ts`
- 对应 `index.ts`

注意：`v0.2.13` 已把词库改成目录模块。不要再用旧版顶层 `zh.ts`、`en.ts` 覆盖整个词库，否则会丢掉官方新增的插件、审计、模型广场等翻译。

### 15. 视频价格设置中文化

源码：

- `frontend/src/views/admin/GroupsView.vue`
- `frontend/src/i18n/locales/zh/admin/overview.ts`
- `frontend/src/i18n/locales/en/admin/overview.ts`

分辨率输入统一显示为“`{resolution} 每秒价格（USD/秒）`”。

## 五、部署层

### 16. Caddy 定制

源码备份：`deploy/Caddyfile`

服务器实际配置：

- `43.128.2.235.sslip.io`
- `/assets/*` 长期缓存。
- `/logo.png`、`/favicon.ico` 长期缓存。
- `/xianyu-recovery/*` 转发到 `127.0.0.1:8787`。
- 传递 `X-Real-IP`、`X-Forwarded-For`、`CF-Connecting-IP`。
- 请求体上限 100 MB。

升级应用镜像不需要改 Caddy。若更新 Caddy，先 validate，再 reload。

### 17. 低内存构建适配

相关文件：

- `Dockerfile`
- `frontend/vite.config.ts`

本站服务器只有约 2 GB 内存。构建适配包括：

- `NODE_OPTIONS=--max-old-space-size=1536`
- `SKIP_VITE_CHECKER=true`，避免构建阶段并发 `vue-tsc`。
- `GOMAXPROCS=1`。
- 可选 npm 镜像和 Docker 基础镜像缓存。

类型检查和 i18n 检查应单独运行，不能因为跳过 checker 就完全不做。

## 六、升级时的历史检查项

以下内容可能已经被官方吸收，也可能只在某些分支保留。升级后先搜索官方实现：

- 账号测试成功后 `auto_recover`。
- `schedulable` 半死状态修复。
- Grok 视频模型别名与价格家族。
- 视频内容代理和鉴权。
- 图片历史与视频缓存接口是否有上游替代实现。

如果官方实现覆盖了本站行为，允许改用官方实现，但必须通过本站验证清单。

不要把本地快照中存在的所有新模块都自动判定为本站改动。尤其合规确认/审计相关代码，在完成官方 tag 对比前状态为“来源未确认”。

## 九、线上现况核验

2026-10-20 的生产核验已完成，记录见 `UPGRADE_RECORD_20261020.md`。以后进行任何生产升级前，仍须在已验证的服务器 SSH 会话中只读记录：

- `/opt/sub2api` 的 HEAD、tag、分支、`git status --short --branch` 和 remote URL。
- 容器镜像名、不可变 image ID、应用版本、health，以及 Compose 实际配置来源。
- 当前线上部署文件与本地 `deploy/` 的差异；敏感环境变量只核对是否存在/是否变化，不输出值。
- 数据库、Redis、Caddy 和闲鱼容器的身份、health、启动时间。

若无法通过独立可信方式建立会话、验证主机身份和读取这些状态，停止生产升级。不得从旧脚本、聊天记录或记忆中提取/重用硬编码认证信息。

## 七、升级后必须验证

1. 登录页、仪表盘、模型广场、插件管理和审计入口仍在。
2. `/image-studio`、`/video-studio`、`/image-canvas` 返回 200。
3. 公网加载的 JS hash 与候选 `dist` 完全一致。
4. 生图工作台能生成图片，用户工作台参考图仍为单张。
5. 图片历史能读取、上传、下载，保留上限是 10。
6. 视频工作台能读取价格、预计费用、快速创建 Key、显示进度。
7. 视频刷新后仍能预览最近 2 个成品。
8. 纯视频分组不会被生图权限拦截。
9. 账号测试成功后状态和 `schedulable` 都恢复。
10. CSP 包含 `media-src 'self' blob: data: https:`。
11. Postgres、Redis、闲鱼容器没有被重建或删除。

## 八、敏感信息

本文件不记录 API Key、账号密码、数据库密码、JWT Secret、Cookie、Token 或服务器登录凭据。升级记录也不得包含这些值。
