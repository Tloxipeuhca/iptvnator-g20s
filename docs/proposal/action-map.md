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
| `channelNext` | Zap | CH+ (`PgUp`), ⏭ (`Media_Next`) | Page Up, media key |
| `channelPrevious` | Zap | CH− (`PgDn`), ⏮ (`Media_Prev`) | Page Down, media key |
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
| **D3** | Home button | Icon menu |
| **D4** | Fullscreen | Double OK |
| **D1 bis** | Inactivity in a list | Nothing automatic: the selection stays until you go back to the picture |
| **D5** | ◀ ▶ in fullscreen | Unchanged: seek within the video |
| **D6** | Menu button | Fullscreen, as in the script |
| **D7** | Repeated Back | Dialog or fullscreen first, then details page → posters → categories → icon menu → picture, in a loop |
| **D8** | Search and settings | After the first version |
| **D9** | Key mapping | Separate from behaviours, through editable JSON profiles. In IPTVnator: stored with the existing settings |

## 5. Still to be checked

- The behaviours marked "?" in 0.25.
- The actual effect of Ctrl+←, Ctrl+↓ and Ctrl+Home in 0.25.
- How much of the target behaviour `tv.js` already covers.
