<p align="center">
  <img src="docs/logo.png" alt="IceTea, Man! icon" width="256">
</p>

<h1 align="center">IceTea, Man!</h1>

<p align="center"><b>English</b> · <a href="README.zh-CN.md">简体中文</a></p>

A small macOS menu bar app that keeps your Mac awake while it is on power, lid open or closed, with or without an
external display, and lets it sleep again once the battery drops below a floor you choose.

## Why this exists

One night a MacBook on power, lid closed, driving an external monitor through a KVM switch, fell asleep and stayed
asleep for 18 hours. Nothing could reach it remotely. Amphetamine 5.3.2 was running with its closed-display mode on.
The system logs told the story:

| Time | What happened |
| --- | --- |
| 22:22 | The KVM switched the monitor to another computer. With no display left, a closed lid now meant sleep (`AppleClamshellCausesSleep = Yes`) |
| 22:53 | The Mac went to sleep: `Clamshell Sleep` |
| 16:58 next day | Someone opened the lid and it woke up |

Amphetamine still reported `closed display mode enabled = true`. The kernel flag that actually blocks clamshell sleep,
`SleepDisabled`, was 0.

What that showed about Amphetamine:

- Its closed-display mode is a `sudo pmset -a disablesleep 1` run through a helper script and a sudoers entry. The app
  then trusts its own idea of the state: when the flag went back to 0 (we never found what reset it), it neither
  noticed nor set it again, and kept showing the mode as on.
- It works in sessions and triggers. What we wanted is a standing rule: on power never sleep, on battery stay awake
  only above a charge floor. That is not something it can express directly.
- Nothing recorded the failure. Piecing it together took `pmset -g log`, the IORegistry and Amphetamine's own
  AppleScript state.

The other tools we looked at either rely on power assertions (`caffeinate` and the apps built on it), which cannot stop
clamshell sleep at all, or flip `disablesleep` by hand with no rules attached.

So IceTea, Man! is built the other way round:

- A rule instead of a session: the power source, the battery floor and the lid decide, every time one of them changes.
- The kernel flag is the source of truth. It is checked on every power and lid event and every 10 seconds; if anything
  else flips it, it goes straight back and the change is logged as `[external]`.
