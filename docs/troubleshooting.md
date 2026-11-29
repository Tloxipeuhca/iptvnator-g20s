# Troubleshooting

## Nothing happens when I press a button

1. Is the script running? Look for the green **H** icon in the system tray.
2. Is IPTVnator the active window? Hotkeys only work when it is.
3. Is the script running **as administrator** while IPTVnator is not (or the other way round)? Windows blocks keys between privilege levels. Quit every AutoHotkey instance (tray icon → Exit, or an elevated `Stop-Process`) and start the script from a normal PowerShell.
4. Run `g20s_diagnostic.ahk`: it shows and logs (`g20s_log.txt`) every key the remote sends, with the active window.

## CH+ / CH- or digits do nothing

- Press `Ctrl+Alt+T`. `API unreachable` means IPTVnator's remote control is off: *Settings → Remote control*.
- A typed number is the position of the channel in the list being played, title rows included. `channelNumberOffset` in `input-profiles.json` shifts it. A number beyond the end of the list does nothing.
- Digits typed less than 1.5 s apart form one number.

## My changes are not taken into account

`Ctrl+Alt+R` reloads the script. If the new version contains an error, AutoHotkey shows an error window and the **previous version keeps running**. Read the message, fix the line and reload.

Classic AutoHotkey pitfall: a `;` preceded by a space starts a comment, even inside a quoted string. Use `` `; `` or another character.

## The cursor lands next to the item

- The layout differs from the reference (other IPTVnator version, scaling, small window). See [configuration](configuration.md).
- `g20s_script.log` shows the detected section and page (`Section: series`, `Page: grid (...)`). If the page type is wrong, the colours logged there tell why.

## Typing in IPTVnator's search box produces odd results

The script captures digits, OK, arrows, Esc, Ctrl+arrows, Ctrl+Home and Page Up / Down: it cannot tell that you are typing in a text field. Press `Ctrl+Alt+S` to suspend it while typing with the keyboard, then again to resume.

## "Invalid profiles file" at start-up

The message names the problem (unknown command or key, trigger used twice, JSON line). Fix `input-profiles.json` and reload with `Ctrl+Alt+R`; until then only the `Ctrl+Alt` shortcuts work.

## The voice button does not dictate

- The remote's microphone is not seen by Windows: speak into the PC's or a webcam's microphone.
- Windows voice typing (Win+H) must work on its own: check the microphone and *Settings → Privacy → Speech*.

## Keys stop working in the player

- Embedded MPV draws the video in its own window; after playing or seeking, keys may no longer reach IPTVnator's interface. In `tvjs` mode the remote's commands therefore go through the launcher's local pipe (`\\.\pipe\iptvnator-g20s`), not the keyboard. A physical keyboard is still affected: click in a list.
- If the video window itself takes the focus, the script gives it back (`Keyboard was on the video window` in the log).

## "loading failed" after changing channel

- Seen when channels are changed in quick succession; providers often limit simultaneous connections. The script therefore adds up quick CH+ / CH- presses and spaces the changes (`zap` in `input-profiles.json`).
- Provider title rows (names starting with `###`) may not play.
- In `tvjs` mode, Home then OK presses the player's Retry button. In `cursor` mode, click it.

## A jump (⏭ / ⏮) is shorter than expected or does nothing

- A live stream only allows jumping within what the player has buffered, and never past the live broadcast. Some streams do not allow it at all.
- With embedded MPV, a larger back buffer may help: *Settings → embedded MPV extra options*, for example `demuxer-max-back-bytes=200MiB` (not tested).
- Three quick presses jump 10 minutes: to move a little further, leave more than 0.4 s between presses.

## Back does not close a window as expected

On the picture, Back sends Esc and then moves to the list: the script cannot detect whether a window was open.

## `mode tvjs` fails or behaves oddly

- `g20s_tvjs.log` gives the reason; on failure the script returns to `cursor` mode.
- IPTVnator opened by its usual shortcut has no `tv.js`: use `.\g20s.ps1 mode tvjs`.
- After an IPTVnator update, `tv.js` 0.25.0 may no longer match.
- `.\g20s.ps1 mode cursor` always returns to the usual behaviour.

## Logs

| File | Content |
| --- | --- |
| `g20s_script.log` | Script start (resolution, scaling), API calls and responses, navigation keys, detected section/page |
| `g20s_tvjs.log` | Written by the `tvjs` launcher |
| `g20s_log.txt` | Written by `g20s_diagnostic.ahk`: raw keys (VK, SC, name) and the active window |

Both are ignored by git.
