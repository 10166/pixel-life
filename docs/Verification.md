# 一寸文明 · 本机验收记录

[启动与玩法](../README.md) · [产品设计](Pixel-Life.md) · [分时代美术规范](Era-Art.md) · [苇湾故事集](Pixel-Life-Stories.md)

本轮使用 Apple M6、16 GB 内存、macOS 27.2.1 和单台 2560 × 1440 pt、2× 显示器。Command Line Tools 提供 Apple Swift 6.4.2 和 macOS SDK 27.2。最低部署版本为 macOS 14，系统节拍需要 14.2。所有插画、像素动画、音效及视频均由项目源码生成。

## 先看实物

![蒸汽机车、流线型高铁和磁悬浮车在相同尺度下的车身与站台](media/ThreeTrains.png)

| 观察点 | 对照画面 |
| --- | --- |
| 同一河湾和镜头 | [六代全景](media/SixEras.png) · [建筑图谱](media/Districts.png) · [列车剪影](media/Silhouettes.png) · [站台停靠](media/Platforms.png) · [穿过隧道](media/Portals.png) |
| 昼夜与季节 | [黑白与交错壁纸上的晨昏](media/DawnDusk.png) · [夜班](media/NightShift.png) · [轮廓增强](media/Contrast.png) · [三种河岸](media/Riverbanks.png) · [地方民居](media/LocalHomes.png) |
| 观察与操控 | [首次试放](media/Welcome.png) · [近景与总览](media/Observatory.png) · [自动取景](media/Tour.png) · [随车](media/TrainRide.png) · [手册](media/Handbook.png) |
| 谋生与往来 | [农牧两条路线](media/TwoRoutes.png) · [工坊](media/Workshop.png) · [羊毛棚](media/Trade.png) · [各代互市](media/Markets.png) · [六种地方节庆](media/Fairs.png) |
| 生命与乐声 | [牧羊犬](media/Sheepdogs.png) · [候鸟翼姿](media/Wings.png) · [各代乐器](media/StreetMusic.png) · [街头乐队](media/Music.png) · [少一拍的歌](media/Duet.png) |
| 人与地方 | [手艺簿](media/Album.png) · [编年史](media/Chronicle.png) · [北门今昔](media/Compare.png) · [并排明信片](media/Postcard.png) |
| 两段故事相遇 | [十二段小景](media/BaysideStories.png) · [四篇相逢](media/Meetings.png) · [停在渡船挑灯的一帧](media/Ferry.png) · [船灯明信片](media/Lamp.png) |
| 遗产与新纪元 | [旧物图录](media/Archive.png) · [十七件旧物](media/Keepsakes.png) · [在轨](media/InOrbit.png) · [废墟和复绿](media/Rebirth.png) · [第二次仰望](media/FirstStar.png) · [放映手册](media/FilmGuide.png) |

美术对照图采用实色衬底便于看清轮廓。常驻层的天空是透明像素。`make gallery` 另生成 18 张透明原图，位于 `build/Gallery/matrix`。`make preview` 在 `build/Preview` 保存原生界面和明信片。诊断只采集游戏自己的视图。

## 发行包与可复现性

- `make verify` 通过了故事原文与工程同步、plist 和共享方案语法、35 组命令行检查、8 组共 27 项 Swift Testing、100 个固定种子、画册、原生界面、影片写入与中止、SpriteKit、双开写入锁和启动检查。
- 逐一核对了 Xcode 工程中 5 个目标的 136 个 Swift 文件和共享方案引用。命令行工具链实际编译了 Swift Package。
- `make release` 生成通用二进制。`lipo` 识别出 arm64 和 x86_64。解压后核对执行权限、架构、二进制摘要和严格代码签名。签名为本机临时签名。
- 通过 LaunchServices 启动实际应用包，检查菜单栏应用策略、不激活前台及定时退出。探针在内存中运行，不接触正式存档。另用普通模式在锁屏期间后台启动，核实应用路径、菜单栏模式和正式存档写入锁，前台应用未改变。
- `make source` 仅收集工程、资源、脚本、设计原稿、源码和测试。在新的临时目录解压并逐文件核对，重新构建应用，运行 `make check-project app test unit epochs COUNT=40`。不打包本地存档、凭据、日志或构建缓存。

