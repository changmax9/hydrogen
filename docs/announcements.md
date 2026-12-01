# Hydrogen 公告

启动、系统唤醒或进入「设置 → 关于」时，应用读取 `changmax9/hydrogen` 的 `announcements` 分支上的 `current.json`。客户端先请求 GitHub Raw，再尝试 GitHub Contents API。成功后 30 分钟内复用结果。网络失败后沿用本次运行中上一次有效响应的展示时间窗，下次检查可以重试。

新公告会在设置窗口内展示。打开期间正文可滚动，底部关闭按钮始终可用。关闭后可在「关于」重读。一次或每天展示的规则按公告 ID 和本地日历计，同一台 Mac 保存最近 50 条关闭记录。

## 发布与撤回

请在仓库根目录运行下列命令。发布和撤回使用已登录的 GitHub CLI。第一次发布会创建独立分支，后续更新使用当前文件的 SHA。工作区和应用发行版都不需要切换。

```sh
# 预览。去掉 --dry-run 与 --output 即正式发布。
./script/announce.py publish --id file-export-notice --kind notice --display-policy once \
  --title "文件导出提醒" --body "在覆盖压缩包之前，请确认保存位置。" \
  --title-en "Export reminder" --body-en "Check the destination before replacing an archive." \
  --dry-run --output /tmp/hydrogen-announcement.json

./script/announce.py status
./script/announce.py clear
```

多语言正文可直接编辑本地 JSON。

```sh
./script/announce.py publish --content-file Resources/ReleaseNotes-1.0.json \
  --kind update --id hydrogen-1-0 --dry-run
```

此入口读取文件中的标题、正文、徽标和各语言译文。公告 ID、展示规则及链接由发布参数指定。预览通过后去掉 `--dry-run` 即可推送；以后也可以从工作区外的本地文件发布。

长正文可用 `--body-file` 保留换行。维护通知用 `--kind maintenance`，另有 `notice`、`update` 和 `warning`。用 `--starts-at`、`--expires-at` 指定 ISO 8601 时间，用 `--min-version`、`--max-version` 按展示版本筛选。需要每天提醒用 `--display-policy daily`。同一 ID 的一次性公告保留已读状态，需要重新提醒时使用新 ID。

使用 `--badge`、`--action-title` 和 `--action-url` 设置徽标和操作按钮。链接须为无内嵌凭据的 HTTPS 地址。客户端按当前语言、基础语言、原文逐字段回退。文本只作纯文本展示。JSON 使用 `schemaVersion: 1`，完整载荷上限为 64 KiB，撤回使用 `"announcement": null`。

在测试副本启动前设置 `HYDROGEN_ANNOUNCEMENT_FILE=/tmp/hydrogen-announcement.json`，客户端会读取本机预览文件。验证长文滚动、关闭和重开可使用预览文件。运行 `./script/test_announce.sh` 验证命令行。
