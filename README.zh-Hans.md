# HomePlay

**一双眼睛，刚好够说「我在」。**

HomePlay 是放在 Mac 桌面上的 3D HomeView。平时它安静地看着你；你靠近时，它才会亮起来，把计时器、正在播放的歌或新信息显示在眼睛旁边。在这里处理完，再直接回到刚才的工作窗口。夜深了，它会比你先睡。

[English](README.md) · [产品页面](https://homeplay.aaronlau.me/zh-hans/2.0/) · [44 秒演示视频（1.0 之前拍摄）](https://www.bilibili.com/video/BV1rTnz6YEmM/) · [小工具往事](https://homeplay.aaronlau.me/zh-hans/history/)

<img src="assets/github/hero-v2.gif" alt="从主画面上的眼睛拉远，看到整台机器" width="720">

[下载 2.0 beta 10](https://github.com/surfine/HomePlay/releases/download/v2.0.0-beta.10/HomePlay-2.0-beta10-macOS-arm64.zip) · [稳定版 1.0.8](https://github.com/surfine/HomePlay/releases/download/v1.0.8/HomePlay-macOS-arm64.zip)

需要 macOS 14 及以上和 Apple 芯片。两个版本都有 Developer ID 签名并通过 Apple 公证，采用 GPL-3.0-or-later 开源协议。**2.0 beta 10** 是预览版，可能存在问题；**1.0.8** 是稳定版。

- **1.0（`main` 分支）：** 3D 桌宠、多款表盘，以及来自 iPhone 的真实 CarPlay。
- **2.0（[`beta`](https://github.com/surfine/HomePlay/tree/beta) 分支）：** 补全 HomeView 的其余界面，包括主屏幕、内置 App、实时活动、人脸识别和语音助手 ClioTalk。

## 放到桌上

1. 解压下载的压缩包，把 `HomePlay.app` 拖进**「应用程序」**并打开。
2. 按提示设置语言、权限、iPhone 和外观。
3. 使用 CarPlay 时，第一次先用数据线把 iPhone 连到 Mac，并在 iPhone 上点「信任」和「配对」。画面出现后就可以拔线，之后的连接走 Wi-Fi。如果第一次拔线后没有连上 Wi-Fi，在 iPhone 的控制中心把 Wi-Fi 关一次再打开即可。

目前已在 iPhone SE（第 1 代，Lightning，iOS 15）和 iPhone 18 Pro（USB-C，iOS 27）上通过测试。如果你测试了其他机型，欢迎在 [issue](https://github.com/surfine/HomePlay/issues) 中附上型号和 iOS 版本。

[44 秒演示视频](https://www.bilibili.com/video/BV1rTnz6YEmM/)拍于 1.0 之前，有几款表盘和现在略有不同；[产品页面](https://homeplay.aaronlau.me/zh-hans/2.0/)上的 2.0 画面是用 App 内的示例数据实拍的。

## 怎么操作

从眼睛往下拉就能回到主屏幕，拉住不放可以打开 App 切换器；按住眼睛或按住 `F5` 可以跟 ClioTalk 说话。正在进行的事会留在眼睛旁边，点一下展开，看完自己收回去。

| 要做的事 | 怎么做 |
|---|---|
| 回到主屏幕 | 从眼睛往下拉 |
| 打开 App 切换器 | 从眼睛往下拉并按住 |
| 跟 ClioTalk（2.0）／Siri（1.0.8）说话 | 按住眼睛，或按住 `F5` |
| 打开控制中心 | 从右上角往下滑 |
| 在 CarPlay 和主屏幕之间切换 | 按空格键 |
| 在 CarPlay 里移动 | 按方向键、`Tab` 或 `Return` |
| 换表盘 | 按住屏幕 |
| 打开设置 | 右键，或按 `⌘,` |

拖动机身可以转动角度，双击恢复正面；双指张合（或按住 `Option` 滚动）可以缩放，三指拖移（或按住 `⌘` 拖动）可以移动窗口，双指轻点两下可以拆开机身。在 1.0.8 中，用力按屏幕（Force Click）即可进入 CarPlay，在 CarPlay 画面上右键可暂停播放；在 2.0 里回到主屏幕后，CarPlay 会继续播放并显示在眼睛旁边。

鼠标、触控板和键盘都能操作；在触控 Mac 和 Sidecar 里，用手指点按、滑动、按住和捏合时，眼睛也会跟着手指移动。

## 2.0 里有什么

> 注：beta 7 至 beta 10 陆续调整了部分界面（beta 8 把主屏幕和 App 上方的 👀 胶囊换成了平时隐藏的把手；beta 9 将大数字与胶囊改为系统 `NSGlassEffectView` Clear 玻璃并重做了即时动态展开卡；beta 10 以修正错误为主），最新改动请看 [beta 10 发布说明](https://github.com/surfine/HomePlay/releases/tag/v2.0.0-beta.10)。

- **主屏幕与小组件：** 长按图标半秒即可抖动整理，把一个图标拖到另一个上面就能建文件夹。同样尺寸的小组件可以叠放，并按时段把合适的那张换到最上面。支持浅色、深色、透明和着色四种外观，没有 Dock，最后一页是 App 资源库。Mac 桌面上的小组件（包括来自 iPhone 的小组件）也能放到这个主屏幕上。
- **Liquid Glass：** 系统支持时直接调用 macOS 的 Liquid Glass，较早的系统则由 HomePlay 自己绘制。原生 Liquid Glass、设备端语音和设备端模型需要 macOS 26 及以上。
- **控制中心：** 从右上角往下滑，可以使用正在播放、Mac 输出音量、屏幕亮度、番茄钟专注计时、访客模式、跟着我的相机以及 CarPlay。
- **表盘与年代：** 按住屏幕切换照片、模块、Typograph、Flow、天气、日历、陪伴的痕迹、黑色、岛以及 1988 年的 System 6。岛表盘还可以切换 1988（黑白像素）、2002（Aqua 蓝色果冻）或 2026（玻璃），眼睛的表情则保持一致。
- **内置 App：**
  - **天气：** 天空会动，下雨时屏幕上也会落雨；预报根据大致位置向 Open-Meteo 查询。
  - **音乐与歌词：** 支持全屏跟唱和来自 LRCLIB 的同步歌词（仅发送歌名、歌手和时长，可在设置中关闭）。
  - **菜谱：** 把网页拖进来、粘贴，或从 iPhone 拷贝，就能转成站在房间另一头也看得清的大字步骤；点步骤里的时间，眼睛旁边就会开启计时器。
  - **信息：** 支持在本机听写后用语音回复。发送前会先念给你听并等待确认，确认后通过 AppleScript 发送；读取信息需要「完全磁盘访问权限」，若未确认送达会直接提示而不会自动重发。
  - **FaceTime 与查找：** 在 FaceTime 中选人后由 Mac 的 FaceTime 拨出；「查找」会在大致地图上显示这台 Mac，其他设备和播放声音则交给 Mac 上的「查找」处理。
  - **家庭：** 显示温控与摄像头，需要配合公开下载包中暂未附带的 HomePlay Home 小帮手；未安装时会说明原因并打开 Mac 上的「家庭」。
  - **对讲：** 按住说话最长 30 秒，声音从 Mac 或控制中心选定的隔空播放音箱播出（不是 HomePod 对讲）。
  - **游戏与视频：** 可打开这台 Mac 上已安装的游戏；YouTube 仅播放声音，其余视频有画面也有声音。
- **多人切换、隔空投送与副屏：** 每位成员都有自己的主屏幕、外观、播放列表和提醒事项（可从头像切换，或对 ClioTalk 说「我是…」）。收到隔空投送时会自动弹出卡片，把照片、网页或菜谱发回 iPhone 时，若 CarPlay 占用连接则会改用信息发给你自己。在「设置 › iPhone 与 iPad」中打开开关后，还可以用闲置的 iPhone 或 iPad 扫码配对作为第二台 HomeView（走加密局域网，显示为网页，需要 Mac 保持唤醒且该设备不自动锁屏）。

第二页的 CarPlay、计时器、世界时钟、Safari 和通讯录等其余 App，详见 [beta 6 发布说明](https://github.com/surfine/HomePlay/releases/tag/v2.0.0-beta.6) 与[产品页面](https://homeplay.aaronlau.me/zh-hans/2.0/)。

## ClioTalk 先问你

从屏幕上沿中间往下滑、按住眼睛或按住 `F5` 即可说话。语音只在这台 Mac 本机转写，只有文字会发给模型：

1. **只听不存：** 声音只留在内存里，不会写成文件。
2. **先答后留：** 回答默认临时保留，点「留下」后才会保存。
3. **先念后发：** 以你的名义发送信息、提醒或日程前会先念给你听，你说「好」才会执行。

你可以在钥匙串中保存 Anthropic 或 DeepSeek 密钥，用 LM Studio 跑本机模型，或在 macOS 26+ 上使用 Apple 智能的设备端模型。每月消费上限默认从 5 美元起，到达上限即停止，不会继续扣费。

## 谁在 Mac 前面

人脸识别默认关闭，打开「跟着我」和「认出是谁」后才会启用。计算全部在 Mac 本机完成，只保存用于区分的通用面部特征数字，不存照片也不写日志（请勿将它当成门锁使用）。

最多可录入六人，第一位是这台 Mac 的主人。访客或认不出的脸只会看到默认主屏幕，信息、照片和日历只对主人开放。

## 为什么需要一块桌面屏幕

Mac 已经有通知和桌面小组件，但通知看一眼就消失，小组件又常被工作窗口挡住。HomePlay 留在你看得到的地方，不用切走就能处理完再回来：

| | 变化去了哪里 | 怎么回到工作 |
|---|---|---|
| 通知 | 一条横幅，然后消失 | 打开那个 App |
| 小组件 | 在桌面上，窗口后面 | 点进去找 |
| HomePlay | 一块一直看得到的屏幕 | 看一眼，处理，回来 |

2001 年微软研究院做的 Sideshow 也探索过这种边缘信息界面（[2001 年报告](https://www.microsoft.com/en-us/research/publication/sideshow-providing-peripheral-awareness-of-important-information/)、[CSCW 2002 论文](https://www.microsoft.com/en-us/research/publication/designing-and-deploying-an-information-awareness-interface-2/)）。HomePlay 把它搬到了桌面上的一块小屏幕里，也能把配对的 iPhone 或 iPad 当作另一块 SideShow。关于小组件如何从 Dashboard 回到桌面，可以看[小工具往事](https://homeplay.aaronlau.me/zh-hans/history/)。

## 隐私与权限

没有账号，也不上报任何使用数据。只有你主动开启对应功能时才会联网：1.0 的天气表盘将大致位置发给 Open-Meteo，ClioTalk 把转写文字发给你选择的模型，歌词查询把歌名、歌手和时长发给 LRCLIB（可关闭）。

| 权限 | 何时询问 | 如果拒绝 |
|---|---|---|
| 相机 | 打开「跟着我」或「房间光线」 | 桌宠继续运行 |
| 麦克风 | 开始 CarPlay 通话或 ClioTalk | CarPlay 的画面和触控仍可用 |
| 蓝牙 | 第一次配对 iPhone | USB 仍可用 |
| 局域网 | 接收 CarPlay 画面 | CarPlay 无法连接 |
| 大致位置 | 天气表盘第一次打开 | 显示上次的城市，或空白 |
| 日历 | 打开日历表盘 | 其他表盘仍可用 |
| 自动化 | 打开 Mac 正在播放 | 其他功能仍可用 |
| 完全磁盘访问权限 | 读取「信息」 | 无法读取「信息」 |

相机画面不保存也不上传；无线 CarPlay 所需的 Wi-Fi 名和密码由你在菜单中填一次，存在本机 `0600` 权限文件中，不读取系统钥匙串；ClioTalk 密钥则存在系统钥匙串里。

## 目前限制（2.0 beta）

最新进展见 [beta 10 发布说明](https://github.com/surfine/HomePlay/releases/tag/v2.0.0-beta.10)。目前需要注意：
- 原生 Liquid Glass、设备端语音和设备端模型需要 macOS 26 及以上。
- 云端 ClioTalk 需要你自己的 API 密钥。
- FaceTime 和「查找」由 Mac 上同名的 App 完成；配对的副屏 iPhone／iPad 显示的是网页，Mac 需要保持唤醒。
- 界面由 HomePlay 自己绘制，CarPlay 的画面来自你的 iPhone。

## 从源代码编译

`main` 分支对应 1.0（与 1.0.8 相同）；切到 [`beta`](https://github.com/surfine/HomePlay/tree/beta) 分支即可用同样步骤编译 2.0。

需要 macOS 14+、Swift 6 工具链，以及 `opus` 和 `speexdsp`（执行 `brew install opus speexdsp` 安装，或用 `HOMEPLAY_OPUS_LIB`、`HOMEPLAY_SPEEX_LIB` 指向自己的静态库）。公开源代码快照**不含** Apple 的 HomeView USDZ，请把 `apple-homeview.usdz` 放进 `Sources/homeplay-pet/Resources/`，否则机身无法加载（已签名的 Release 包已内置）。

```sh
swift build -c release
B=.build/release

$B/homeplay-receiver --source auto --ssid '<Wi-Fi 名>' --port 8788
$B/homeplay-pet --endpoint ws://127.0.0.1:8788

$B/session-tests && $B/iap2-offline-tests
```

从源代码使用 CarPlay 时，需通过 `--identity-dir <目录>` 或 `HOMEPLAY_IDENTITY_DIR` 自备 `identity.pk8` 和 `certificate.p7b`（来源与使用权限由你负责）。只用桌宠、`--source window` 或 `--source h264` 不需要身份，工具也不会打印或上传身份。

| 目标 | 编译出什么 |
|---|---|
| `homeplay-pet` | 3D 桌宠：RealityKit 加载 USDZ，显示接收器画面并回传触控 |
| `homeplay-receiver` | 接收器：`auto`（先 USB 后无线）、`wireless`、`usb`、`window`、`h264` |
| `homeplay-verify` | 测试客户端：连接接收器并解出一帧写成 PNG |
| `session-tests`、`iap2-offline-tests` | 会话控制与 iAP2 的离线测试 |

运行 `homeplay-pet` 时可通过 `--style`（`island`、`photos`、`modular`、`analog`、`flow`、`weather`、`calendar`、`growth`、`black`、`system6`）和 `--face`（`idle`、`happy`、`love`、`wink`、`thinking`、`annoyed`、`surprised`、`worried`、`sleepy`、`asleep`）指定表盘和表情。

### 相关文档

| 文档 | 内容 |
|---|---|
| [无线连接与配对](docs/wireless.md) | iAP2 握手、Wi-Fi 凭据与配对排错 |
| [性能与能耗](docs/performance.md) | 渲染循环、闲置行为与耗电测量 |
| [房间光线](docs/room-light.md) | 用相机做的可选光线估计 |
| [HomeView 研究](docs/homeview-study.md) | 真机比例与官方 USDZ 结构 |
| [CarPlay 实现笔记](docs/carplay-best-practices.md) | 接收器行为与边界情况 |

[`docs/evidence/`](docs/evidence/) 和 [`docs/design-drafts/`](docs/design-drafts/) 是早期研究资料，不是当前 App 的截图。

## 授权与反馈

采用 GPL-3.0-or-later 协议（见 [`LICENSE`](LICENSE)）。CarPlay 会话控制参考 MacPlay 和 LIVI 用 Swift 重新实现，致谢写在 [`NOTICE`](NOTICE)。

HomePlay 是个人项目，与 Apple Inc. 无关，未经 Apple 认证或背书。CarPlay 和 HomeView 是 Apple Inc. 的商标。

本仓库每次发布为一个快照提交。遇到问题请开 [issue](https://github.com/surfine/HomePlay/issues)，并附上 macOS 版本、HomePlay 版本和复现步骤。
