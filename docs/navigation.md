# Navigation mode

Navigation mode lets you move through IPTVnator with the arrow keys of the remote. A small label next to the cursor (`◀ Channels ▶`, `◀ Categories ▶`, …) shows which column you are in.

The keys below are those of the default [profiles](configuration.md#key-profiles).

## Entering and leaving

| From | Remote | Keyboard | Result |
| --- | --- | --- | --- |
| Picture | **Long press ◀** (≈0.5 s) | Ctrl+← | Enters the content column of the current page: channel list (Live TV), poster grid (Movies/Series) or episodes (series page) |
| Picture | **Back** | Esc, Alt+← | Closes an open window, then does the same |
| Picture (Live TV) | **Long press ▼** | Ctrl+↓ | Enters the programme strip at the bottom |
| A list or a menu | **Home** | Ctrl+Home | Goes to the picture |
| Picture | **Home** | Ctrl+Home | Back to the list left last, on the same item |
| Anywhere | **Home twice** (within 0.5 s) | Ctrl+Home twice | Icon menu, on the current section |
| Fullscreen | **Home** | Ctrl+Home | Leaves fullscreen, then back to the list |
| Icon menu, programme strip | **Back** | Esc, Alt+← | Back to the picture |
| Channel list | **▶** | → | Back to the picture |

Navigation mode does not end by itself: you stay in a list until you go back to the picture. (A timeout can be set with `NAV_TIMEOUT`.)

On the picture, ▲ ▼ change the volume. ◀ ▶ jump 10 s back or forward; two quick presses jump 60 s, three jump 10 minutes. The script waits 0.4 s to count the presses; holding the key counts once (a long press ◀ still enters the list).

⏭ and ⏮ jump forward and back in the video, live streams included when they allow it (see [troubleshooting](troubleshooting.md#a-jump--is-shorter-than-expected-or-does-nothing)).

**Fullscreen:** arrow keys keep their native role (seek, volume), Back exits fullscreen, and an active navigation mode ends when you go fullscreen with OK OK or Menu. Zapping, channel numbers and play/pause still work.

## Rule of thumb

- **OK selects and you stay in the same column.**
- **◀ / ▶ move to the neighbouring column.**
- **Back goes up one level**: page → posters → categories → icon menu → picture → list, and so on.
- Each column remembers where you were.

## Columns

```
 Icon menu  ⇄  Categories  ⇄  Channels (Live TV)
                           ⇄  Poster grid (Movies / Series)
                                   │ OK
                                   ▼
                           Series page:   [Play] [Trailer] [♡] [⋯]
                                          [Season 1] [Season 2] …
                                          [Ep 1] [Ep 2] [Ep 3] [Ep 4] [Ep 5]
```

### Icon menu (left rail)
| Key | Action |
| --- | --- |
| ▲ / ▼ | Previous / next icon (Search, Favourites, History, Movies, Live TV, Series, …) |
| OK | Open that section (you stay on the menu) |
| ▶ | Categories of that section |
| Back | Back to the picture |

### Categories
| Key | Action |
| --- | --- |
| ▲ / ▼ | Previous / next category (the list scrolls at the edges) |
| OK | Open the category (you stay on the categories) |
| ▶ | Channel list, poster grid or episodes, depending on the page |
| ◀ / Back | Icon menu |

### Channels (Live TV)
| Key | Action |
| --- | --- |
| ▲ / ▼ | Previous / next channel |
| OK | Play the channel; you stay in the list to keep browsing |
| OK OK | Play the channel and go fullscreen |
| ◀ / Back | Categories |
| ▶ | Back to the picture |

### Programme strip (Live TV)
| Key | Action |
| --- | --- |
| ◀ / ▶ | Previous / next programme |
| OK | Open the programme |
| ▲ / Back | Back to the picture |

### Poster grid (Movies / Series)
| Key | Action |
| --- | --- |
| Arrows | One poster at a time; scrolls at the top/bottom edges |
| ◀ on the first column, Back | Categories |
| OK | Open the movie / series page |

### Series page
| Row | Keys |
| --- | --- |
| Buttons (Play, Trailer, ♡, ⋯) | ◀ / ▶ between buttons, ▼ to the seasons, OK to press |
| Seasons | ◀ / ▶ between seasons, OK to show that season, ▲ to the buttons, ▼ to the episodes |
| Episodes (5 per row) | Arrows one episode at a time, ▲ from the first row to the seasons, OK to play |

- Playing an episode leaves navigation mode; **OK OK** plays and goes fullscreen.
- While an episode plays, the player sits above the episode list. Long press ◀ or ▼ puts the cursor on the episodes at their new position.
- ◀ on the first season, first button or first episode column goes to the categories. Back goes to the poster grid.

### Movie page
The layout of a movie page varies, so the cursor moves freely in small steps (pointer mode). OK clicks under the cursor, Back returns to the grid, pushing the cursor past the left edge goes to the categories.
