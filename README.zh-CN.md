# IceTea, Man!

[English](README.md) · **简体中文**

一个 macOS 状态栏小工具：插着电时让 Mac 一直保持唤醒，开盖合盖、有没有外接显示器都一样；拔电后电量掉到你设定的下限以下，再让它恢复正常睡眠。

写它是因为常见的防睡工具都有短板：基于 `caffeinate` 的工具根本拦不住合盖睡眠；另一些工具的合盖模式在 Apple 芯片上会在会话中途悄悄失效，合着盖的 Mac 就睡过去了。

## 规则

| 电源 | 电量 | 合盖 | 结果 |
| --- | --- | --- | --- |
| 电源适配器 | 任意 | 任意 | 永不睡眠 |
| 电池 | 不低于下限 | 任意 | 永不睡眠（临时拔一下电不受影响） |
| 电池 | 低于下限 | 打开 | 恢复系统正常的睡眠规则 |
| 电池 | 低于下限 | 合上 | 恢复正常睡眠，并由 IceTea, Man! 立即让 Mac 睡眠 |

下限默认 60%，在设置窗口里用滑杆调整（0 到 100%，每格 5%）。关掉「保持 Mac 唤醒」后，睡眠完全交还给 macOS。

最后一行很关键：合着盖时只是重新允许睡眠，Mac 并不会自己睡下去。考虑不周的工具会让它在包里一直跑到没电。

> 如果下限高于当前电量，合着盖放进包里的 Mac 会一直醒着、发热。请选一个你放心的下限，或者装包前先关掉 IceTea, Man!。

<img src="docs/settings-zh-Hans.png" alt="IceTea, Man! 设置窗口" width="480">

状态栏的冰红茶瓶在保持唤醒时装满茶，允许睡眠时是空瓶。菜单保持精简：当前状态、总开关和电量保底。「设置…」（⌘,）打开上面这个窗口，里面有下限滑杆、辅助程序的管理、登录时启动、日志，以及电源、电量、屏幕盖和系统睡眠开关的实时状态。界面语言跟随系统，支持英文和简体中文。

## 工作原理

能拦住合盖睡眠的只有内核的 `SleepDisabled` 开关，用 `pmset -a disablesleep 1` 设置。电源断言（`caffeinate`、IOPMAssertion）只能阻止闲置睡眠。修改这个开关需要 root 权限，所以 IceTea, Man! 分成两部分：

- **IceTea, Man!.app**：状态栏界面，用 AppKit 编写，从不以 root 运行。
- **IceTeaManHelper**：放在 App 包里的 launchd 守护进程，通过 [`SMAppService.daemon`](https://developer.apple.com/documentation/servicemanagement/smappservice) 注册。规则由它执行：插电、拔电、电量变化、开盖合盖都会立即触发；另有每 10 秒一次的兜底检查，如果别的程序（其他防睡工具、手动执行的 `pmset`）改动了开关，它会重新设回来。

### 权限

- 不弹密码框，不用 `sudo`，不写 sudoers 文件，也不往 `/Library` 拷贝程序。只需在「系统设置 → 通用 → 登录项与扩展」中批准一次，这是 macOS 管理后台项目的标准流程。
- App 和辅助程序之间通过特权 XPC mach service 通信，双方都用 `NSXPCConnection.setCodeSigningRequirement` 校验对方的代码签名：用开发者证书签名时，对方必须带有相同的 Team ID；ad-hoc 签名的构建只能校验 bundle identifier。
- 辅助程序只做两件需要特权的事：`pmset -a disablesleep 0|1` 和 `pmset sleepnow`。设置保存在 `/Library/Application Support/IceTeaMan/settings.json`，属主是 root，只有辅助程序会写它。
- 卸载辅助程序（在设置窗口或命令行里）会注销它，辅助程序退出前会恢复正常睡眠。

### 日志

辅助程序会记详细日志，Mac 意外睡着后可以照着日志还原经过。日志按天分文件，路径是 `/Library/Logs/IceTeaMan/helper-年-月-日.log`，超过三天的自动删除；同样的内容也写入系统统一日志（subsystem `dev.seiry.iceteaman`）。设置窗口里的「打开日志」会打开当天的文件。

| 标签 | 记录内容 |
| --- | --- |
| `[power]` | 系统即将睡眠（附睡眠原因）和唤醒（附唤醒原因），以及那一刻的完整状态 |
| `[external]` | `SleepDisabled` 被 IceTea, Man! 以外的程序改动，随后 IceTea, Man! 会改回来 |
| `[observe]` | 电源、电量、充电、屏幕盖、合盖是否会导致睡眠（即有没有外接显示器）、`SleepDisabled`、散热状态，任何一项变化都会记录，并注明变了什么、因何检查 |
| `[decision]` / `[apply]` | 规则判断结果、每次 `pmset` 调用和之后读回的值、主动请求睡眠 |
| `[heartbeat]` | 每五分钟一次完整快照；中间断了几个小时，说明那段时间 Mac 在睡眠 |
| `[settings]` / `[client]` / `[error]` | 设置的新旧值、App 的连接、各种错误 |

一次典型的意外睡眠在日志里是这样的：先是 `[observe] ... lid=closed clamshellCausesSleep=yes SleepDisabled=0`，接着是 `[power] SYSTEM WILL SLEEP (last sleep reason: Clamshell Sleep)`。

## 安装

需要 macOS 13 或更高版本，以及 Xcode（或 Swift 工具链）。构建出来的是通用二进制。

```sh
make install          # 构建、拷贝到 /Applications 并启动
```

首次启动会打开设置窗口：点「安装辅助程序…」，然后在系统设置里批准 IceTea, Man!。如果你用了菜单栏管理工具（Bartender、Ice、Dimble），新图标可能被收进隐藏区，把茶瓶拖到常显区即可。

`make app` 只构建 `build/IceTea, Man!.app`，自动使用钥匙串里第一个 Apple Development 或 Developer ID 证书签名。免费的 Personal Team 就够用（Xcode 第一次为这个 team 签名时会自动创建证书）。可以用 `SIGN_IDENTITY="…"` 指定。

请用带 team 的证书签名。launchd 会按注册时看到的签名约束辅助程序：有 Team ID 时约束的是 team 和辅助程序的 identifier，重新构建的辅助程序照样能跑；ad-hoc 签名则约束精确的 cdhash，每次重新构建都会以 exit 78 启动失败，必须卸载辅助程序、重新安装并再次批准。

## 命令行

App 的可执行文件同时也是命令行工具，通过 SSH 或远程桌面操作、看不到状态栏时很方便：

```sh
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' status
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' threshold 40
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' disable
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' install-helper
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' uninstall-helper
```

## 卸载

在设置窗口里点「卸载辅助程序」（或执行 `IceTeaMan uninstall-helper`），退出 IceTea, Man!，再把它从 `/Applications` 删除。如果状态不对劲，`sudo pmset -a disablesleep 0` 可以恢复正常睡眠。

## 开发

```sh
swift test            # 规则、设置和多语言测试
make app              # 组装并签名 build/IceTea, Man!.app
```

图标的 SVG 源文件在 `design/icon`，`Resources/` 里是导出好的 App 图标和菜单栏图标。

界面文案在 `Resources/<语言>.lproj/Localizable.strings`。如果某个语言缺了 key、占位符和英文不一致，或者 App 用了未定义的 key，测试都会失败。

## 许可证

MIT
