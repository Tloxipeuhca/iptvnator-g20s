# Troubleshooting

## Nothing happens when I press a button

1. Is the script running? Look for the green **H** icon in the system tray.
2. Is IPTVnator the active window? Hotkeys only work when it is.
3. Is the script running **as administrator** while IPTVnator is not (or the other way round)? Windows blocks keys between privilege levels. Quit every AutoHotkey instance (tray icon → Exit, or an elevated `Stop-Process`) and start the script from a normal PowerShell.
4. Run `g20s_diagnostic.ahk`: it shows and logs (`g20s_log.txt`) every key the remote sends, with the active window.

## CH+ / CH- or digits do nothing

- Press `Ctrl+Alt+T`. `API unreachable` means IPTVnator's remote control is off: *Settings → Remote control*.
- Channel numbers are those of your playlist.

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

## Back does not close a window as expected

On the picture, Back sends Esc and then moves to the list: the script cannot detect whether a window was open.

## Logs

| File | Content |
| --- | --- |
| `g20s_script.log` | Script start (resolution, scaling), API calls and responses, navigation keys, detected section/page |
| `g20s_log.txt` | Written by `g20s_diagnostic.ahk`: raw keys (VK, SC, name) and the active window |

Both are ignored by git.
