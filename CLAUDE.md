# CLAUDE.md — project memory

## Why this project exists

**Goal: bring couch-friendly remote-control navigation to [IPTVnator](https://github.com/4gray/iptvnator) on Windows**, the way apps like TiviMate work on Android TV: arrows to move, OK to select, Back to leave — no mouse.

IPTVnator (Angular + Electron, IPTV player) is built for mouse and keyboard. Out of the box, a HID remote (here a **G20S Pro** Bluetooth air-mouse remote, seen by Windows as a keyboard) can only do play/pause, volume and fullscreen:

- there is no keyboard shortcut to change channel while playing (arrows = volume / seek);
- the sidebars (categories, channels) have **no keyboard selection**: arrows only scroll them, Tab walks through every header button first;
- digits on a French AZERTY keyboard produce `& é " ' ( - è _ ç à`.

## The plan

| Step | What | Status |
| --- | --- | --- |
| **1. Quick workaround** | One AutoHotkey v2 script that adds the missing navigation from outside the app | **Done, in daily use** (this repo) |
| 2. Native solution | Contribute keyboard / remote navigation to IPTVnator itself | **Merged upstream** on 2026-12-25 by the maintainer ([PR #2375](https://github.com/4gray/iptvnator/pull/2375), channel keys split out as [#2635](https://github.com/4gray/iptvnator/pull/2635)); in a release of IPTVnator once it ships. See `docs/proposal/pull-request.md` and `docs/upstream-pr-validation.md` |

### Step 1 — the workaround (this repository)

`iptvnator_g20s.ahk` combines three techniques:

1. **IPTVnator's built-in remote-control HTTP API** (*Settings → Remote control*, port 8765), meant for its phone remote:
   - `POST /api/remote-control/channel/down` = next channel, `/channel/up` = previous;
   - `POST /api/remote-control/channel/select-number` with `{"number": N}`;
   - `GET /api/remote-control/status` for the connection test.
   Requests go to `http://localhost:8765` with `Content-Type: application/json` (the server checks Host/Origin and content type).
2. **Key remapping** with AutoHotkey, active only when IPTVnator is the foreground window: **trigger → command → behaviour**. `input-profiles.json` (profiles `g20s` and `keyboard`) maps keys and gestures to commands; behaviours only know commands. Digits and letters are bound by **scan code** (layout-independent), digits buffered then sent as a channel number. ⏮/⏭ jump `seekSeconds` (60) by sending that many 5-second ←/→ presses (`Seek()`/`SeekStep()`); the app has no other seek entry point from outside.
3. **A simulated cursor ("navigation mode")**: the script moves the **mouse pointer** row by row over IPTVnator's UI (the hover highlight shows the selection) and clicks on OK. Columns: icon rail ⇄ categories ⇄ channels / poster grid ⇄ series page (Play button row, season chips, 5-column episode grid), plus the live programme strip. Entered with a **long press ◀** / ▼, Ctrl+←/↓ or Back from the picture; Home toggles list ⇄ picture (back on the same item, `lastList`), twice within `homeDoubleMs` goes to the icon rail (current section); on the picture ◀▶ jump `arrowSeek.seconds` (10/60/600 s) by number of quick presses (`ArrowSeek()`); Back goes up one level (page → grid → categories → rail → picture → list); each column remembers its position; OK selects and stays in the column; **no auto-exit** (`NAV_TIMEOUT := 0`); disabled in fullscreen.

The voice button sends HID consumer usage `0x00CF` (no virtual key; read by `lib/remote_hid.ahk` through Raw Input; no remote microphone appears in Windows). What the remote sends (verified with the diagnostic tool): CH+/CH- = `PgUp`/`PgDn`, ⏭/⏮ = `Media_Next`/`Media_Prev`, Home = `Browser_Home`, Back = `Browser_Back`, Menu = `AppsKey`, OK = `Enter`, arrows = arrow keys, digits = number row.

### Step 2 — native solution (merged upstream)

**Outcome:** the "couch mode" (*Settings → General*, off by default) is in IPTVnator `master`: arrow/OK/Back/Home navigation over the existing UI through the TV shell's `tv.js` (loaded with `data-layout="desktop"`), channel digits, Home area loop, last-channel resume (Xtream only), long OK fullscreen, voice button and a Windows-only Home reservation (`koffi`, MIT, loaded only while the mode runs). PageUp/PageDown channel switching for Xtream and Stalker (#1678) landed first as #2635. Before merging, the maintainer pushed three commits to the PR branch: the live tab of Favorites / Recently viewed in `LIVE_VIEW`, the channel offset default changed to **0** (typing 1 tunes the first channel; the workaround script and our local builds used -1), and the initial-bytes baseline. The maintainer asked to report how two things behave on real hardware: the voice button and the past-programmes area with a real catch-up provider (untested).

**What it means here:** the `tvjs` mode of the AutoHotkey workaround and the upstream couch mode do the same job; never run both. A release carrying the couch mode makes the workaround's navigation redundant. Our "telecommande" installers (builds up to 8) are branch builds without the maintainer's three commits.

Original findings from reading IPTVnator's source (Nx monorepo, Angular 22, Electron 43, pnpm), kept as background:

Findings from reading IPTVnator's source (Nx monorepo, Angular 22, Electron 43, pnpm):

- `master` already has a **keyboard-driven multi-channel EPG guide** (`G` key, arrows, Enter, PR #2214, not yet released for Xtream at the time). Its controller `libs/ui/epg/src/lib/epg-guide/epg-guide-keyboard.controller.ts` is the best model to reuse.
- There is a separate **TV edition** (webOS, Tizen, Fire TV, Android TV) with full remote navigation, but it does not run on Windows desktop.
- Missing everywhere: arrow-key selection in the **left sidebars** (categories, channel lists). They are virtualised (`cdk-virtual-scroll-viewport`), so selection must be index-based, and arrows conflict with existing shortcuts (volume, `G`, digits) → needs a focus-zone model, × 3 portal layouts (Xtream, Stalker, M3U).
- Estimate: prototype for Xtream 2–4 days; complete, tested contribution 1.5–3 weeks. **Open an issue first** to align with the maintainer. The repo's `AGENTS.md` requires unit tests, Electron E2E, a `.changes/` note and `pr:check`.
- When the guide ships, map a remote button (e.g. Home) to `G` in the script.

## Files

| File | Role |
| --- | --- |
| `iptvnator_g20s.ahk` | The script: gestures, commands and behaviours |
| `input-profiles.json` | Keys and gestures → commands, one profile per device. Keys change here, not in the script |
| `lib/input_profiles.ahk`, `lib/json.ahk` | Profile loader (accepted key names in `INPUT_KEYS`) and minimal JSON reader |
| `docs/proposal/action-map.md` | Working draft: agreed behaviour per column, basis of the future upstream proposal |
| `tv-power/` | Standalone folder for the TV PC (couch-mode build, no IPTVnator script): remote button → sleep / screen off / lock / shutdown. Own `install.ps1`, own copy of `json.ahk`, keys in `tv_power.json`. Not managed by `g20s.ps1` |
| `g20s_diagnostic.ahk` | Logs every key received + active window to `g20s_log.txt` — use it to map a new remote |
| `docs/*.md` | English user docs: navigation, how it works, configuration, troubleshooting |
| `g20s_script.log` | Runtime log (git-ignored): startup line with resolution/scaling, API calls, navigation keys, detected section/page with pixel colours |

## How the navigation layer works (read before changing it)

- **Reference frame**: positions in the `NAV` map are in units of a 1456-wide frame, measured on 3840×2160 at 150 % scaling with IPTVnator maximised (1 unit ≈ 1.76 CSS px). `ToScreen()` converts with `REF_PX_PER_UNIT / REF_DPI_SCALE × A_ScreenDPI/96` plus the IPTVnator client origin. `FB()` / `FR()` convert values anchored to the bottom / right edge. Keep new measurements in this frame.
- **Section detection** (`DetectSection`): which rail icon is highlighted (blue channel ≈ 85 vs 30) → `live`, `films`, `series`.
- **Page detection** (`DetectPage`): 6 pixels at y = 40 across the content area → varied colours = detail page (artwork), plain `#232840` = poster grid, plain dark `#161A22` = series page with the player open (episode grid moves from y 398 to 595).
- **Inputs**: `RegisterInputs()` creates the hotkeys from the profiles; `HandleInput()` recognises the gesture; `RunCommand()` runs the behaviour. Never test a key name inside a behaviour.
- **Long press** uses `KeyWait` on the *physical* key state; short presses are re-sent unchanged.
- `PressOrDouble()` delays a single OK on the picture by `doublePressMs` to detect a double OK.
- `KeyF`, `Space` and `KeyK` are native IPTVnator shortcuts: deliberately not hooked (`INPUT_NATIVE`).
- `NavOk()` runs `Critical()` so keys pressed during a click's `Sleep` don't interleave.

## Lessons learned (pitfalls already hit)

- **`;` preceded by a space starts a comment even inside a quoted string** in AHK v2 → a reload silently failed for an hour. Never write `" ; "` in strings.
- **Comments inside a multi-line `Map(...)` continuation** are risky; keep them outside.
- **AHK names are case-insensitive**: a function `PageKind()` collides with a global `pageKind` → load error. Check function/global name clashes.
- **`Ctrl+Alt+R` (Reload) keeps the old instance running if the new file has an error.** Always confirm a new `=== Script started ...` line in the log; when in doubt, kill `AutoHotkey*` and relaunch to see the error dialog.
- **Privilege levels**: a script started as administrator cannot be replaced by a normal one and Windows blocks keys between elevated / non-elevated apps. Run the script non-elevated, like IPTVnator.
- **Arrow keys in IPTVnator are not navigation**: Up/Down = volume, Left/Right = seek, in lists they only scroll.
- Clicking the video toggles pause; avoid it when giving focus.
- Embedded MPV runs in child windows (`IPTVnatorEmbeddedMpvHostWindow` > `mpv`): when they hold the Win32 focus the page receives no key. `KeepKeyboardOnPage()` restores it. The page can also stop receiving keys while Win32 focus looks right (cause unknown), so in `tvjs` mode remote commands go `PageSend()` -> launcher pipe -> CDP `Input.dispatchKeyEvent`.
- The navigation layer moves the real mouse, which interrupts remote "computer use" sessions — test navigation with the physical remote.
- Scripts: UTF-8 **with BOM**, **CRLF** line endings (non-ASCII characters such as `◀ ▶`).

## Working on the script

- Everything belonging to the workaround is in **English**: UI strings, log lines, comments, docs.
- Manage with `g20s.ps1` (`status`, `restart`, `suspend`, `resume`, `check`, `deploy`, `logs`…). Prefer `.\g20s.ps1 restart` to `Ctrl+Alt+R`: it validates first, targets only this script and confirms the new startup line.
- **Two modes** (`g20s.ps1 mode cursor|tvjs`). `tvjs`: `tvjs/launcher.mjs` starts IPTVnator with `--remote-debugging-pipe` (never a TCP port), injects the pinned, hash-checked `tv.js` (patched: no network/clipboard hooks, arrows pass in fullscreen) plus `tvjs/desktop.js`, and runs the AHK script with argument `tvjs` (`APP_MODE`): only `TV_COMMANDS`, no mouse movement, seek by Ctrl+arrows. Requirements: no side effects for mouse/keyboard users; never both navigations at once. `tvjs/resume.js` saves the live category id + channel name and replays them at start-up (steps logged in `g20s_tvjs.log`, never names). Check the layer with `node tvjs/launcher.mjs --self-test` (IPTVnator closed). The `tvjs` code is the basis of the upstream proposal.
- Suspend state is internal to AutoHotkey: `g20s.ps1` reads and sets it through the `iptvnator-g20s.control` window message handled by `OnControl()`. Everything else lives in PowerShell.
- Debug hotkeys: `Ctrl+Alt+T` API test, `Ctrl+Alt+K` key history, `Ctrl+Alt+S` suspend, `Ctrl+Alt+N` / `Ctrl+Alt+P` enter navigation on channels / programme strip.
- Diagnose with `g20s_script.log`: every navigation key is logged as `[mode] Key`, every OK as `[mode] OK`, plus mode changes and exit reasons (`timeout`, `right`, `back`, `fullscreen`, …).
- Known open items: season chip positions (`seasonX`, `seasonStep`) are estimates; series pages with a single-row "About" layout (« À propos » in the French UI) not measured; movie pages use a free pointer because their layout varies.
- Tested with: Windows 11 (AZERTY), AutoHotkey 2.0.32, IPTVnator 0.25.0 (Xtream source, embedded MPV), G20S Pro remote.
