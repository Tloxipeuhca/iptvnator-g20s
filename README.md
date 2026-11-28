# iptvnator-g20s

Control [IPTVnator](https://github.com/4gray/iptvnator) on Windows with a **G20S Pro** Bluetooth remote (or any remote that shows up as a HID keyboard), using a single [AutoHotkey v2](https://www.autohotkey.com/) script.

IPTVnator is designed for mouse and keyboard. This script turns it into a "10-foot" experience you can drive from the couch: zap channels, type channel numbers, browse categories, channels, movies, series, seasons and episodes with the arrow keys, and toggle fullscreen — without touching the mouse.

> Not affiliated with IPTVnator or with the remote's manufacturer. IPTVnator is a player only; it does not provide any content.

## Features

| Remote button | Action |
| --- | --- |
| **CH+ / CH-** (and ⏭ / ⏮) | Next / previous channel, through IPTVnator's built-in remote-control API |
| **0–9** | Type a channel number (e.g. `1` `2` → channel 12), works on AZERTY keyboards |
| **OK OK** (double press) | Toggle fullscreen |
| **Play/Pause** | Play / pause |
| **Menu** | Toggle fullscreen |
| **Long press ◀** | Enter navigation mode (channel list, poster grid or episodes, depending on the page) |
| **Long press ▼** | Live TV: programme guide strip. Movies/Series: same as long press ◀ |
| **Back** | Leave navigation mode / go back |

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
2. **Download** this repository (or just `iptvnator_g20s.ahk`) into a folder, e.g. `C:\Workspace\iptvnator-g20s`.
3. **Run the script** from a normal (non-administrator) PowerShell:

   ```powershell
   & "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe" "C:\Workspace\iptvnator-g20s\iptvnator_g20s.ahk"
   ```

   A notification *"Script G20S actif"* confirms it is running.
4. Press **Ctrl+Alt+T**: a window showing `HTTP 200` means the script can talk to IPTVnator.
5. Grab the remote and zap.

> Run the script **without** administrator rights, at the same privilege level as IPTVnator. Windows blocks keystrokes between elevated and non-elevated programs.

To start it with Windows, put a shortcut to `iptvnator_g20s.ahk` in `shell:startup`.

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

## Files

| File | Purpose |
| --- | --- |
| `iptvnator_g20s.ahk` | The script |
| `g20s_diagnostic.ahk` | Standalone tool that logs every key received, to map a new remote |
| `g20s_script.log` | Created at runtime: what the script did (ignored by git) |

The script's on-screen messages and code comments are in French; the documentation is in English.

## Limitations

- Navigation mode positions the **mouse pointer** over IPTVnator's interface and clicks. It is calibrated on IPTVnator 0.25.0; a future redesign of the app may require new measurements (see [configuration](docs/configuration.md)).
- Catch-up / restarting a past programme depends on your provider. IPTVnator says so in the guide when it is not available.
- Native keyboard navigation inside IPTVnator's sidebars would be the cleaner long-term solution; this script is a workaround until then.

## License

[MIT](LICENSE)
