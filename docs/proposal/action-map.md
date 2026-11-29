# Action map: remote control and keyboard

Working draft, basis of the future spec. Decisions are in section 4.

## 0. Goal and principle

Define behaviours, and be able to change the key mapping easily, to support other remotes.

The chain is: key or gesture → command → behaviour depending on the area.

- A **behaviour** depends on a command and an area, never on a key.
- A **profile** maps keys and gestures (long press, double press) to commands. It can be edited without touching behaviours.
- Profiles are described in JSON: see [input-profiles.json](../../input-profiles.json), which our script already uses. Section 1 is its readable version.
- Adding a remote means adding a profile.
- A command can have several keys. Within one profile, a key or gesture triggers only one command.
- Arrows, OK and Back are enough to navigate and start content; other keys are shortcuts.

Trigger notation: physical key name (`ArrowUp`, `KeyF`), independent of the keyboard layout; `Ctrl+` or `Shift+` for a combination; `hold:` for a long press; `double:` for a double press.

## 1. Commands and profiles (target)

| Command | Role | G20S profile (key received by Windows) | Keyboard profile |
| --- | --- | --- | --- |
| `up` / `down` | Move; on the picture: volume | ▲ ▼ (`Up` / `Down`) | ↑ ↓ |
| `left` / `right` | Change column; on the picture: seek | ◀ ▶ (`Left` / `Right`) | ← → |
| `goToList` | From the picture to the channel list, posters or episodes | Long press ◀ | Ctrl+← |
| `goToGuide` | From the picture to the programme strip (outside live TV: same as `goToList`) | Long press ▼ | Ctrl+↓ |
| `ok` | Select, play | OK (`Enter`) | Enter |
| `toggleFullscreen` | Enter or leave fullscreen | OK OK; Menu (`AppsKey`) | Enter twice; F; Menu key; Shift+F10 |
| `back` | Go up one level; on the picture: go to the list | Back (`Browser_Back`) | Esc, Alt+← |
| `home` | Go to the icon menu | Home (`Browser_Home`) | Ctrl+Home |
| `channelNext` | Zap | CH+ (`PgUp`) | Page Up |
| `channelPrevious` | Zap | CH− (`PgDn`) | Page Down |
| `seekForward` | During playback, live included: jump forward, 60 s by default (D12) | ⏭ (`Media_Next`) | Media key |
| `seekBackward` | During playback, live included: jump back, 60 s by default (D12) | ⏮ (`Media_Prev`) | Media key |
| `playPause` | Play or pause | `Media_Play_Pause` | Space, K, media key |
| `channelNumber` | Zap to the typed number | Number row | 0-9 |

Keyboard notes:

- In a text field, Ctrl+←, Ctrl+↓ and Ctrl+Home keep their editing role.
- Home without Ctrl still goes to the top of a list.
- On macOS, Ctrl+arrows is used by Mission Control: the proposal will need another combination.
- Volume and mute (M): unchanged.

## 2. Current behaviour of the keys

- **0.25**: the application without our script. "?" = to be checked.
- **Script**: `iptvnator_g20s.ahk` **before** the switch to profiles (commit `e20e06e`). It now follows the "Target" column of the tables, within the limits noted in [troubleshooting.md](../troubleshooting.md).

| Command | 0.25 | Script |
| --- | --- | --- |
| ▲ ▼ | Volume; scrolling in lists | Same, or movement in navigation mode |
| ◀ ▶ | Seek (VOD); categories ⇄ channels if focus is there | Same, or change of column |
| Long press ◀ ▼ | — | Enters navigation |
| Ctrl+←, Ctrl+↓ | ? | Not handled |
| OK | Activates the focused element | Click at the cursor; double = fullscreen |
| Back | Alt+← = previous page; Esc = close | Contextual back |
| Home | ? | Esc |
| Menu | ? | Fullscreen (`F`) |
| CH+ CH− | M3U: Page Up = previous channel | CH+ = next channel |
| ⏭ ⏮ | ? | Next / previous channel |
| Play/Pause | Space, K | Space |
| Digits | M3U (AZERTY not handled) | All sources |

## 3. Behaviour per area

The "keyboard" keys are those of section 1: arrows, Enter and Esc follow the remote.

