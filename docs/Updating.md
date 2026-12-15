# 应用内更新

## 安装与操作

从 1.0.1 起，菜单栏的小屋提供「检查更新…」。旧版 1.0 需要手动安装一次新版。先退出游戏，打开新版 DMG，将应用拖入「应用程序」替换旧版，推出磁盘后再打开游戏。

默认每天向 GitHub 查询一次正式版。新版本可用时，小屋旁的太阳变成向下的箭头，菜单中会显示新版本号。在「设置 → 关于与更新」可以关闭自动检查、主动检查、阅读说明或开始下载。下载中可取消，安装前会同步写入当前河湾。锁屏、影片导出、施法、只读存档或存档出错时不会替换应用。检查和下载都不需要 GitHub 账户，不上传存档或设备清单。

在只读安装盘或系统隔离运行的路径下，先把应用复制到可写的「应用程序」文件夹。应用不会请求管理员权限。升级不会改变 `~/Library/Application Support/PixelLife/` 的位置。

## 升级到 1.2

1.2 继续使用第 2 版存档。「余灯」的来电状态、派出的队伍、当前地点、收到的留言和结局都跟着各自的河湾保存。接听期间原文明的时钟暂停。退出再启动，可以从上次搜救的位置继续。

1.1 和 1.1.1 能读取同一版本号的存档，但不认识新增的搜救字段。用旧版本打开并写回 1.2 存档会丢失这些字段。如需降级，请先另存整个存档目录。

## 从早期版本升级

1.1.1 和 1.1 使用相同的存档格式，原来的河湾、编年史、灾前存档和留影都可以接着用。每次存档会重新读取磁盘上的原件。只有内容与上次成功写入的文件逐字节一致，才会跳过重复解码。应用重启、切换河湾或文件有变动时，都会重新校验。两份灾变存档可以同时编码，仍按灾前快照、备份、主档的顺序写入。

1.1 系列和 1.2 也会读取 1.0 和 1.0.1 的存档。每个河湾在首次覆盖旧格式文件前，将原始文件留在自己的 `Archive-v1/` 中。该目录不会参与自动轮换。新写入的主档采用第 2 版格式，旧应用会拒绝写入新版进度。若计划保留旧应用和所有分支，升级前可以另存整份 `~/Library/Application Support/PixelLife/`。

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
5. 发布为最新正式版后，用 `make check-live-update` 通过真实网络和同一套客户端代码从 GitHub 拉取、校验并在临时目录中升级。所有测试都使用一次性存档。当前默认验证 1.1.1 到 1.2。可以另跑 `bash Scripts/check-update.sh --v11` 校验 1.1、 `bash Scripts/check-update.sh --v101` 校验 1.0.1 和 `bash Scripts/check-update.sh --legacy` 校验 1.0 的存档升级。在 `.build/Release-版本号/build/` 中放入对应旧版应用即可复验真实的版本切换。没有旧版时，脚本会将本地应用副本的版本号调低，仅用于检查替换流程。
