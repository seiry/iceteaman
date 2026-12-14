<p align="center">
  <img src="docs/logo.png" alt="IceTea, Man! 图标" width="256">
</p>

<h1 align="center">IceTea, Man!</h1>

<p align="center"><b>简体中文</b> · <a href="README.en.md">English</a></p>

macOS 状态栏防睡工具：插电时不管开盖合盖、接没接外接显示器都保持唤醒；拔电后电量降到设定下限以下，再恢复正常睡眠。

## 规则

| 电源 | 电量 | 合盖 | 结果 |
| --- | --- | --- | --- |
| 电源适配器 | 任意 | 任意 | 永不睡眠 |
| 电池 | 不低于下限 | 任意 | 永不睡眠（临时拔一下电不受影响） |
| 电池 | 低于下限 | 打开 | 恢复系统正常的睡眠规则 |
| 电池 | 低于下限 | 合上 | 恢复正常睡眠，并由 IceTea, Man! 立即让 Mac 睡眠 |

下限默认 60%，在设置窗口用滑杆调（0 到 100%，每格 5%）。关掉「保持 Mac 唤醒」就把睡眠交还给 macOS。

合盖状态下如果只重新允许睡眠，Mac 不会自己睡下去，放包里会一直跑到没电，所以最后一行会主动触发睡眠。

> 如果下限高于当前电量，合盖放进包里的 Mac 会一直醒着发热。选个放心的下限，或者装包前先关掉 IceTea, Man!。

<img src="docs/settings-zh-Hans.png" alt="IceTea, Man! 设置窗口" width="480">

状态栏里的冰红茶瓶在保持唤醒时满着，允许睡眠时是空的。菜单里只有当前状态、总开关和电量保底。「设置…」（⌘,）打开上图窗口，包含下限滑杆、辅助程序管理、登录时启动、日志，以及电源、电量、屏幕盖和系统睡眠开关的实时状态。界面语言跟随系统，支持英文和简体中文。

## 工作原理

拦住合盖睡眠只能靠内核的 `SleepDisabled` 开关（`pmset -a disablesleep 1`），电源断言（`caffeinate`、IOPMAssertion）只能阻止闲置睡眠。改这个开关需要 root 权限，所以程序分成两部分：

