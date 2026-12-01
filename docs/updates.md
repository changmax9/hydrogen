# 应用更新与版本说明

`Config/Version.xcconfig` 是应用版本的来源。展示版本用于设置页、包名和发布标签，`CURRENT_PROJECT_VERSION` 用于 Sparkle 的更新顺序，必须大于已发构建号。保留现有 bundle ID、更新公钥和用户数据目录。

1. 为该版本创建 `Resources/ReleaseNotes-<版本>.json`，沿用现有文件的结构和八种语言。应用从包内读取与当前展示版本匹配的文件。「设置 → 关于」可离线打开全文。
2. 运行 `swift test` 与 `./script/package_unsigned.sh`。打包脚本从构建产物读取展示版本，生成 ad-hoc 签名的 Apple Silicon 安装包和 SHA-256。
3. 例如 1.0 使用 `./script/prepare_update.py dist/release/Hydrogen-1.0-arm64.dmg`。脚本挂载最终 DMG，校验应用签名，读取版本与说明，通过钥匙串账户 `com.maxchang.MDrop` 取得 Sparkle 签名，并用包内公钥验证整个 DMG。候选 feed 写在 DMG 旁，保留历史条目。更新对话框的中英文说明来自同一份包内文案。
4. 正式发布时，将候选 feed 所指向的这个 DMG 和校验文件上传至 `v<版本>` 的 GitHub Release。核验公开下载的长度和 SHA-256 后，将对应的候选 feed 更新至主分支 `appcast.xml`。重新打包会改变 DMG 字节，需要重新签名。
5. 用旧版的独立测试副本执行「检查更新」，核对版本说明、安装后版本与历史恢复，再宣告推送完成。Sparkle 按系统设置检查可用更新，由用户确认安装。
