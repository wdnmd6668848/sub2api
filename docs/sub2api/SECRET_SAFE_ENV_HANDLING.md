# 部署配置脱敏备份（升级前）

服务器上的 `.env` 可能包含数据库密码、JWT Secret、TOTP key 和 GitHub token。升级记录和基线不能保存原文件。

## 只记录键名

`collect-server-baseline.sh` 只输出 `.env` 的变量名。

## 本地受控脱敏副本

对于 Compose 的变量集合，生成一份保留非敏感默认值的脱敏文件，以便以后比较新增/删除的配置键：

```bash
cd /opt/sub2api/deploy
umask 077
awk -F= '
  /^[[:space:]]*#/ || /^[[:space:]]*$/ { print; next }
  {
    key=$1
    value=substr($0, length(key)+2)
    if (value == "") print key "="
    else if (key ~ /(SECRET|PASSWORD|TOKEN|KEY|COOKIE|CREDENTIAL|PRIVATE)/) print key "=<redacted>"
    else print key "=" value
  }
' .env > .env.redacted
chmod 600 .env.redacted
```

检查后把脱敏副本保存到升级证据目录。**原 `.env` 不得上传、写入文档、贴入聊天或放入 Git。**

切换到新版 Compose 时只追加官方新增的非敏感默认键，既有 secret 值保持原处。若需要修改 secret 值，单独确认并避免出现在输出中。

## 禁止

- 不得把 `.env` 整文件复制进候选 worktree。
- 不得把 secret 类变量写入升级记录。
- 不得通过回显整行命令检查配置；只比较键名集合。
- 检查 `.env` 时不要使用 `docker inspect` 的原始环境输出；它会把 secret 值写进终端。
