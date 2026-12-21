# iptvnator-g20s

Control [IPTVnator](https://github.com/4gray/iptvnator) on Windows with a **G20S Pro** Bluetooth remote (or any remote that shows up as a HID keyboard), using a single [AutoHotkey v2](https://www.autohotkey.com/) script.

IPTVnator is designed for mouse and keyboard. This script turns it into a "10-foot" experience you can drive from the couch: zap channels, type channel numbers, browse categories, channels, movies, series, seasons and episodes with the arrow keys, and toggle fullscreen — without touching the mouse.

> Not affiliated with IPTVnator or with the remote's manufacturer. IPTVnator is a player only; it does not provide any content.

## Features

| Remote button | Keyboard | Action |
| --- | --- | --- |
| **CH+ / CH-** | Page Up / Page Down | Next / previous channel, through IPTVnator's built-in remote-control API. Quick presses are added up and load one channel only |
| **⏭ / ⏮** | Media keys | Jump forward / back in the video, 60 s by default ([`seekSeconds`](docs/configuration.md#key-profiles)) |
| **0–9** | Number row | Type a channel number (e.g. `1` `2` → channel 12), works on AZERTY keyboards |
| **OK OK** (double press), **Menu** | Enter twice, Menu key, Shift+F10 | Toggle fullscreen |
| **Play/Pause** | Space, K | Play / pause |
| **Voice** | — | Open the search and start Windows voice typing (the PC's microphone, not the remote's) |
| **Long press ◀** | Ctrl+← | Enter navigation mode (channel list, poster grid or episodes, depending on the page) |
| **Long press ▼** | Ctrl+↓ | Live TV: programme guide strip. Movies/Series: same as above |
| **Back** | Esc, Alt+← | Go up one level; from the picture, go to the list |
| **Home** | Ctrl+Home | From a list: go to the picture. From the picture: back to the list, on the same item. Twice quickly: icon menu, on the current section |
| **◀ / ▶** on the picture or in fullscreen | ← → | Jump 10 s; two quick presses 60 s; three 10 min ([`arrowSeek`](docs/configuration.md#key-profiles)) |

Keys are not hard-coded: [input-profiles.json](input-profiles.json) maps keys and gestures to commands, so another remote only needs another profile (see [configuration](docs/configuration.md#key-profiles)).

**Navigation mode** moves a cursor through IPTVnator's columns:

```
 Icon menu  ⇄  Categories  ⇄  Channels (Live TV)
                           ⇄  Poster grid (Movies / Series)  →  Series page: Play · Seasons · Episodes
```

See [docs/navigation.md](docs/navigation.md) for the full key map.

## Requirements

- Windows 10 / 11
- [AutoHotkey v2](https://www.autohotkey.com/) (tested with 2.0.32) — `winget install AutoHotkey.AutoHotkey`
- [IPTVnator](https://github.com/4gray/iptvnator) desktop app (tested with 0.25.0, Xtream source, embedded MPV player)
- A remote recognised by Windows as a keyboard (tested with a G20S Pro over Bluetooth)

## Quick start

1. **Enable IPTVnator's remote control**: *Settings → Remote control* → on (default port `8765`).
2. **Download** this repository into a folder, e.g. `C:\Workspace\iptvnator-g20s` (the script needs `lib\` and `input-profiles.json` next to it).
3. **Run the script** from a normal (non-administrator) PowerShell:

   ```powershell
   & "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" "C:\Workspace\iptvnator-g20s\iptvnator_g20s.ahk"
   ```

   A notification *"G20S script running"* confirms it is running.
4. Press **Ctrl+Alt+T**: a window showing `HTTP 200` means the script can talk to IPTVnator.
5. Grab the remote and zap.

> Run the script **without** administrator rights, at the same privilege level as IPTVnator. Windows blocks keystrokes between elevated and non-elevated programs.

## Managing the script

`g20s.ps1` drives the script from a normal PowerShell, in the repository folder:

| Command | Action |
| --- | --- |
| `.\g20s.ps1 status` | Running or stopped, active or suspended, last start, autostart, IPTVnator and API |
| `.\g20s.ps1 start` / `stop` | Start (after a check) / stop |
| `.\g20s.ps1 restart` | Check, then restart; if the check fails, the running script is kept |
| `.\g20s.ps1 suspend` / `resume` | Disable / enable the remote shortcuts, e.g. to type in the search box |
| `.\g20s.ps1 check` | Validate the script and `input-profiles.json` |
| `.\g20s.ps1 deploy` | Check, enable autostart (skip with `-NoAutostart`), restart, status |
| `.\g20s.ps1 install` / `uninstall` | Check, then enable start at Windows logon (warns if IPTVnator is missing or its API does not answer) / disable it |
| `.\g20s.ps1 logs` | Last log lines (`-Lines 100`, `-Follow`) |
| `.\g20s.ps1 mode` | Show the mode; `mode tvjs` / `mode cursor` switch it |

It only touches this script: other AutoHotkey scripts are left running.

## Two modes

| | `cursor` (default) | `tvjs` (experimental) |
| --- | --- | --- |
| Navigation | The script moves the mouse pointer | IPTVnator's own TV remote layer, `tv.js`, moves a selection ring |
| IPTVnator | Started as usual | Started by `.\g20s.ps1 mode tvjs` |
| Remote keys | All commands of the profiles | Back, Home, Menu, play/pause, CH+/CH-, digits, ⏮/⏭; arrows and OK go to `tv.js` |

`mode tvjs` needs [Node.js](https://nodejs.org/) and downloads `tv.js` 0.25.0 from the IPTVnator repository (checked by SHA-256, not stored in this repository). IPTVnator is driven through a private pipe, with no network debugging port, by a background Node process: closing IPTVnator returns to `cursor` mode, and stopping that process closes IPTVnator. The mode does not survive a Windows restart.

In `tvjs` mode IPTVnator also returns, at start-up, to the live category and channel watched last, and plays it (`resumeLastChannel` in `input-profiles.json`; any key or click cancels it). The names are kept in the application's local storage.

Desktop adaptations: the mouse pointer and scrollbars stay visible, network requests and the clipboard are not wrapped, and in fullscreen the arrows keep seeking and changing the volume.

## Keyboard shortcuts (on the PC)

| Shortcut | Action |
| --- | --- |
| `Ctrl+Alt+S` | Suspend / resume the script (e.g. to type in IPTVnator's search box) |
| `Ctrl+Alt+R` | Reload the script after editing it |
| `Ctrl+Alt+T` | Test the connection to IPTVnator's remote-control API |
| `Ctrl+Alt+K` | Show AutoHotkey's key history (identify what a button sends) |
| `Ctrl+Alt+N` | Enter navigation mode on the channel list |
| `Ctrl+Alt+P` | Enter navigation mode on the programme strip |

## Documentation

- [Navigation mode](docs/navigation.md) — every column, every key
- [How it works](docs/how-it-works.md) — API calls, scan codes, page detection
- [Configuration & other screens](docs/configuration.md) — positions, timings, resolution and DPI handling
- [Troubleshooting](docs/troubleshooting.md) — common problems, logs and the diagnostic tool
- [Remote-control build on another PC](docs/remote-build-install.md) — install the IPTVnator build with couch mode, no script needed
- [How IPTVnator validates a pull request](docs/upstream-pr-validation.md) — the upstream checks, ratchets and reviewers, and how to run them locally

## Files

| File | Purpose |
| --- | --- |
| `iptvnator_g20s.ahk` | The script: behaviour of each command |
| `input-profiles.json` | Keys and gestures mapped to commands, one profile per device |
| `g20s.ps1` | Status, start, stop, restart, suspend, deploy, logs, mode |
| `tvjs/` | `tvjs` mode: launcher and desktop adaptation of `tv.js` |
| `lib/` | Profile loader, minimal JSON reader, profile check, non-key remote buttons |
| `docs/proposal/` | Working draft of the navigation proposal for IPTVnator |
| `g20s_diagnostic.ahk` | Standalone tool that logs every key received, to map a new remote |
| `g20s_script.log` | Created at runtime: what the script did (ignored by git) |

## Limitations

- Navigation mode positions the **mouse pointer** over IPTVnator's interface and clicks. It is calibrated on IPTVnator 0.25.0; a future redesign of the app may require new measurements (see [configuration](docs/configuration.md)).
- Catch-up / restarting a past programme depends on your provider. IPTVnator says so in the guide when it is not available.
- Native keyboard navigation inside IPTVnator's sidebars would be the cleaner long-term solution; this script is a workaround until then.

## License

[MIT](LICENSE)
