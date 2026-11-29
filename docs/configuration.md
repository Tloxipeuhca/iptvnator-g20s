# Configuration and other screens

Keys are set in `input-profiles.json`, everything else at the top of `iptvnator_g20s.ahk`. Reload with `Ctrl+Alt+R` after editing.

## Key profiles

`input-profiles.json` maps **triggers** (keys and gestures) to **commands**. The script defines what each command does in each column, whatever key triggered it.

| Setting | Meaning |
| --- | --- |
| `activeProfiles` | Profiles loaded together, e.g. `["g20s", "keyboard"]` |
| `seekSeconds` | Length of a ⏭ / ⏮ jump in seconds (60): a multiple of 5, from 5 to 600 |
| `arrowSeek.seconds` | ◀ / ▶ on the picture: jump for one, two, three quick presses (`[10, 60, 600]`). 1 to 5 multiples of 5, up to 600; the last one starts without waiting |
| `arrowSeek.multiPressMs` | Time left to press again before the jump starts (400, from 150 to 2000) |
| `zap.settleMs` | CH+ / CH-: pause after the last press before the channel changes (600) |
| `zap.minGapMs` | Minimum time between two channel changes (2000). Raise it if "loading failed" still appears |
| `channelNumberOffset` | Typed number = position in the channel list + offset (0). With `-1`, a list starting with a title row gets 1 on its second line. Does not affect CH+ / CH- |
| `timings.homeDoubleMs` | Home pressed twice within this time opens the icon menu (500) |
| `resumeLastChannel` | `tvjs` mode only: at start-up, play the live channel watched last (`true`) |
| `timings.holdMs` | Duration of a long press (450) |
| `timings.doublePressMs` | Maximum gap between two presses of a double press (350). A single OK is delayed by this amount while watching |
| `profiles.<name>.<command>` | List of triggers for that command |

Commands: `up`, `down`, `left`, `right`, `goToList`, `goToGuide`, `ok`, `toggleFullscreen`, `back`, `home`, `channelNext`, `channelPrevious`, `playPause`, `channelNumber`, `seekForward`, `seekBackward`, `voiceSearch`.

Trigger syntax:

| Form | Example | Meaning |
| --- | --- | --- |
| Key | `ArrowUp`, `BrowserBack`, `KeyF` | Physical key, [`KeyboardEvent.code`](https://developer.mozilla.org/docs/Web/API/UI_Events/Keyboard_event_code_values) style names, independent of the keyboard layout |
| Combination | `Ctrl+ArrowLeft`, `Shift+F10` | `Ctrl`, `Shift` or `Alt` |
| Long press | `hold:ArrowDown` | Ignored in navigation mode and in fullscreen, where the key acts at once |
| Double press | `double:Enter` | |
| Digits | `Digit0-9` | Number row, for `channelNumber` only |
| Non-key button | `VoiceCommand` | HID consumer button Windows ignores; names in `INPUT_BUTTONS`. Press only |

- To support another remote, find what its buttons send with `g20s_diagnostic.ahk`, add a profile, and list it in `activeProfiles`.
- Within the active profiles, a trigger can only belong to one command. An invalid file is reported at start-up.
- `KeyF` (fullscreen), `Space` and `KeyK` (play/pause) are already IPTVnator shortcuts: they are listed for reference and left untouched, so they can still be typed in the search box.
- The accepted key names are listed in `lib/input_profiles.ahk` (`INPUT_KEYS`).

## General settings

| Setting | Default | Meaning |
| --- | --- | --- |
| `API_BASE` | `http://localhost:8765/api/remote-control` | IPTVnator remote-control address (change the port if you changed it in IPTVnator) |
| `DIGIT_TIMEOUT` | `1500` ms | Delay after the last digit before switching channel |
| `MAX_DIGITS` | `4` | Channel number length that triggers an immediate switch |
| `NAV_TIMEOUT` | `0` (never) | If set, navigation mode ends after this many milliseconds of inactivity |

## Positions (`NAV` map)

Positions are expressed in a **reference frame 1456 units wide**, measured on a 3840×2160 screen at 150 % scaling with IPTVnator maximised (1 unit ≈ 1.76 CSS px).

| Keys | Element |
| --- | --- |
| `catX`, `catPitch`, `catMinY`, `catMaxY` | Category list: x, row height, top and bottom limits |
| `chX`, `chPitch`, `chMinY`, `chMaxY` | Live channel list |
| `prgY`, `prgStep`, `prgMinX`, `prgMaxX` | Programme strip |
| `railX`, `RAIL_Y` | Left icon menu |
| `gridX0`, `gridPitchX`, `gridY0`, `gridPitchY`, … | Movie / series poster grid |
| `epX0`, `epPitchX`, `epCols`, `epY0`, `epY0Player`, `epPitchY` | Episode grid (without / with the player open) |
| `seasonX`, `seasonStep`, `seasonDY` | Season chips (offset above the episode grid) |
| `btnX`, `btnY`, `btnStep` | Buttons row of a series page |
| `ptrStep`, `ptrMinX` | Free pointer step on a movie page |

### Re-measuring

1. Take a screenshot of IPTVnator (Win+Shift+S) and note the position of the element in pixels.
2. Convert to the reference frame: `unit = pixel × 1456 / screen_width_in_pixels × (your_scale / 1.5)`.
3. Update the value and reload.

`Ctrl+Alt+K` and `g20s_script.log` help to check where the cursor lands.

## Other resolutions and scaling

The conversion takes into account:

- **Windows scaling** (`A_ScreenDPI`): IPTVnator's layout is in CSS pixels, so 100 %, 125 % and 150 % are handled.
- **IPTVnator's window** position and size (it does not need to be maximised).
- **Anchoring**: elements stuck to the bottom (programme strip, settings icon) or to the right (end of the grid) are computed from that edge.

The startup line of the log records the resolution and scaling, e.g. `screen 3840x2160 at 150 %`.

What is *not* handled: IPTVnator changing its layout on small windows (collapsed sidebar, different number of columns in the episode grid). In that case adjust the values above.
