# How it works

The script combines three techniques: IPTVnator's own remote-control API, key remapping, and a mouse-driven navigation layer.

## 1. IPTVnator remote-control API

IPTVnator ships a small HTTP server meant for its phone remote. When *Settings → Remote control* is enabled it listens on port `8765`:

| Endpoint | Used for |
| --- | --- |
| `POST /api/remote-control/channel/down` | Next channel (CH+) |
| `POST /api/remote-control/channel/up` | Previous channel (CH-) |
| `POST /api/remote-control/channel/select-number` `{"number": 12}` | Channel by number |
| `GET /api/remote-control/status` | Connection test (Ctrl+Alt+T) |

Requests are sent to `http://localhost:8765` with `Content-Type: application/json` (the server rejects other content types and foreign `Host`/`Origin` headers). See IPTVnator's [remote-control documentation](https://github.com/4gray/iptvnator/blob/master/docs/architecture/remote-control.md).

This is needed because IPTVnator has no keyboard shortcut to change channel while playing: arrow keys adjust the volume and seek.

## 2. Key remapping

The chain is **trigger → command → behaviour in the current column**:

- `input-profiles.json` maps keys and gestures to commands; `lib/input_profiles.ahk` turns them into hotkeys at start-up.
- `HandleInput` recognises the gesture (press, long press, double press) and calls `RunCommand`.
- Behaviours only know commands, never keys.

Details:

- The number row of a French AZERTY keyboard produces `& é " ' ( - è _ ç à` instead of digits. Digits and letters are bound by **scan code** (physical keys) rather than characters, so it works whatever the layout and avoids AutoHotkey parsing issues with characters like `(` and `"`.
- Digits are buffered for 1.5 s, then sent to the API as one channel number. OK sends them immediately.
- The G20S Pro sends `Browser_Back`, `Browser_Home`, `AppsKey`, `Media_*` and `PgUp`/`PgDn`.
- A jump (⏭ / ⏮, or ◀ / ▶ on the picture) is a series of IPTVnator's own 5-second seek shortcuts, sent as Ctrl+← / Ctrl+→ so that a focused list does not take them, 30 ms apart: 12 presses for 60 s, 120 (about 4 s) for 10 minutes. Repeated presses add up, and the series stops if IPTVnator loses the focus.
- Hotkeys are only active while IPTVnator is the foreground window (`HotIfWinActive`).

## 3. Navigation layer

IPTVnator's sidebars have no keyboard selection: arrow keys only scroll them. The script therefore simulates a cursor:

- Each column (icon menu, categories, channels, poster grid, episodes…) is described by its position and row/column pitch, measured on IPTVnator 0.25.0.
- Arrow keys move the **mouse pointer** from row to row; IPTVnator's hover highlight shows the selection. OK clicks.
- At the edge of a list, the mouse wheel scrolls the list under the pointer.
- Positions are stored in a reference frame and converted to the real screen using the Windows scaling factor and the IPTVnator window's position and size (see [configuration](configuration.md)).

### Page detection

To know which column to enter, the script reads a few pixels:

- **Section**: which icon of the left rail is highlighted (blue) — Movies, Live TV or Series.
- **Page type**: a row of pixels at the top of the content area.
  - varied colours → a movie/series page (background artwork),
  - plain light colour (`#232840`) → poster grid,
  - plain dark colour (`#161A22`) → series page with the player open (the episode list is lower).

Every detection is written to `g20s_script.log` with the measured colours, which makes tuning easy.

### Long press

A long press is detected with `KeyWait` on the **physical** key state. On the picture, a short press keeps its normal meaning, so IPTVnator shortcuts keep working.