- Every decision is written to a log, so the next surprise sleep explains itself (see [Logs](#logs)).

## The name

IceTea, Man! is a nod to Kobe Bryant. On the Chinese internet he is forever linked to iced red tea, thanks to a photo of
him holding a bottle at the 2008 Beijing Olympics, and to the "Man" that opened his 2016 farewell speech, the one that
ended with "What can I say? Mamba out." A Mac that refuses to sleep deserves some Mamba mentality.

## Rules

| Power | Battery | Lid closed | Result |
| --- | --- | --- | --- |
| Power adapter | any | any | Never sleeps |
| Battery | at or above the floor | any | Never sleeps (a short unplug changes nothing) |
| Battery | below the floor | open | Normal sleep rules apply again |
| Battery | below the floor | closed | Normal sleep, and IceTea, Man! asks the Mac to sleep right away |

The floor defaults to 60 % and is set with the slider in Settings (0 to 100 %, in steps of 5). Turning
**Keep Mac Awake** off hands sleep back to macOS completely.

<img src="docs/settings-en.png" alt="IceTea, Man! Settings window" width="480">

The menu bar iced tea bottle is full while IceTea, Man! keeps the Mac awake and empty while sleep is allowed. Its menu stays short:
the current state, the on/off switch and the battery floor. **Settings…** (⌘,) opens the window above with the floor
slider, the helper controls, Launch at Login, the log and a live view of power, battery, lid and the system sleep
flag. The interface
follows the system language: English and Simplified Chinese.

The last row matters: re-enabling sleep while the lid is already shut does not make a Mac sleep on its own, so a naive
tool keeps it running in your bag until the battery is flat.

> With the floor above your current charge, a closed Mac in a bag stays awake and warm. Pick a floor you are
> comfortable with, or switch IceTea, Man! off before you pack up.

## How it works

The only switch that overrides clamshell sleep is the kernel's `SleepDisabled` flag, set with
`pmset -a disablesleep 1`. Power assertions (`caffeinate`, IOPMAssertions) only stop idle sleep. Changing the flag
needs root, so IceTea, Man! is split in two:

- **IceTea, Man!.app**: the menu bar UI, written in AppKit. It never runs as root.
- **IceTeaManHelper**: a launchd daemon inside the app bundle, registered with
  [`SMAppService.daemon`](https://developer.apple.com/documentation/servicemanagement/smappservice). It owns the
  rules and reacts at once to plugging in, unplugging, battery level changes and the lid opening or closing. A
  10-second check backs that up and re-asserts the flag if anything else (another keep-awake app, a stray `pmset`)
  flips it.

### Privileges

- No password prompt, no `sudo`, no sudoers file, nothing copied into `/Library`. You approve the helper once in
  **System Settings → General → Login Items & Extensions**, the standard macOS flow for background items.
- The app talks to the helper over a privileged XPC mach service. Each side checks the other's code signature with
  `NSXPCConnection.setCodeSigningRequirement`: when built with a signing team, the peer must carry the same team ID;
  ad-hoc builds can only pin the bundle identifier.
- The helper does two privileged things only: `pmset -a disablesleep 0|1` and `pmset sleepnow`. Settings live in
  `/Library/Application Support/IceTeaMan/settings.json`, owned by root and written only by the helper.
- Uninstalling the helper (menu or CLI) unregisters it; on its way out the helper restores normal sleep.

### Logs

The helper keeps a detailed log so an unexpected sleep can be traced afterwards. Files are daily,
`/Library/Logs/IceTeaMan/helper-YYYY-MM-DD.log`, and files older than three days are deleted automatically. The same
lines go to the unified log (subsystem `dev.seiry.iceteaman`). **Open Log** in Settings opens today's file.

| Tag | What it records |
| --- | --- |
| `[power]` | The system about to sleep (with the sleep reason) and waking (with the wake reason), plus the full state at that moment |
| `[external]` | `SleepDisabled` changed by something other than IceTea, Man!, before IceTea, Man! puts it back |
| `[observe]` | Any change in power source, battery, charging, lid, whether closing the lid would sleep (no external display), `SleepDisabled` or thermal state, naming what changed and why it was checked |
| `[decision]` / `[apply]` | Rule outcome, each `pmset` call and the value read back afterwards, sleep requests |
| `[heartbeat]` | A full snapshot every five minutes; a gap of hours means the Mac was asleep |
| `[settings]` / `[client]` / `[error]` | Setting changes with the old and new value, app connections, failures |

A typical incident reads like this: `[observe] ... lid=closed clamshellCausesSleep=yes SleepDisabled=0`, then
`[power] SYSTEM WILL SLEEP (last sleep reason: Clamshell Sleep)`.

## Install

### Download

Grab the latest `IceTeaMan-<version>.zip` from [Releases](https://github.com/seiry/iceteaman/releases), unzip it and
move **IceTea, Man!.app** to `/Applications`. Versions are the build time in Beijing time, `YYYY.MMDD.HHmm`
(`2026.1214.1930` was built on 14 December 2026 at 19:30).

The app is not notarized, so macOS blocks the first launch. Open **System Settings → Privacy & Security** and choose
**Open Anyway**, or clear the quarantine flag:

```sh
xattr -dr com.apple.quarantine '/Applications/IceTea, Man!.app'
```

On first launch the Settings window opens: choose **Install Helper…** and approve IceTea, Man! in System Settings. If a
menu bar manager (Bartender, Ice, Dimble) hides new items, move the bottle into the visible area.

### Build from source

Requires macOS 13 or later and Xcode (or the Swift toolchain). Builds a universal binary.

```sh
make install          # build, copy to /Applications, launch
```

`make app` only builds `build/IceTea, Man!.app`. It signs with the first Apple Development or Developer ID identity in your
keychain; a free Personal Team works (Xcode creates the certificate the first time it signs anything for that team).
Override with `SIGN_IDENTITY="…"`.

Sign with a team. launchd ties the helper to the signature it saw at registration: with a team ID that is the team and
the helper's identifier, so rebuilt helpers keep running; an ad-hoc helper is tied to its exact cdhash, and every
rebuild of it fails with exit 78 until you uninstall the helper, install it again and approve it again.

## Command line

The app binary doubles as a CLI, handy over SSH or a remote session where the menu bar is out of reach:

```sh
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' status
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' threshold 40
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' disable
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' install-helper
'/Applications/IceTea, Man!.app/Contents/MacOS/IceTeaMan' uninstall-helper
```

## Uninstall

Choose **Uninstall Helper** in Settings (or run `IceTeaMan uninstall-helper`), quit IceTea, Man!, and delete it from
`/Applications`. If anything is left in an odd state, `sudo pmset -a disablesleep 0` restores normal sleep.

## Development

```sh
swift test            # policy, settings and localization tests
make app              # assemble and sign build/IceTea, Man!.app
```

### Releases

`.github/workflows/release.yml` runs on demand (`gh workflow run release.yml`, or **Run workflow** in the Actions tab).
It tests, builds the universal app, stamps it with the current `YYYY.MMDD.HHmm`, zips it and publishes a GitHub
release tagged `v<version>`.

Without signing secrets the release is ad-hoc signed, which means every update needs the helper uninstalled, installed
and approved again (see above). To sign with your team, add two repository secrets: `SIGNING_P12`, the base64 of an
exported Apple Development (or Developer ID) identity, and `SIGNING_P12_PASSWORD`, its export password.

The icon sources (SVG) live in `design/icon`; `Resources/` holds the exported app icons and menu bar icons.

Strings live in `Resources/<language>.lproj/Localizable.strings`. The tests fail when a language is missing a key, a
placeholder differs from English, or the app uses a key that no table defines.

## License

MIT
