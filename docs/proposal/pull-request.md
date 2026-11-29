# Draft: pull request on 4gray/iptvnator (not published yet)

## Title

feat(workspace): couch mode for TV remotes, and channel keys in Xtream and Stalker

## Description

## What changed

**Channel keys (#1678).** Page Up / Page Down switch to the previous / next channel in Xtream and Stalker live TV, as in M3U playlists. The rules for when the key belongs to the live view moved into one shared helper, used by the three views.

**Couch mode (#1337), opt-in.** Settings → General → Couch mode, off by default. It starts as soon as the setting is saved; switching it off applies at the next start. While it has not been on, nothing is loaded and no listener is attached.

- Spatial navigation reuses the TV shell's `tv.js`, loaded with `data-layout="desktop"`: the pointer, scrollbars, animations, network and clipboard stay as they are on a desktop.
- A small TypeScript layer, loaded on demand, adds what a remote needs on a PC:

| Key | In a list | On the picture or in fullscreen |
| --- | --- | --- |
| Arrows | Move the selection | Up/Down: volume. Left/Right: jump 10 s, 1 min or 10 min for one, two or three quick presses |
| Enter | Select | Twice: fullscreen. Once after a failed load: retry |
| Back | The app's Back | Leave fullscreen, then return to the list |
| Home (`Ctrl+Home`) | Go to the picture | Return to the item left |
| Home twice | Section icons | Section icons |
| Menu | Fullscreen while something plays | Toggle fullscreen |
| Page Up / Down | Previous / next channel | Same |

Opening a film or series page selects Play (or Resume), so a second OK starts it.

Contract: `docs/architecture/couch-mode.md`.

Outside couch mode, the changes to existing behaviour are: Page Up / Page Down in Xtream and Stalker live views, and a cancelable `iptvnator:back-request` event raised before the platform Back gesture.

## Why

IPTV players often run on a PC connected to a TV. Today the desktop app needs a mouse to browse categories and channels. The TV shell already solves directional navigation over the same Angular UI, so this reuses it instead of adding a second focus system.

## Not included

Key remapping (#2084), channel numbers for Xtream and Stalker, configurable jump lengths and resuming the last channel. Each can follow separately.

## Questions

1. Is sharing `tv.js` between the TV shell and the desktop app acceptable, or would you rather have the focus handling in Angular?
2. Would you prefer this split, with the channel keys (first commit) as their own pull request?

## Release note

- [x] Added a note under `.changes/`

## Checks

- [x] Tests added or updated for the changed behavior
- [x] `pnpm run lint` and the affected `pnpm nx test <project>` pass

<!-- TO REDO on the final commit: these results predate the immediate
     activation commit. -->
On `fa10b3166`:

- `pnpm run pr:check` against `fb59a20c6`, Linux (Node 24.22.1): passed. `renderer.initialBytes` is 1,199,312 of 1,200,301, with the couch mode loaded on demand. An earlier run failed once in `activity-sync-client.spec.ts` ("does not reclaim a reset from a recreated renderer"), which this change does not touch; the next two runs passed.
- Windows 11: new Electron E2E `couch-mode.e2e.ts` passes against the production build; the back gesture, settings, keyboard focus ring and live sidebar specs passed on `3f43cc723`, before the three follow-up commits (27 passed, 1 skipped).
- Windows 11, Embedded MPV (native), local Xtream mock: Home, volume, jumps, fullscreen before and after seeking, and channel keys checked with a temporary local spec.
- `node --test tv-shell/tests/*.test.mjs`: 35 passed.
- TV remote suites against the PWA build, as in the APK workflow (`tv-remote.mjs`, `tv-longlist.mjs`, Linux): 150 checks passed, none failed.
- Local Codex and Greptile reviews: not run.
- Not tried on macOS or on a Linux desktop.

<!-- TO COMPLETE BEFORE PUBLISHING: hardware remote test. -->

🤖 Generated with [Claude Code](https://claude.com/claude-code)

## Comment on #1678 (post after the pull request exists)

I opened #PR, which adds Page Up / Page Down channel switching to Xtream and Stalker live TV, using the same rules as M3U playlists. It also proposes an opt-in couch mode for TV remotes (#1337). The channel keys are a separate first commit, so I can split them into their own pull request if you prefer.
