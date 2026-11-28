# Configuration and other screens

All settings are at the top of `iptvnator_g20s.ahk`. Reload with `Ctrl+Alt+R` after editing.

## General settings

| Setting | Default | Meaning |
| --- | --- | --- |
| `API_BASE` | `http://localhost:8765/api/remote-control` | IPTVnator remote-control address (change the port if you changed it in IPTVnator) |
| `DIGIT_TIMEOUT` | `1500` ms | Delay after the last digit before switching channel |
| `MAX_DIGITS` | `4` | Channel number length that triggers an immediate switch |
| `DOUBLE_OK_MS` | `350` ms | Maximum gap between two OK presses for fullscreen. A single OK is delayed by this amount while watching |
| `LONG_PRESS_MS` | `450` ms | Duration of a long press |
| `NAV_TIMEOUT` | `60000` ms | Navigation mode ends after this much inactivity |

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

The startup line of the log records the resolution and scaling, e.g. `écran 3840x2160 à 150 %`.

What is *not* handled: IPTVnator changing its layout on small windows (collapsed sidebar, different number of columns in the episode grid). In that case adjust the values above.
