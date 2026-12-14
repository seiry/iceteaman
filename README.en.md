<p align="center">
  <img src="docs/logo.png" alt="IceTea, Man! icon" width="256">
</p>

<h1 align="center">IceTea, Man!</h1>

<p align="center"><b>English</b> · <a href="README.md">简体中文</a></p>

A small macOS menu bar app that keeps your Mac awake on power, lid open or closed, with or without an external
display. On battery, it allows sleep once the charge drops below a floor you set.

## Rules

| Power | Battery | Lid closed | Result |
| --- | --- | --- | --- |
| Power adapter | any | any | Never sleeps |
| Battery | at or above the floor | any | Never sleeps (a short unplug changes nothing) |
| Battery | below the floor | open | Normal sleep rules apply again |
| Battery | below the floor | closed | Normal sleep, and IceTea, Man! asks the Mac to sleep right away |

The floor defaults to 60 %. The slider in Settings goes from 0 to 100 % in steps of 5. Turn off
**Keep Mac Awake** to leave sleep entirely to macOS.

<img src="docs/settings-en.png" alt="IceTea, Man! Settings window" width="480">

The iced tea bottle in the menu bar is full while IceTea, Man! keeps the Mac awake and empty when sleep is allowed.
The menu shows the current state, the on/off switch and the battery floor.

**Settings…** (⌘,) opens the window above. It has the floor slider, helper controls, Launch at Login and the log.
It also shows the current power source, battery level, lid state and system sleep flag. The interface follows the
system language and supports English and Simplified Chinese.

Re-enabling sleep with the lid already closed doesn't put a Mac to sleep. Without an explicit sleep request, it can
keep running in your bag until the battery is flat.

> With the floor above your current charge, a closed Mac in a bag stays awake and warm. Pick a floor you're
> comfortable with, or switch IceTea, Man! off before you pack up.

## How it works

Only the kernel's `SleepDisabled` flag overrides clamshell sleep. `pmset -a disablesleep 1` sets it.
Power assertions (`caffeinate`, IOPMAssertions) only prevent idle sleep. Changing the flag requires root,
so IceTea, Man! has two parts.