| 本次发行物 | SHA-256 |
| --- | --- |
| [主题安装盘](https://github.com/10166/pixel-life/releases/download/v1.0/Pixel-Life-1.0-universal.dmg) | `10aacb31f42d13e576f06f8bb00c4d8f113682b74f487ff259ff4e931b560051` |
| [通用 ZIP](https://github.com/10166/pixel-life/releases/download/v1.0/Pixel-Life-1.0-macOS.zip) | `1c8ffa8d4edfa9d2444173aef86b03679c3f818300cf5c5112a449cf42a62dd1` |
| 应用包内 `Contents/MacOS/PixelLife` | `603c573c438137e2cc9f1aefc68bb412e316d4f5eddb72e65804bb02a5158142` |

重新构建时临时签名、磁盘的创建时间和二进制标识可能改变。[校验清单](https://github.com/10166/pixel-life/releases/download/v1.0/SHA256SUMS.txt)对应 1.0 发布页的附件。

### 安装窗口与分发

![星空下的牧场和发射架，安装时把游戏图标拖向右侧](media/Installer.png)

[安装美术](../Tools/InstallerArt)复用了人物、羊、磨坊、蒸汽列车与航天建筑。[磁盘图标](media/Volume.png)单独画了载着营地的小硬盘。上图在排版时合成了系统图标，实际图标与标签由 Finder 绘制。[拖动示意](media/Install.png)共 43 帧，播放两遍。安装盘用静态双分辨率 TIFF，不含自启动脚本。

- 用只读方式挂载最终压缩镜像，核对 760 × 480 pt 窗口、112 pt 图标、两个可见项目及右侧符号链接 `/Applications`。macOS 在重新挂载后能分别解析背景别名和书签，AppKit 读到 760 × 480 和 1520 × 960 两个像素尺寸。
- 把应用复制到新的临时安装目录，逐文件核对 SHA-256、双架构、执行权限与严格代码签名。推出镜像后，LaunchServices 能启动安装副本。探针以菜单栏模式运行，保持原前台应用并按时退出。没有写入系统的应用程序目录。
- 本机锁屏时通过读回 Finder 布局、系统图片解码和真实文件复制检查安装流程。没有手动拖拽，也没有把合成图当作 Finder 截屏。
- 镜像和应用都是本地临时签名。本机没有 Developer ID 证书，未做 Apple 公证。两者都通过了 `codesign --verify --strict`，`spctl` 对这两件发行物的分发评估均返回 `rejected`。

## 固定种子与自然演进

`make sweep COUNT=10000` 逐步推演种子 0–9999，升空前不施法。沿河耕作 3,893 局，四季换牧 6,107 局。记录到粮荒 0 局、卡死 0 局。每局升空后输入一次完成蓄力的陨星，10,000 局全部进入下一纪，检查了 4–8 位新居民、旧卫星与「不落星」。

| 首次到达 | 纪元日中位数 | 最早至最晚 |
| --- | ---: | ---: |
| 游牧营地 | 1 | 1 |
| 农耕聚落 | 5 | 5–7 |
| 封建王朝 | 57 | 53–67 |
| 蒸汽时代 | 129 | 123–140 |
| 电气都市 | 216 | 209–227 |
| 航天时代 | 318 | 311–330 |
| 卫星入轨 | 366 | 358–378 |

按漫游倍率换算，首次入轨为 549.68–596.42 秒。此区间来自批量模拟。实际进程还要处理计时器与窗口调度，见下节。标准速度每个模拟日 90 秒，发射后世界仍继续运行。

### 两纪并行快验

首批一万局用时 38.78 秒。第二批 `make epochs COUNT=10000 START=10000` 覆盖另外一万个种子，11 路并行，133.54 秒完成 3,243,947,250 个固定步。每局运行两纪，第一次发射后施放陨星，检查新居民、旧卫星、回信、天文台解码和第二次发射。两纪各六章铜铃故事顺序正确，最终全部保留两颗卫星。

| 跨纪检查 | 结果 |
| --- | --- |
| 八种玩法，每种 1,250 局 | 自然演进、河湾降雨、牧场降雨、风声传承、引雷研究、庇护旧物、小陨石、焦土复绿 |
| 五个读档时点，每个 2,000 局 | 陨星待落、废墟复绿、重生、收到回信、第二次发射 |
| 第二纪收信 | 第 142–160 日，中位数第 148 日。羊铃 8,750 次，风声 1,250 次 |
| 第二纪入轨 | 第 349–370 日，中位数第 355 日。沿河耕作 1,541 局，四季换牧 8,459 局 |

快验给正式计时器输入虚拟时间，每批精确推进 150 步。每局进行一次内存中的二进制 plist 编码、正式解码和恢复。另有 139 局同步运行一份不读档的逐步推演，比较各阶段的完整世界状态。前 40 局再以单线程和 11 路并行分别运行，逐行结果相同。可用 `JOBS=2` 限制并发。快验不等待现实时间，实际文件替换、渲染、窗口与内存另测。

## 实时时钟与资源

测试使用原生应用包内可执行文件的独立副本。长测将地面设为不可见，保留计时器、绘制、面板、模拟和磁盘写入，独立存档，不激活前台。长测会在显示器锁定时继续计时，正式版收到锁屏、显示器睡眠或系统睡眠通知后会停止绘制。

CPU 取 `getrusage` 的用户态与内核态 CPU 时间，100% 代表一个核心。RSS 取 Mach `resident_size` 定时采样中的最大读数。帧耗时取主线程单次更新的墙钟时间。读数不计独立的 WindowServer 或 GPU 用量，也不能推断整机功耗。

### 同一发行包的实测

| 场景 | 时长（秒） | 帧数 | 平均 CPU | 采样峰值 RSS | 最慢一帧 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 常驻电气都市，20 pt，48 人 | 300.01 | 4,501 | 1.49% | 72.9 MiB | 4.39 ms |
| 增强轮廓，36 pt，48 人 | 300.01 | 4,501 | 1.89% | 69.6 MiB | 3.03 ms |
| 放大近景与自动取景，48 人 | 240.09 | 5,761 | 8.96% | 136.3 MiB | 6.73 ms |
| 沿河耕作的十分钟漫游，种子 1 | 630.03 | 9,566 | 1.77% | 80.0 MiB | 87.02 ms |
| 自动取景并截图，种子 1206 | 630.08 | 15,144 | 9.35% | 163.7 MiB | 85.88 ms |

常驻目标为单核 3% 以内、RSS 低于 150 MB。近景还绘制放大的街道与缩略图，取景验收会额外抓取 PNG。把这些工作量单列，避免与常驻成本混淆。

- **沿河耕作的十分钟漫游，种子 1** 在 568.12 秒首次入轨。施放陨星后 13.34 秒，7 位新居民看见「不落星」。
- **自动取景并截图，种子 1206** 在 566.21 秒首次入轨。施放陨星后 13.31 秒，8 位新居民看见「不落星」。截至重生已取景 64 次，三代列车均停靠。卫星第二次闪光时，镜头同时留住孩子和旧卫星。

每轮诊断在 `.build/Checks/` 下保留启动参数、原始日志、起止时间与 SHA-256。`make report` 仅汇总当前二进制和当前 Swift 源码均匹配的已完成任务，生成 `build/验收记录.json` 和 `build/性能采样.csv`。长测还核对最终存档中的纪元、步数与人口。缺项会列出，换过二进制的往期结果不填入当前成绩。

### 进站、升空与第二次仰望

同一局自动取景留下了[蒸汽机车装车](media/VisitSteam.png)、[雨中高铁停靠](media/VisitExpress.png)、[磁浮接驳桥](media/VisitMaglev.png)、[首次升空](media/VisitLaunch.png)和[不落星](media/VisitStar.png)。这些画面来自实际计时中运行的近景。自动截帧只读取本应用的窗口内容。

![第二纪的孩子指向第一纪的卫星，第二次闪光时两者同框](media/VisitStar.png)

两轮漫游最长的单次更新都发生在包含升空和撞击的最后一分钟采样区间。期间可能有短暂停顿。放大近景并自动截帧时，采样内存超过了常驻地面的 150 MB 目标。

## 桌面与系统交互

- 正常态实测地面为 2560 × 34 pt，20 pt 绘景加 14 pt 透明天际。基线在可用区域下沿上方 1 pt。早期未锁屏时，WindowServer 在该处命中了下层窗口，地面保持非关键窗口，窗口抓图为 5120 × 68 物理像素。通用包复测时主机锁屏，明确跳过了物理命中测试，改用应用内事件核对。没有向其他应用发送鼠标或键盘操作。
- AppKit 测试覆盖三档高度、负屏幕坐标、部分遮挡、自动隐藏、拖动、右键、Esc、超时、失焦和离开有效区域。模拟了锁屏、用户会话和显示器休眠重叠时的两种恢复顺序。用真实窗口几何处理屋檐挡雨，只保留坐标。
- 100 次依次施法，每 20 次读取的 RSS 取整后均为 132 MiB。100 次快速替换的结果依次为 131、131、131、131、130 MiB。两者结束时均只有一条常驻地面，越界特效面板已清空。影片导出与施法同轮测试曾到 152 MiB。
- 在 20、28、36 pt 各档用 SpriteKit 实际渲染，共检查 66 帧透明特效的范围、变化和落点。IOSurface 验证行跨度、尺寸变化和表面重用。Metal 与 CPU 对照 54 帧共 5,947,200 像素，切换轮廓时未发现过期帧。
- 以预设城市实连天气接口，获得天气代码与日照表。适配器测试覆盖无网、数据异常、20 分钟刷新、两小时过期、时钟回退、重连和取消。合成信号验证 CPU 负载衰减、音乐起音、拒绝授权、切换输出设备、音频中断和「工作中」停止采集。使用 AVAudioPlayer 解码全部 24 段音效，未播放测试声音或请求系统混音权限。

## 画面与性能回归

固定 2560 pt 宽、20 pt 高，`make compare` 在同一进程交替跑直接绘制和复用场景。每个时代各四轮，每轮各画 4,320 帧。下表为 CPU 时间中位数，只包含纯绘制和模拟步骤，不含窗口提交。

| 时代 | 直接绘制 µs/帧 | 复用后 µs/帧 | 耗时降低 |
| --- | ---: | ---: | ---: |
| 游牧营地 | 63.78 | 45.26 | 29.05% |
| 农耕聚落 | 91.13 | 67.91 | 25.48% |
| 封建王朝 | 103.74 | 75.83 | 26.90% |
| 蒸汽时代 | 122.13 | 92.63 | 24.16% |
| 电气都市 | 126.53 | 98.43 | 22.21% |
| 航天时代 | 138.90 | 108.15 | 22.13% |

- 给固定的河岸和轨道换光时，只处理不透明像素。每块地最多保留前一次主建筑和邻居的着色结果。光照、积雪、镜像或动作变化时重新绘制。车站时钟、气闸、火箭组装、钟摆和施工保留逐帧更新。
- 直接绘制和复用场景作了 4,320 次逐像素比较。另用优化前后的独立程序导出画册，40 个 PNG 文件的 SHA-256 逐一相同。还有 792 次近景裁切比较、432 帧跨时代分屏比较、312 帧带行尾填充的轮廓比较。测试了窄屏、超宽屏、轨道接替、站台停靠、门户遮挡、车组退场及现代街区不出现旧时代素材。
- 实际常驻画面和放大的近景读取同一份世界快照。六代车组、工种、服饰、居民避让、三种候鸟与 24 个翼姿、犬只寻羊、乐队成员和散场都有绘图或选择测试。

## 故事、存档与放映

- 校验 72 章原故事和 72 章分支、4 篇相逢、17 件旧物、17 项技术与 6 种节庆。编年史最多保留 512 条记录、32 帧关键场景。被挤出缓存的旧影会按时代重建，并显示复原提示。
- 「少一拍的歌」以独立时钟运行。按毫秒扫描按键判定与第四盏灯是否一致，检查每轮的第一次回应、七种有效答拍组合、读档、重演、重复演奏、取消和跨纪遗物。六代合奏及空拍共比对 216 组画面。合奏只在近景接收空格与鼠标，不接管桌面。
- 用 27 种损坏字段、旧档缺字段、新版存档、磁盘写入失败、离线重试、蓄力中断、灾前恢复和反复灭世验证存档。双开时第二个写入者退出，原进程保留种子，再启动可以继续推进。创建分支会保留原本的地形和随机状态，非当前河湾不补算时间。
- 原生界面取样 54 个状态。54 次手册导航覆盖营地、都市和废墟。回忆支持暂停、逐帧、拖动和倒看，放映时持续运行真实世界，回放操作不触发二次结算。
- 影片采用 1536 × 864、24 fps 的 H.264 画面与 AAC 声音。导出后逐帧回读并检查声音。主动中止后原有文件保持不变，临时写入目录已清理。

| 原生样片 | 帧数 | 片长 |
| --- | ---: | ---: |
| [一枚铜铃](https://github.com/10166/pixel-life/releases/download/v1.0/Pixel-Life-1.0-Bell.mp4) | 1,296 | 54 秒 |
| [第一场雨](https://github.com/10166/pixel-life/releases/download/v1.0/Pixel-Life-1.0-Rain.mp4) | 714 | 29.75 秒 |
| [第一束电](https://github.com/10166/pixel-life/releases/download/v1.0/Pixel-Life-1.0-Lightning.mp4) | 660 | 27.5 秒 |
| [第二次仰望](https://github.com/10166/pixel-life/releases/download/v1.0/Pixel-Life-1.0-Star.mp4) | 1,227 | 51.125 秒 |

## 如何复跑

先在仓库执行 `make verify`。如要重建安装盘，最后运行 `make dmg`。之后直接调用诊断脚本，避免其他目标按本机架构重新打包。

```sh
make verify
make sweep COUNT=10000
make epochs COUNT=10000 START=10000
make compare
make film stories
make dmg
make check-dmg
xcrun swift Scripts/launch-check.swift
python3 Scripts/lock-check.py

for test in smoke screening effects preview weather stress
do
    bash Scripts/diagnose.sh "$test"
done
DURATION=300 bash Scripts/diagnose.sh profile
BAND=36 DURATION=300 bash Scripts/diagnose.sh contrast
DURATION=240 bash Scripts/diagnose.sh lens
SEED=1 DURATION=630 bash Scripts/diagnose.sh journey
SEED=1206 DURATION=630 bash Scripts/diagnose.sh guide

SEED=1206 DURATION=59405 bash Scripts/diagnose.sh soak
SEED=1 DURATION=61205 bash Scripts/diagnose.sh standard
python3 Scripts/report.py --complete
```

两次长测可在两个终端同时运行。`weather` 会请求预设城市的公开天气数据。离线环境可跳过这一项，用 `make report` 查看已完成的项目。

## 实机边界

本机没有完整 Xcode，无法在 IDE 中点击构建，也未使用 Instruments 测量功耗。x86_64 只完成交叉编译、架构与签名校验。仍需 macOS 14 与 Intel 真机、物理副屏热插拔、不同 Dock 方向与放大、整机休眠、全屏工作流、长时间真实打字与文件拖放，以及主动授权后的系统混音复验。应用没有跟踪单个 Dock 图标，不包含开机自动启动、商店发行或 Apple 公证。
