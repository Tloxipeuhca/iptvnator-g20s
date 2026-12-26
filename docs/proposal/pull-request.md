# Pull request on 4gray/iptvnator

**Merged on 2026-12-25 (21:48 UTC) by the maintainer**: <https://github.com/4gray/iptvnator/pull/2375>, merge commit `0f48e6ac9`. It was first published on 2026-11-29 at `74252f3b9` and announced in <https://github.com/4gray/iptvnator/issues/1678#issuecomment-7261622684>. The description below is the one that stood at merge, after about four weeks of review.

## How it went

| Date | Event |
| --- | --- |
| 2026-11-29 | Published as one pull request: channel keys (#1678) and couch mode (#1337) |
| 2026-12-09 | The maintainer asked to split the channel keys out, to validate last-channel restoration across sources, and to rerun the couch mode and TV shell checks on an up-to-date branch |
| 2026-12-09 to 12-24 | Greptile and Codex found real defects in several rounds (zap wrap-around, Back and fullscreen handling, resume by source and channel id, arrows in fullscreen, programme guide keys, dialogs, retry of the wrong player, per-profile resume, whole-number offset, script address under a route); each was fixed with a test. Each upstream merge was followed by a full `pr:check` in Docker |
| 2026-12-21 | The channel keys landed on their own as [#2635](https://github.com/4gray/iptvnator/pull/2635), which closes #1678 |
| 2026-12-25 | Merged. Before merging, the maintainer pushed three commits to the branch: a merge of `master`; `e677a2b64` (channel keys and typed numbers also in the live tab of Favorites and Recently viewed, channel offset default **0** instead of -1, resume setting worded as Xtream only); `87cd14c3f` (initial-bytes baseline) |

His answers to the open questions: `koffi` is fine (MIT, loaded only on Windows while the couch mode runs, the Windows package builds in CI); sharing `tv.js` with the TV shell is fine; the last-channel resume stays as it is. He asked for a report on real hardware for two points that were never tested: the voice button, and the past programmes area with a real catch-up provider.

The couch mode is in `master` after v0.26.0 (released 2026-12-10), so it ships with a later release. Our "telecommande" installers are branch builds: builds 1 to 8 come from the PR branch without the maintainer's three commits, build 9 from `upstream/master` with them.

## Title

feat(workspace): couch mode for TV remotes, and channel keys in Xtream and Stalker

## Description (as it stood at merge)

## What changed

**Channel keys (#1678).** Page Up / Page Down switch to the previous / next channel in Xtream and Stalker live TV, as in M3U playlists. The rules for when the key belongs to the live view moved into one helper used by the three views. This part was split out as asked in review and is merged as #2635 (closes #1678); this branch is merged with `master` and no longer carries it.

**Couch mode (#1337), opt-in.** Settings → General → Couch mode, off by default. It starts as soon as the setting is saved; switching it off applies at the next start. While it has not been on, nothing is loaded and no listener is attached.

- Spatial navigation reuses the TV shell's `tv.js`, loaded with `data-layout="desktop"`: the pointer, scrollbars, animations, network and clipboard stay as they are on a desktop.
- A small TypeScript layer, loaded on demand, adds what a remote needs on a PC:

| Key | In a list or menu | On the picture or in fullscreen |
| --- | --- | --- |
| Arrows | Move the selection | Up/Down: volume. Left/Right: jump 10 s, 1 min or 10 min for one, two or three quick presses |
| Enter | Select | Twice: fullscreen. Once after a failed load: retry |
| Enter held | Fullscreen while a player is shown | Toggle fullscreen |
| Back | The app's Back | Leave fullscreen, then return to the list |
| Home (`Ctrl+Home`) | Next area, in a loop | Leave fullscreen, then the area after the picture |
| Menu | Fullscreen while something plays | Toggle fullscreen |
| Previous / next media keys | Jump 1 minute while something plays | Same |
| Page Up / Down (CH+ / CH-) | Next / previous channel while a player is shown; otherwise paging | Same |
| Digits | Channel number; Enter confirms at once | Same |
| Voice button (Windows) | Search and voice typing | Leave fullscreen first |

In couch mode Page Up follows a remote's CH+ (next channel), the opposite of the keyboard shortcut outside couch mode.

- **Home loop:** side menu, categories, channels (or posters and episodes), picture, past programmes that can be replayed, then the side menu again. Absent areas are skipped.
- **Start:** the selection begins on the section on screen. Left into the side menu goes to that section.
- **Last channel:** the last live channel plays again when the app starts (Xtream live view; setting, on by default). Any key, click, wheel or platform Back stops it.
- **Channel numbers:** typed number − "Couch mode channel offset" = position in the live list. **The offset defaults to -1**, so by default typing 5 tunes the sixth entry; 0 makes the number equal to the position.
- Opening a film or series page selects Play (or Resume), so a second OK starts it.

**New dependency: `koffi` 3.3.8** (FFI, prebuilt binaries), used by the main process on Windows only while couch mode runs:

- `window-couch-home.ts`: the remote's Home key opens the default browser even when the page consumes the key. While the window has the focus, the app reserves the key with `RegisterHotKey` and sends it to the page.
- `window-couch-voice.ts`: the voice button (HID consumer usage `0x00CF`) has no virtual key, so it is read through Raw Input, without blocking input; the app then opens its search and Windows voice typing (`Win+H`) in its focused window.

Contract: `docs/architecture/couch-mode.md`.

**Initial bytes: no baseline change.** The couch mode service loads on demand, through a small starter imported only on builds that support it, so the couch mode itself is not in the initial payload. The branch measures 1,172,431 bytes, under the current baseline.

Outside couch mode, the changes to existing behaviour are Page Up / Page Down in the Xtream and Stalker live views, and a cancelable `iptvnator:back-request` event raised before the platform Back gesture.

Refs #1337.

## Why

IPTV players often run on a PC connected to a TV. Today the desktop app needs a mouse to browse categories and channels. The TV shell already solves directional navigation over the same Angular UI, so this reuses it instead of adding a second focus system.

## Not included

Key remapping (#2084), configurable jump lengths, and a programme menu over the fullscreen video.

## Questions

1. Is sharing `tv.js` between the TV shell and the desktop app acceptable, or would you rather have the focus handling in Angular?
2. Is `koffi` acceptable for the two Windows keys, or would you prefer them left out or split off?
3. (Done.) The channel keys were split off as #2635 and merged.

## Release note

- [x] Added a note under `.changes/`
- [ ] Not needed (test-only, docs, CI, or a refactor with no behavior change)

The strings of the new settings were translated with AI help and have not been reviewed by native speakers.

## Checks

- [x] Tests added or updated for the changed behavior
- [x] `pnpm run lint` and the affected `pnpm nx test <project>` pass

On `fa4bc841f` (branch merged with `master` at `87df61b04`):

- `pnpm run pr:check` against `87df61b04`, Linux (Node 24.22.1): passed (exit 0, 457.2s; the coverage health step lists 0 warnings, no failure).
- Fixes since the last push: the third Greptile review. The last live channel is stored per profile and a profile switch ends a replay in progress; Home delivered by the application and the fullscreen toggle leave an open dialog alone; the TV layer script is looked up beside the application, not under the route (`couch-mode.service.spec.ts`); the channel offset must be a whole number (a case in each of `couch-resume.spec.ts`, `couch-controller.spec.ts` and `settings-form.utils.spec.ts`). Before that: the Home loop reached the Past programmes area only when the latest programme block showed its Watch button (a short block hides a zero-size button), it now tries the programme replayed, the one left, then the replayable ones from the latest back; `settings-launch-values.service.spec.ts` builds the service in an injection context.
- Merge with `master` (which now holds #2635): 8 conflicts. The channel key files take `master`'s version, plus two couch mode additions in `getChannelZapDirection` and `connectRemoteControl`: a focused list keeps the keys for zapping in couch mode, and the number of quick CH+/CH- presses reaches the handler. The couch mode inputs and the custom window controls input of the settings sit side by side.
- Fixes after the Greptile review of `d90bc4b57`: on the desktop layout, Up/Down on a fullscreen picture stay with the player's volume instead of zapping channels (`tv.js`, new `desktop-fullscreen-arrows.test.mjs`); an open programme guide keeps Page Up/Down for its days; the settings read whether the couch mode runs from the page class, so the web app no longer imports the couch mode service at start-up (the `COUCH_MODE_RUNNING` token is removed).
- Last channel restoration across sources, as asked in the review of Dec 9: `couch-resume.spec.ts` "leaves the live page of another source for the saved one" saves a channel of source `a` (category `7`, channel `Two`) and starts on the live page of source `b`, which has the same category id and channel name; the replay goes back to `a` first and plays the saved channel there. The saved record is also kept per profile now.
- On Windows: `typecheck:ci`, `typecheck:spec` (48 programs), `ui:text-fields:validate` and the 37 TV shell tests pass; the unit tests of the affected projects pass (three suites timed out under load and pass when run alone).
- Earlier merges, which also passed `pnpm run pr:check` against the `master` of the time: `b560ca590`, `068b72093`, `2a26323fd`, `a87de0312`. The `master` of `2a26323fd` moved the settings to `libs/workspace/settings` and shared the remote control wiring (12 conflicts); the branch follows both. The `web-backend` build once failed because `isCouchModeActive` used DOM types in `shared/interfaces`; it reads a structural type now (`couch-mode.server.spec.ts`).

Run on the first merge (`ee0d2c0c`), not repeated after the later ones:

- Electron E2E under xvfb, Linux: `couch-mode.e2e.ts`, 4 passed. New in this push: the Home loop at 1280×720 (scale 1) and 2560×1440 (scale 1.5) goes picture → past programmes → side menu → categories → channels, with each selection fully inside the window.
- The same loop, checked with a local spec not included here, at 1280×720, 1366×768, 1920×1080, 2560×1080 and 3840×2160, each at scales 1, 1.25 and 1.5 (15 cases): every selection stays fully inside the window. Where the window is 1100 CSS px wide or less (1280×720 and 1366×768 at 1.25 and 1.5), the app folds the categories into the list header, and Home skips that area: side menu → channels → picture → past programmes.
- `node --test tv-shell/tests/*.test.mjs`: 35 passed. Unit tests of `web` (couch mode), `shared-interfaces` and the couch mode, remote control and app specs of `electron-backend`: passed. Lint and `typecheck:ci`: passed.
- Windows 11: a packaged x64 build of that state contains `koffi` and the Embedded MPV runtime (copied from an official install, not built here). An x64 installer of that state was installed on a second PC, where navigation with the remote worked.

Earlier and on devices:

- TV shell remote runs (`tv-remote.mjs`, `tv-longlist.mjs`) against the PWA build (`nx build web --configuration=pwa`, served by `tv-shell/devserver`) on Linux, repeated on `fa4bc841f` after the last merges with `master`: both end with `all checks passed`. `node --test tv-shell/tests`: 37 passed. This covers the shared `tv.js` on the TV shell side, as asked in the review of Dec 9.
- Hand-tried on Windows 11 with a Bluetooth G20S Pro remote: navigation, the Home loop, channel numbers and held OK.
- Not confirmed on a device: the voice button, the past-programmes area with a real catch-up provider. Not tried: macOS, a Linux desktop. Not run: local Codex review. The findings of the Greptile and Codex reviews are addressed in `fa5770119`, `101604535`, `7b023f50c` and `1cf28e8f8`; those fixes have unit tests and have not been tried on a device.
- Known, unchanged by this PR: Down on the last row of a short list moves the selection to the nearest control below, the Settings icon of the side menu (spatial navigation in `tv.js`, also on the TV shell).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