### Icon menu (left rail)

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ▲ ▼ | Tab only | Previous / next icon | Same as script |
| OK | Opens the section | Opens it, stays on the menu | Same as script |
| ▶ | — | Categories | Same as script |
| Back | ? | Leaves navigation | Back to the picture |

### Categories

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ▲ ▼ | Scrolling only | Previous / next category | Same as script, the list follows |
| OK | Opens (after Tab) | Opens it, stays on the categories | Same as script |
| ▶ | Channels, from the selected category | Channels, posters or episodes | Same as script |
| ◀ | — | Icon menu | Same as script |
| Back | ? | Leaves navigation | Icon menu |

### Channels (live TV)

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ▲ ▼ | Scrolling only | Previous / next channel | Selection without starting playback |
| OK | Plays (after Tab) | Plays, stays in the list | Same as script |
| OK OK | — | Plays in fullscreen | Same as script |
| ◀ | Categories | Categories | Same |
| ▶ | ? | Back to the picture | Same as script |
| CH+ CH− | M3U: zapping outside the list | Zapping | Zapping, the selection follows |
| Back | ? | Leaves navigation | Categories |

### Programme strip

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| Entering the area | Mouse, Tab | Long press ▼ | Long press ▼ or Ctrl+↓ |
| ◀ ▶ | ? | Previous / next programme | Same as script |
| OK | ? | Opens the details | Same as script |
| ▲, Back | ? | Back to the picture | Same as script |

### Poster grid (movies, series)

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| Arrows | Scrolling | One poster at a time | Same as script, the grid follows |
| ◀ on first column | — | Categories | Same as script |
| OK | Opens (after Tab) | Opens the details page | Same as script |
| Back | ? | Leaves navigation | Categories |

### Movie page

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ◀ ▶ | ? | Free pointer | Previous / next button, Play selected first |
| ▲ ▼ | Scrolling | Free pointer | Previous / next row, otherwise scroll |
| OK | ? | Click | Activates the button |
| Back | Alt+← | Grid | Grid, on the same poster |

### Series page

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ◀ ▶ | ? | Neighbouring button, season or episode | Same as script |
| ▲ ▼ | Scrolling | Buttons ⇄ seasons ⇄ episodes | Same as script |
| OK on a season | ? | Shows the season | Same as script |
| OK on an episode | ? | Plays; OK OK: fullscreen | Same as script |
| ◀ on first column | — | Categories | Same as script |
| Back | Alt+← | Grid | Grid, on the same poster |

### Picture (windowed player)

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ◀ ▶ short | Seek (VOD) | Same as 0.25 | Same |
| ▲ ▼ short | Volume | Same as 0.25 | Same |
| Long press ◀ ▼, Ctrl+← ↓ | — | Long press only | List or programmes |
| OK OK | — | Fullscreen | Same as script |
| CH+ CH− | M3U only | Zapping | Zapping, all sources |
| Back | ? | Esc | Go to the list |

### Fullscreen

| Command | 0.25 | Script | Target |
| --- | --- | --- | --- |
| ◀ ▶ | Seek (VOD) | Same as 0.25 | Seek within the video, unchanged |
| ▲ ▼ | Volume | Same as 0.25 | Same |
| OK OK | — | Leaves fullscreen | Same as script |
| Channel list | `C` or mouse on the left edge | — | Unchanged |
| CH+ CH− | M3U only | Zapping | Zapping, all sources |
| Back | Esc | Leaves fullscreen | Same |

### Dialogs, menus, text input

| Situation | 0.25 | Script | Target |
| --- | --- | --- | --- |
| Dialog or menu | Tab, Enter, Esc | Back = Esc | Arrows, OK, Back; the selection stays in the dialog |
| Search, text field | Keyboard | `Ctrl+Alt+S` to suspend | Later |
| Settings | Tab, mouse | Not covered | Later |

## 4. Decisions

