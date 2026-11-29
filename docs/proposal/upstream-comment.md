# Draft: comment on 4gray/iptvnator#1337 (never posted)

Superseded by the [pull request](pull-request.md). Kept for the record.

I tried `tv.js`, the D-pad layer of the Android TV shell, on the **desktop app**, and it gets surprisingly far. I would like to help turn that into an opt-in couch mode, if you agree with the direction.

## What I tried

IPTVnator 0.25.0 on Windows 11, Embedded MPV, a G20S Pro Bluetooth remote that Windows sees as a keyboard. I added the 0.25.0 `tv.js` to the running desktop app from outside, with a few adaptations. It is a prototype, not something to merge: [Tloxipeuhca/iptvnator-g20s](https://github.com/Tloxipeuhca/iptvnator-g20s) (`tvjs/`).

Spatial navigation across the icon rail, categories, channel lists and posters works with the arrows and OK.

## What the desktop needed

| Topic | On desktop |
| --- | --- |
| `cursor: none` and hidden scrollbars | The mouse looks dead: turned off |
| Network and clipboard hooks | Only useful to the Android shell: left out |
| Arrows in fullscreen | `tv.js` keeps them, so seek and volume stop working: passed to the player |
| Embedded MPV | There is no `<video>` element, so the picture cannot be selected: the viewport was made focusable |
| Home button | Added: toggle between the picture and the item left in the list; twice for the icon rail |

Gaps I met that do not depend on `tv.js`:

- Channel numbers work in M3U only, and match `event.key`, so the unshifted number row of an AZERTY keyboard does nothing.
- PageUp / PageDown zapping is M3U only (#1678).
- Keys cannot be remapped (#2084).
- The ±10 s buttons are disabled on live streams, although relative seeks work on the streams I tried that allow it.

I also saw the page stop receiving key presses during Embedded MPV playback. I have only seen it with my injection in place, so I will report it separately if I can reproduce it without.

## Proposed steps, one small PR each

1. Opt-in couch mode on desktop (off by default, nothing changes for mouse and keyboard users): the D-pad layer without its Android-only parts.
2. Embedded MPV: selectable picture; arrows seek and change the volume there and in fullscreen; Back returns to the list.
3. PageUp / PageDown zapping for Xtream and Stalker (#1678).
4. Configurable key bindings (#2084).
5. Channel numbers for every source type, independent of the keyboard layout.

## Questions

1. Would you rather share `tv.js` between the Android shell and the desktop app, or have this written as Angular focus handling in the app?
2. Where should the couch mode switch live in Settings?
3. Is step 3 a good first PR while we settle the rest?
