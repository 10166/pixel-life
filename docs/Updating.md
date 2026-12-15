# 应用内更新

## 安装与操作

从 1.0.1 起，菜单栏的小屋提供「检查更新…」。旧版 1.0 需要手动安装一次新版。先退出游戏，打开新版 DMG，将应用拖入「应用程序」替换旧版，推出磁盘后再打开游戏。

默认每天向 GitHub 查询一次正式版。新版本可用时，小屋旁的太阳变成向下的箭头，菜单中会显示新版本号。在「设置 → 关于与更新」可以关闭自动检查、主动检查、阅读说明或开始下载。下载中可取消，安装前会同步写入当前河湾。锁屏、影片导出、施法、只读存档或存档出错时不会替换应用。检查和下载都不需要 GitHub 账户，不上传存档或设备清单。

在只读安装盘或系统隔离运行的路径下，先把应用复制到可写的「应用程序」文件夹。应用不会请求管理员权限。升级不会改变 `~/Library/Application Support/PixelLife/` 的位置。

## 升级到 1.3

1.3 使用第 3 版存档。第一次覆盖旧格式文件前，会在对应河湾的 `Archive-v1/` 或 `Archive-v2/` 下保留原件。这两处不参与自动轮换。1.0、1.0.1 使用第 1 版存档，1.1、1.1.1 和 1.2 使用第 2 版。旧应用不能读取 1.3 写入的新进度。如需保留原来的安装和所有分支，升级前请备份整个 `~/Library/Application Support/PixelLife/`。

### 原来接过电话，升级后会怎样？

「余灯」现在随河湾里的停电发生。进入旧档会先看到原来的城，玩家无需为升级额外经历一场灾难。

| 1.2 中的进度 | 1.3 中的去向 |
| --- | --- |
| 只有来电，还没开始探路 | 保留旧记录，等待本城真正停电 |
| 正在找人，或中途离开 | 本河湾下次发生停电时续上路线、已救地点和留言，连调频一半的指针也会保留。人员按当时的居民名单安排 |
| 已点灯或发报 | 留在编年史，仍可重温。旧结局不会追溯改变当前城市的物资 |

在 1.3 已经发生的停电中退出，重启即从当前搜救位置继续。预警、搜救、队伍返回和复明都使用这座河湾的存档。离线期间不结算搜救。想再遇见一次停电，可参考[北门停电的那一夜](../README.md#北门停电的那一夜)。

已有进度沿用原种子。想让当前文明一直保留同一种地方风格，请到「设置 → 风土与变迁」点击对应卡片。每个存档单独保存文明速度、暂停状态和事件频率。

## 更新协议

- 通过 GitHub [最新正式版的固定附件链接](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases)取得 [Pixel-Life-Update.json](https://github.com/10166/pixel-life/releases/latest/download/Pixel-Life-Update.json)。仅允许指定仓库的 HTTPS 发布地址和 GitHub 的资源服务器。
- 清单封装了 Base64 编码的 JSON 和签名。用内置公钥和 [CryptoKit](https://developer.apple.com/documentation/cryptokit/curve25519/signing/publickey) 验证 Ed25519 签名，再检查应用标识、系统版本、版本号和构建号。发布版本及构建号必须同时递增。下载路径由客户端根据数字版本号构造。
- 对 ZIP 核对长度和 SHA-256 后才解压。安装前再次核对可执行文件的摘要、应用标识、版本和[代码签名](https://developer.apple.com/documentation/security/secstaticcodecheckvalidity(_:_:_:))。更新签名和 Apple Developer ID 公证是两件事。本版只有本地临时签名，未经 Apple 公证。
- 应用在原目录下准备临时副本。支持原子交换的文件系统直接交换两个目录，其他文件系统先备份。启动新应用前，旧进程完成存档写入并释放写锁。启动失败会尝试回退，若系统拒绝回退，界面会提示备份路径。

## 维护者发布步骤

常规源码编译不需要签名私钥。正式发布需要本机钥匙串中的发布密钥，私钥不进入源码、临时文件或发布附件。请通过钥匙串安全地备份。丢失旧密钥会让已安装客户端无法验证后续版本。

1. 在 `Resources/Info.plist` 同时提升 `CFBundleShortVersionString` 和 `CFBundleVersion`。同步项目并运行 `make verify`。
2. 运行 `make dmg`，生成通用 ZIP 和安装盘。用 `xcrun swift Scripts/update-key.swift --public` 核对本机签名密钥的公钥。仅另行发行独立分支时才需要 `--create` 并更新内置的公钥、仓库路径和钥匙串标识。
3. 在发行机上运行 `SUMMARY='本次更新的中文摘要' make sign-update`。命令核对应用、ZIP 及内置公钥后生成 `build/Pixel-Life-Update.json`。通过 `make check-update` 验证拒绝被修改的内容、原地替换、回退、重启和存档延续。
4. 在 `v版本号` 的 GitHub Release 草稿放入 `Pixel-Life-版本号-universal.dmg`、`Pixel-Life-版本号-macOS.zip`、`Pixel-Life-Update.json` 与 `SHA256SUMS.txt`。ZIP 使用 `build/一寸文明-macOS.zip` 原件改名。签名后不要重新打包。
5. 发布为最新正式版后，用 `make check-live-update` 通过真实网络和同一套客户端代码从 GitHub 拉取、校验并在临时目录中升级。所有测试都使用一次性存档。当前默认验证 1.2 到 1.3。可以另跑 `bash Scripts/check-update.sh --v111` 校验 1.1.1、`bash Scripts/check-update.sh --v11` 校验 1.1、`bash Scripts/check-update.sh --v101` 校验 1.0.1 和 `bash Scripts/check-update.sh --legacy` 校验 1.0 的存档升级。在 `.build/Release-版本号/build/` 中放入对应旧版应用即可复验真实的版本切换。没有旧版时，脚本会将本地应用副本的版本号调低，仅用于检查替换流程。
