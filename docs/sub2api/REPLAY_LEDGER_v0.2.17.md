# 升级前 Replay Ledger: v0.2.13-custom -> v0.2.17

生成时间：2026-10-19

逐项状态分为：`待候选审计`、`待线上核验`、`上游采用`、`候选已通过`。切换生产前不得保留任何未决定、仅写“保留定制”或没有验证证据的条目。最终候选审计应以 `REQUIRE_REPLAY_EVIDENCE=true` 运行，并把每项证据写回 manifest 的 `replay_evidence`。最终结果另存为 `UPGRADE_RECORD_<日期>.md`。

候选源码：待从官方目标 tag 建立的干净 worktree

| ID | 目标版本判断 | 重放决定 | 目标源码/依赖 | 验证 | 状态 |
| --- | --- | --- | --- | --- | --- |
| image-studio | 目标 tag 未发现同名用户工作台 | 直接保留页面、路由与侧栏 | ImageStudioView.vue, router, AppSidebar | 构建成功；ImageStudioView-8xpis2Hr.js；待服务器路由/人工生成 | 候选部分通过 |
| image-reference-single | 本站单图界面行为 | 保留单图选择，不按旧文档实现四图 | ImageStudioView.vue | 源码确认单文件 input；typecheck/build 通过 | 候选源码通过 |
| image-model-priority | 目标 tag 未发现同名字段 | 在官方 v0.2.17 openai_images.go 上最小叠加模型循环 | openai_images.go + 3 个 service 文件 + 设置 UI | Go tests + 设置保存 + 模型切换日志 | 待候选审计 |
| image-presets | 目标 tag 无本站模板 | 新增文件并保留 | studioPresets.ts | 商品换背景构建资源存在；i18n/build 通过 | 候选部分通过 |
| image-history | 目标 tag 未发现该接口 | 新增 handler、路由和用户 API | image_history_handler.go 等 | Go tests + 保存/读取/下载 | 待候选审计 |
| image-canvas | 目标 tag 未发现该页面 | 新增页面、路由与侧栏 | ImageCanvasView.vue | ImageCanvasView-pV7vta4h.js 构建；待服务器路由 | 候选部分通过 |
| video-studio | 目标 tag 无该用户工作台 | 新增页面、路由与侧栏 | VideoStudioView.vue | VideoStudioView-swZhWJv-.js 构建；待真实视频任务 | 候选部分通过 |
| video-pricing-ui | 上游保留价格字段，工作台展示是本站 | 在官方 GroupsView 新 i18n 结构上重放价格单位文案 | GroupsView.vue, VideoStudioView.vue | typecheck/build 通过；待价格 0 与模型价回退人工测试 | 候选部分通过 |
| video-quick-key | 目标 tag 无此交互 | 保留页面逻辑 | VideoStudioView.vue | typecheck/build 通过；待无 Key 用户人工测试 | 候选部分通过 |
| video-blob-download | 目标 tag 无本站 CSP 片段/工作台行为 | 在官方 config.go 上仅加 media-src | config.go, VideoStudioView.vue | 源码已合入；待构建镜像和线上 CSP 头 | 候选源码通过 |
| video-result-cache | 目标 tag 未发现该缓存服务 | 新增文件并接线到官方 Grok media 流 | video_result_cache.go, grok_media.go | 第 3 个视频淘汰最旧 | 待候选审计 |
| strict-image-group | 目标 tag 仍是宽松组判断 | 保留严格名称和 allow 标志 | image_generation_intent.go | 其他组图片请求 403 | 待候选审计 |
| video-group-bypass | 目标 tag 仍有生图门禁对视频创建生效 | 只在视频创建路径跳过生图门禁与槽位 | grok_media.go | 纯视频组可创建任务 | 待候选审计 |
| account-recovery-schedulable | v0.2.17 仍未同步恢复 schedulable | 保留 ClearError 与恢复函数最小补丁；检查恢复路径是否统一传入调度选项 | account_repo.go, ratelimit_service.go | 失败后成功测试 status/schedulable | 待候选审计 |
| i18n-modules | 目标 tag 结构确认后按新目录重放 | 不覆盖官方整个 locale index | zh/en Studio modules + index | vue-tsc 通过；i18n 3/3 通过 | 候选通过 |
| deployment-caddy | 当前本地文件为示例，生产来源在服务器 | 保持生产 Caddy 不变；另行采集与校验；验证公网 200 不能替代文件校验 | live /opt/sub2api/deploy/Caddyfile | 校验和/validate/闲鱼转发 | 待线上核验 |
| low-memory-build | 官方 Dockerfile 只需保留其 Go 镜像升级 | 在官方最新 Dockerfile 上叠加内存和环境变量 | Dockerfile, vite.config.ts | vue-tsc/i18n/vite build 通过；Docker 镜像构建待服务器 | 候选部分通过 |
| upstream-image-failover | 官方原生 | 不重复实现，保留官方代码 | openai_images.go | 现有 failover 测试 | 上游采用 |
| upstream-v0.2.17-impact | v0.2.17 新增共享文件与迁移 | 恢复上游平台/限流代码，仅保留本站局部行为 | Dockerfile, config.go, GroupsView.vue, migrations 242-245 | 上游文件冲突已修正；待 Go/数据库迁移验证 | 候选部分通过 |
| prod-caddy-source-correction | 文档快照与实际服务器不可混用 | 从服务器只读采集，应用升级不改 Caddy；记录生产文件 SHA-256 | live Caddyfile | SHA-256 + validate | 待线上核验 |
