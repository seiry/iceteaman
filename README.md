# Doppio

**English** · [简体中文](README.zh-CN.md)

A small macOS menu bar app that keeps your Mac awake while it is on power, lid open or closed, with or without an
external display, and lets it sleep again once the battery drops below a floor you choose.

It exists because the usual keep-awake tools either cannot stop clamshell sleep at all (`caffeinate` and the apps built
on it) or lose their closed-display mode mid-session on Apple silicon and let the Mac fall asleep with the lid shut.

## Rules

| Power | Battery | Lid closed | Result |
| --- | --- | --- | --- |
| Power adapter | any | any | Never sleeps |
| Battery | at or above the floor | any | Never sleeps (a short unplug changes nothing) |
| Battery | below the floor | open | Normal sleep rules apply again |
| Battery | below the floor | closed | Normal sleep, and Doppio asks the Mac to sleep right away |

The floor defaults to 60 % and is set with the slider in Settings (0 to 100 %, in steps of 5). Turning
**Keep Mac Awake** off hands sleep back to macOS completely.

<img src="docs/settings-en.png" alt="Doppio Settings window" width="480">

The menu bar iced tea bottle is full while Doppio keeps the Mac awake and empty while sleep is allowed. Its menu stays short:
the current state, the on/off switch and the battery floor. **Settings…** (⌘,) opens the window above with the floor
slider, the helper controls, Launch at Login, the log and a live view of power, battery, lid and the system sleep
flag. The interface
follows the system language: English and Simplified Chinese.

The last row matters: re-enabling sleep while the lid is already shut does not make a Mac sleep on its own, so a naive
tool keeps it running in your bag until the battery is flat.

> With the floor above your current charge, a closed Mac in a bag stays awake and warm. Pick a floor you are
> comfortable with, or switch Doppio off before you pack up.

## How it works

The only switch that overrides clamshell sleep is the kernel's `SleepDisabled` flag, set with
`pmset -a disablesleep 1`. Power assertions (`caffeinate`, IOPMAssertions) only stop idle sleep. Changing the flag
needs root, so Doppio is split in two:

- **Doppio.app**: the menu bar UI, written in AppKit. It never runs as root.
- **DoppioHelper**: a launchd daemon inside the app bundle, registered with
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
  `/Library/Application Support/Doppio/settings.json`, owned by root and written only by the helper.
- Uninstalling the helper (menu or CLI) unregisters it; on its way out the helper restores normal sleep.

### Logs

The helper keeps a detailed log so an unexpected sleep can be traced afterwards. Files are daily,
`/Library/Logs/Doppio/helper-YYYY-MM-DD.log`, and files older than three days are deleted automatically. The same
lines go to the unified log (subsystem `dev.seiry.doppio`). **Open Log** in Settings opens today's file.

| Tag | What it records |
| --- | --- |
| `[power]` | The system about to sleep (with the sleep reason) and waking (with the wake reason), plus the full state at that moment |
| `[external]` | `SleepDisabled` changed by something other than Doppio, before Doppio puts it back |
| `[observe]` | Any change in power source, battery, charging, lid, whether closing the lid would sleep (no external display), `SleepDisabled` or thermal state, naming what changed and why it was checked |
| `[decision]` / `[apply]` | Rule outcome, each `pmset` call and the value read back afterwards, sleep requests |
| `[heartbeat]` | A full snapshot every five minutes; a gap of hours means the Mac was asleep |
| `[settings]` / `[client]` / `[error]` | Setting changes with the old and new value, app connections, failures |

A typical incident reads like this: `[observe] ... lid=closed clamshellCausesSleep=yes SleepDisabled=0`, then
`[power] SYSTEM WILL SLEEP (last sleep reason: Clamshell Sleep)`.

## Install

Requires macOS 13 or later and Xcode (or the Swift toolchain). Builds a universal binary.

```sh
make install          # build, copy to /Applications, launch
```

On first launch the Settings window opens: choose **Install Helper…** and approve Doppio in System Settings. If a
menu bar manager (Bartender, Ice, Dimble) hides new items, move the bottle into the visible area.

`make app` only builds `build/Doppio.app`. It signs with the first Apple Development or Developer ID identity in your
keychain; a free Personal Team works (Xcode creates the certificate the first time it signs anything for that team).
Override with `SIGN_IDENTITY="…"`.

Sign with a team. launchd ties the helper to the signature it saw at registration: with a team ID that is the team and
the helper's identifier, so rebuilt helpers keep running; an ad-hoc helper is tied to its exact cdhash, and every
rebuild of it fails with exit 78 until you uninstall the helper, install it again and approve it again.

## Command line

The app binary doubles as a CLI, handy over SSH or a remote session where the menu bar is out of reach:

```sh
/Applications/Doppio.app/Contents/MacOS/Doppio status
/Applications/Doppio.app/Contents/MacOS/Doppio threshold 40
/Applications/Doppio.app/Contents/MacOS/Doppio disable
/Applications/Doppio.app/Contents/MacOS/Doppio install-helper
/Applications/Doppio.app/Contents/MacOS/Doppio uninstall-helper
```

## Uninstall

Choose **Uninstall Helper** in Settings (or run `Doppio uninstall-helper`), quit Doppio, and delete it from
`/Applications`. If anything is left in an odd state, `sudo pmset -a disablesleep 0` restores normal sleep.

## Development

```sh
swift test            # policy, settings and localization tests
make app              # assemble and sign build/Doppio.app
```

The icon sources (SVG) live in `design/icon`; `Resources/` holds the exported app icons and menu bar templates.

Strings live in `Resources/<language>.lproj/Localizable.strings`. The tests fail when a language is missing a key, a
placeholder differs from English, or the app uses a key that no table defines.

## License

MIT
