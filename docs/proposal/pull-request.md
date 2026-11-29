# Pull request on 4gray/iptvnator

Published 2026-11-29: <https://github.com/4gray/iptvnator/pull/2375> (head `74252f3b9`), announced in
<https://github.com/4gray/iptvnator/issues/1678#issuecomment-7261622684>.
The text below is the description as published.

## Title

feat(workspace): couch mode for TV remotes, and channel keys in Xtream and Stalker

## Description

## What changed

**Channel keys (#1678).** Page Up / Page Down switch to the previous / next channel in Xtream and Stalker live TV, as in M3U playlists. The rules for when the key belongs to the live view moved into one helper used by the three views. This is the first commit.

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
| Previous / next media keys | Jump 1 minute while something plays | Same |
| Page Up / Down | Previous / next channel | Same |

Opening a film or series page selects Play (or Resume), so a second OK starts it. Contract: `docs/architecture/couch-mode.md`.

Outside couch mode, the changes to existing behaviour are Page Up / Page Down in the Xtream and Stalker live views, and a cancelable `iptvnator:back-request` event raised before the platform Back gesture.

Closes #1678. Refs #1337.

## Why

IPTV players often run on a PC connected to a TV. Today the desktop app needs a mouse to browse categories and channels. The TV shell already solves directional navigation over the same Angular UI, so this reuses it instead of adding a second focus system.

## Not included

Key remapping (#2084), channel numbers for Xtream and Stalker, configurable jump lengths and resuming the last channel. Each can follow separately.

## Questions

1. Is sharing `tv.js` between the TV shell and the desktop app acceptable, or would you rather have the focus handling in Angular?
2. Would you prefer a split, with the channel keys (first commit) as their own pull request?

## Release note

- [x] Added a note under `.changes/`
- [ ] Not needed (test-only, docs, CI, or a refactor with no behavior change)

The two strings of the new setting were translated with AI help and have not been reviewed by native speakers.

## Checks

- [x] Tests added or updated for the changed behavior
- [x] `pnpm run lint` and the affected `pnpm nx test <project>` pass

On `74252f3b9`:

- `pnpm run pr:check` against `fb59a20c6`, Linux (Node 24.22.1): passed. `renderer.initialBytes` is 1,199,443 of 1,200,301, with the couch mode loaded on demand.
- Windows 11, production build: the Electron E2E specs `couch-mode`, `back-gestures`, `settings`, `keyboard-focus-ring` and `live-sidebar-collapse`: 28 passed, 4 skipped, and 1 failed (`every Tab stop shows one visible ring`, an Add playlist dialog stayed open). That test passed twice when run again on its own.
- TV shell (`tv.js` unchanged since these ran): `node --test tv-shell/tests/*.test.mjs`, 35 passed; `tv-remote.mjs` and `tv-longlist.mjs` against the PWA build on Linux, 150 checks passed.
- On an earlier commit, Windows 11 with Embedded MPV (native) and the local Xtream mock: Home, volume, jumps, fullscreen before and after seeking, and channel keys checked with a temporary local spec.
- Hand-tried on Windows 11 with a Bluetooth G20S Pro remote on an earlier commit of this branch: navigation worked. The Home key, the previous/next media keys, Menu after seeking and the Play selection have not been separately confirmed on the remote.
- Not run: local Codex and Greptile reviews. Not tried on macOS or on a Linux desktop.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