- IceTea, Man!.app is the menu bar UI, written in AppKit. It never runs as root.
- IceTeaManHelper is a launchd daemon in the app bundle, registered with
  [`SMAppService.daemon`](https://developer.apple.com/documentation/servicemanagement/smappservice). It applies the
  rules as soon as you plug in or unplug, the battery level changes, or the lid opens or closes. It also checks
  the flag every 10 seconds and restores it if something else changes it (another keep-awake app, a stray `pmset`).

### Privileges

- Approve the helper once in **System Settings → General → Login Items & Extensions**, as with other macOS
  background items. There's no password prompt, `sudo` or sudoers file. Nothing gets copied into `/Library`.
- The app talks to the helper over a privileged XPC mach service. Each checks the other's code signature with
  `NSXPCConnection.setCodeSigningRequirement`. Builds signed with a team require the same team ID on both sides.
  Ad-hoc builds can only pin the bundle identifier.
- The helper's only privileged commands are `pmset -a disablesleep 0|1` and `pmset sleepnow`. Only the helper
  writes to `/Library/Application Support/IceTeaMan/settings.json`, which is owned by root.
- Uninstalling the helper from the menu or CLI unregisters it. The helper restores normal sleep before it exits.

### Logs

To trace an unexpected sleep, check the helper's daily log at `/Library/Logs/IceTeaMan/helper-YYYY-MM-DD.log`.
**Open Log** in Settings opens today's file. The helper automatically deletes files older than three days and
writes the same lines to the unified log (subsystem `dev.seiry.iceteaman`).

| Tag | What it records |
| --- | --- |
| `[power]` | When the system is about to sleep or wakes up, the sleep or wake reason and the full state at the time |
| `[external]` | A change to `SleepDisabled` by something else, before IceTea, Man! restores it |
| `[observe]` | Changes in power source, battery, charging, lid, whether closing the lid would cause sleep (no external display), `SleepDisabled` or thermal state, with what changed and why the check ran |
| `[decision]` / `[apply]` | Rule outcome, each `pmset` call and the value read back afterwards, sleep requests |
| `[heartbeat]` | A full snapshot every five minutes. A gap of hours means the Mac was asleep |
| `[settings]` / `[client]` / `[error]` | Setting changes with the old and new value, app connections, failures |

A typical clamshell sleep shows up as `[observe] ... lid=closed clamshellCausesSleep=yes SleepDisabled=0`, then
`[power] SYSTEM WILL SLEEP (last sleep reason: Clamshell Sleep)`.

## Install

### Download

Download the latest `IceTeaMan-<version>.zip` from [Releases](https://github.com/seiry/iceteaman/releases), unzip it
and move **IceTea, Man!.app** to `/Applications`. The version is the build time in Beijing time, `YYYY.MMDD.HHmm`
(`2026.1214.1930` was built on 14 December 2026 at 19:30).

The app isn't notarized, so macOS blocks the first launch. Choose **Open Anyway** in
**System Settings → Privacy & Security** or clear the quarantine flag with this command.

```sh
xattr -dr com.apple.quarantine '/Applications/IceTea, Man!.app'
```

Settings opens on first launch. Choose **Install Helper…** and approve IceTea, Man! in System Settings. If your
menu bar manager (Bartender, Ice, Dimble) hides new items, move the bottle into the visible area.

### Build from source

Requires macOS 13 or later and Xcode (or the Swift toolchain). Builds a universal binary.

```sh
make install          # build, copy to /Applications, launch
```

`make app` only builds `build/IceTea, Man!.app`. It signs with the first Apple Development or Developer ID identity
in your keychain. A free Personal Team works. Xcode creates the certificate the first time it signs anything for
that team. Override the identity with `SIGN_IDENTITY="…"`.

Sign with a team. launchd checks the helper against the signature it saw at registration. With a team ID, it checks
the team and the helper's identifier, so the helper still runs after a rebuild. For an ad-hoc helper, launchd checks
the exact cdhash. Every rebuild fails with exit 78 until you uninstall the helper, reinstall it and approve it again.

## Command line

The app binary also works as a CLI over SSH or in a remote session where you can't reach the menu bar.

```sh
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' status
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' threshold 40
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' disable
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' install-helper
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' uninstall-helper
```

## Uninstall

Choose **Uninstall Helper** in Settings (or run `IceTeaMan uninstall-helper`), quit IceTea, Man! and delete it from
`/Applications`. If sleep settings are still wrong, `sudo pmset -a disablesleep 0` restores normal sleep.

## Development

```sh
swift test            # policy, settings and localization tests
make app              # assemble and sign build/IceTea, Man!.app
```

### Releases

Run `.github/workflows/release.yml` on demand with `gh workflow run release.yml` or **Run workflow** in the Actions
tab. It runs the tests, builds the universal app, stamps it with the current `YYYY.MMDD.HHmm`, zips it and publishes
a GitHub release tagged `v<version>`.

Without signing secrets, releases use ad-hoc signing. After every update you'll need to uninstall the helper,
reinstall it and approve it again. To sign with your team, add two repository secrets. Set `SIGNING_P12` to the
base64 of an exported Apple Development (or Developer ID) identity and `SIGNING_P12_PASSWORD` to its export password.

The SVG icon sources are in `design/icon`. The exported app and menu bar icons are in `Resources/`.

Strings are in `Resources/<language>.lproj/Localizable.strings`. The tests fail if a language is missing a key,
a placeholder differs from English, or the app uses a key that no table defines.

## License

MIT

## Why this exists

One night a MacBook fell asleep for 18 hours. It was plugged in, lid closed, with an external monitor connected
through a KVM switch. Nothing could reach it remotely. Amphetamine 5.3.2 was running with closed-display mode on.

The system logs showed what happened.

| Time | What happened |
| --- | --- |
| 22:22 | The KVM switched the monitor to another computer. With no display left, a closed lid now meant sleep (`AppleClamshellCausesSleep = Yes`) |
| 22:53 | The Mac went to sleep: `Clamshell Sleep` |
| 16:58 next day | Someone opened the lid and it woke up |

Amphetamine still reported `closed display mode enabled = true`. The kernel flag that blocks clamshell sleep,
`SleepDisabled`, was 0.

Amphetamine's closed-display mode runs `sudo pmset -a disablesleep 1` through a helper script and a sudoers entry.
After that it relies on its own record of the state. We never found what reset the flag to 0. Amphetamine didn't
notice the change or set the flag again. It kept showing the mode as on.

Nothing logged the failure. We had to piece it together from `pmset -g log`, the IORegistry and Amphetamine's own
AppleScript state.

Amphetamine uses sessions and triggers. We wanted a standing rule it couldn't express directly: keep the Mac awake
on power and, on battery, only above a charge floor.

The other tools we looked at either use power assertions (`caffeinate` and the apps built on it), which can't
prevent clamshell sleep, or let you toggle `disablesleep` manually without any rules.

IceTea, Man! applies the rule whenever the power source, battery level or lid state changes. It reads the kernel
flag on every power and lid event and every 10 seconds. If something else changes the flag, the helper restores
it immediately and logs the change as `[external]`. It also logs every decision (see [Logs](#logs)).