| No. | Topic | Decision |
| --- | --- | --- |
| **D1** | From the picture to navigation | Both ways: long press (Ctrl+arrow on a keyboard) **and** Back |
| **D2** | Direction of CH+ | CH+ = next channel |
| **D3** | Home button | Icon menu (replaced by D14) |
| **D4** | Fullscreen | Double OK |
| **D1 bis** | Inactivity in a list | Nothing automatic: the selection stays until you go back to the picture |
| **D5** | ◀ ▶ in fullscreen | Unchanged: seek within the video |
| **D6** | Menu button | Fullscreen, as in the script |
| **D7** | Repeated Back | Dialog or fullscreen first, then details page → posters → categories → icon menu → picture, in a loop |
| **D8** | Search and settings | After the first version |
| **D9** | Key mapping | Separate from behaviours, through editable JSON profiles. In IPTVnator: stored with the existing settings |
| **D10** | Base for the integration | Reuse `tv.js` and adopt its behaviour; add only what is missing. Where it differs from D1, D4, D6 and D7, `tv.js` wins in the proposal; our choices may be proposed later as settings. Our script keeps its current behaviour |

With D10, the "Target" column in section 3 applies to the proposal only where `tv.js` does not already define the behaviour. Known differences on the picture: a single OK toggles fullscreen, Menu opens the options, and Up/Down leave the picture.

| **D11** | No side effects on desktop | The remote mode must not change anything for mouse and keyboard users. It is opt-in, and TV-only behaviour stays off on desktop |

| **D12** | ⏭ / ⏮ | Jump forward / back in the video, live streams included. The duration is a setting, 60 s by default. They no longer zap. In our script since 2026-11-29, as repeated 5-second steps (`seekSeconds` in `input-profiles.json`) |
| **D13** | Menu button | Fullscreen, also with `tv.js` (exception to D10) |

### Home and arrows on the picture

- **D14**, Home: one press goes from a list to the picture, or from the picture back to the list, on the item that was selected. Two quick presses (0.5 s) go to the icon menu, on the current section.
- **D15**, ◀ / ▶ on the picture or in fullscreen: one press 10 s, two quick presses 60 s, three 10 min, all configurable. The jump starts once the presses are counted (0.4 s). Replaces D5.
- On the picture, ▲ ▼ change the volume and Back returns to the list.
- **D16**, OK on the picture or in fullscreen: twice toggles fullscreen; once keeps the application's own behaviour. Replaces the single OK of D10.
- **D17**: after leaving fullscreen, the selection returns to the list item left last.

### Seeking with embedded MPV (0.25.0, tried on 2026-11-29)

- Tried by sending twelve 5-second arrow presses per media key, without `tv.js`. The user confirms that jumping forward and back works on the streams that allow it.
- Measured jumps back: about 60 s for one press, 120 s for two. One earlier press moved only a few seconds; the cause was not identified.
- Only the ±10 s buttons are disabled for live streams; the seek command itself has no live restriction.
- Expected limits, not measured: MPV moves only within what it has buffered, and cannot go past the live edge. The "embedded MPV extra options" setting may enlarge the back buffer.
- A native implementation can send one seek of the configured duration: the player's seek function accepts any number of seconds.

### Side effects of `tv.js` 0.25.0 on the desktop app

| Effect | Impact on desktop | Evidence | Needed |
| --- | --- | --- | --- |
| Hides the pointer (`cursor: none` on every element) | The mouse seems dead | Seen in the trial; removing the rule restored it | Off on desktop |
| Hides scrollbars | Cannot drag them with the mouse | Code | Off on desktop |
| Takes over all arrow keys, except on `<video>` | With embedded MPV, arrows would no longer seek or change the volume | Code, to be confirmed | Leave arrows to the player in fullscreen |
| Reduces some animations | Cosmetic | Code | Off on desktop |
| Adds the `tv-shell` class: poster grids render only the visible rows | To be tested with mouse scrolling | Code (`grid-window.ts`) | Decide |
| Wraps network requests, clipboard and history | Meant for Android features; copy errors are silenced | Code | Off on desktop |
| Text fields reached with the arrows stay read-only until OK | Changes typing after arrow navigation | Code | To be tested |

So `tv.js` cannot be used completely unchanged on desktop: it needs a desktop switch.

## 5. Still to be checked

- The behaviours marked "?" in 0.25.
- The actual effect of Ctrl+←, Ctrl+↓ and Ctrl+Home in 0.25.
- How much of the target behaviour `tv.js` already covers.