- IceTea, Man!.app：AppKit 写的状态栏界面，不以 root 运行。
- IceTeaManHelper：打在 App 包里的 launchd 守护进程，通过 [`SMAppService.daemon`](https://developer.apple.com/documentation/servicemanagement/smappservice) 注册。规则都在这里执行：插拔电、电量变化、开合盖立即触发，外加每 10 秒查一次，别的程序（其他防睡工具或手动 `pmset`）改了开关就设回来。

### 权限

- 不弹密码框，不用 `sudo`，不写 sudoers，也不往 `/Library` 拷程序，只需在「系统设置 → 通用 → 登录项与扩展」批准一次。
- App 和辅助程序通过特权 XPC mach service 通信，双方用 `NSXPCConnection.setCodeSigningRequirement` 校验代码签名：开发者证书签名校验相同 Team ID，ad-hoc 签名只校验 bundle identifier。
- 辅助程序只执行两项特权操作：`pmset -a disablesleep 0|1` 和 `pmset sleepnow`。设置存在 `/Library/Application Support/IceTeaMan/settings.json`，属主 root，只有辅助程序会写。
- 在设置窗口或命令行卸载辅助程序会注销它，退出前恢复正常睡眠。

### 日志

辅助程序按天把日志写到 `/Library/Logs/IceTeaMan/helper-年-月-日.log`，超过三天自动删除，同时写入系统统一日志（subsystem `dev.seiry.iceteaman`）。设置窗口里的「打开日志」打开当天文件。

| 标签 | 记录内容 |
| --- | --- |
| `[power]` | 系统即将睡眠（附睡眠原因）和唤醒（附唤醒原因），以及那一刻的完整状态 |
| `[external]` | `SleepDisabled` 被 IceTea, Man! 以外的程序改动，随后 IceTea, Man! 会改回来 |
| `[observe]` | 电源、电量、充电、屏幕盖、合盖是否会导致睡眠（即有没有外接显示器）、`SleepDisabled`、散热状态，任何一项变化都会记录，并注明变了什么、因何检查 |
| `[decision]` / `[apply]` | 规则判断结果、每次 `pmset` 调用和之后读回的值、主动请求睡眠 |
| `[heartbeat]` | 每五分钟一次完整快照；中间断了几个小时，说明那段时间 Mac 在睡眠 |
| `[settings]` / `[client]` / `[error]` | 设置的新旧值、App 的连接、各种错误 |

意外睡眠在日志里通常是先出现 `[observe] ... lid=closed clamshellCausesSleep=yes SleepDisabled=0`，紧接着 `[power] SYSTEM WILL SLEEP (last sleep reason: Clamshell Sleep)`。

## 安装

### 下载

从 [Releases](https://github.com/seiry/iceteaman/releases) 下载 `IceTeaMan-<版本号>.zip`，解压后把 IceTea, Man!.app 拖进 `/Applications`。版本号是北京时间的构建时间，格式 `YYYY.MMDD.HHmm`（`2026.1214.1930` 表示 2026 年 12 月 14 日 19:30 构建）。

App 未公证，首次打开会被 macOS 拦下。去「系统设置 → 隐私与安全性」点「仍要打开」，或者清掉隔离标记：

```sh
xattr -dr com.apple.quarantine '/Applications/IceTea, Man!.app'
```

首次启动会自动打开设置窗口，点「安装辅助程序…」，再去系统设置里批准 IceTea, Man!。如果装了菜单栏管理工具（Bartender、Ice、Dimble），图标可能被收进隐藏区，把茶瓶拖到常显区就行。

### 从源码构建

需要 macOS 13 或更高版本和 Xcode（或 Swift 工具链），构建产物是通用二进制。

```sh
make install          # 构建、复制到 /Applications 并启动
```

`make app` 只生成 `build/IceTea, Man!.app`，自动取钥匙串里第一个 Apple Development 或 Developer ID 证书签名，免费的 Personal Team 就够（Xcode 首次为该 team 签名会自动创建证书）。也可以用 `SIGN_IDENTITY="…"` 指定。

要用带 team 的证书签名。launchd 按注册时的签名约束辅助程序：有 Team ID 时只绑 team 和辅助程序的 identifier，重新构建后还能跑；ad-hoc 签名绑死精确的 cdhash，每次重新构建都会以 exit 78 启动失败，必须卸载、重装并重新批准。

## 命令行

App 里的可执行文件可以直接当命令行工具用，适合 SSH 或远程桌面看不到状态栏的场景：

```sh
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' status
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' threshold 40
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' disable
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' install-helper
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' uninstall-helper
```

## 卸载

在设置窗口点「卸载辅助程序」（或执行 `IceTeaMan uninstall-helper`），退出 IceTea, Man!，再从 `/Applications` 删除。如果睡眠状态不对，执行 `sudo pmset -a disablesleep 0` 恢复。

## 开发

```sh
swift test            # 规则、设置和多语言测试
make app              # 组装并签名 build/IceTea, Man!.app
```

### 发布

`.github/workflows/release.yml` 需要手动触发（`gh workflow run release.yml`，或在 Actions 页点 Run workflow），会跑测试、构建通用二进制、按当前时间打 `YYYY.MMDD.HHmm` 版本号、打包 zip，并发布 `v<版本号>` 标签的 GitHub Release。

未配置签名 secret 时产出 ad-hoc 签名包，每次更新都要卸载、重装辅助程序并重新批准（见上文）。要用自己的 team 签名，在仓库添加两个 secret：`SIGNING_P12`（导出的 Apple Development 或 Developer ID 身份的 base64）和 `SIGNING_P12_PASSWORD`（导出密码）。

图标的 SVG 源文件在 `design/icon`，导出好的 App 图标和菜单栏图标在 `Resources/`。

界面文案在 `Resources/<语言>.lproj/Localizable.strings`。缺 key、占位符与英文不一致，或 App 用了未定义的 key，测试都会失败。

## 许可证

MIT

## 为什么做这个项目

一台插电、合盖、通过 KVM 切换器接外接显示器的 MacBook 某晚睡了 18 个小时，远程连不上。当时安非他命（Amphetamine 5.3.2）正开着合盖模式。系统日志里的经过如下：

| 时间 | 发生了什么 |
| --- | --- |
| 22:22 | KVM 把显示器切到了另一台电脑。没有显示器之后，合着的盖子就意味着睡眠（`AppleClamshellCausesSleep = Yes`） |
| 22:53 | Mac 睡着了：`Clamshell Sleep` |
| 第二天 16:58 | 有人打开屏幕盖，它才醒过来 |

安非他命仍然报告 `closed display mode enabled = true`，但内核的 `SleepDisabled` 其实是 0。它的问题在于：

- 它的合盖模式靠辅助脚本和 sudoers 规则跑一次 `sudo pmset -a disablesleep 1`，之后只信自己记的状态。开关不知被什么改回 0 后，它既没察觉也没设回来，界面还显示开着。
- 模型是会话和触发器，表达不了「插电永不睡眠，用电池时电量高于下限才保持唤醒」这种常驻规则。
- 没有日志，查原因得自己翻 `pmset -g log`、IORegistry 和安非他命的 AppleScript 状态。

看过其他工具，要么靠电源断言（`caffeinate` 及基于它的工具），拦不住合盖睡眠；要么只能手动切 `disablesleep`，没有规则。

IceTea, Man! 改用基于电源、电量下限和屏幕盖的常驻规则代替会话，以内核开关的实际值为准（事件触发外加每 10 秒检查，被外部改掉就设回来并记 `[external]`），并把每次判断写进[日志](#日志)。
