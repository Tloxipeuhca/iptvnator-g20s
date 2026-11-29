// Added after tv.js in tv.js mode: what a desktop PC needs on top of the TV layer.
(function () {
    'use strict';

    if (window.__g20sDesktop) return;
    window.__g20sDesktop = true;

    // Keep only the selection ring: the other TV styles hide the mouse pointer and the
    // scrollbars and cut animations
    function trimTvStyles() {
        const sheet = document.querySelector('style[data-tvshell]')?.sheet;
        if (!sheet) return;
        for (let i = sheet.cssRules.length - 1; i >= 0; i--) {
            if (!(sheet.cssRules[i].selectorText ?? '').includes('tv-focus')) sheet.deleteRule(i);
        }
    }
    // Registered after tv.js, so it runs once tv.js has installed its styles
    if (document.body) trimTvStyles();
    else document.addEventListener('DOMContentLoaded', trimTvStyles);

    function isTextField(element) {
        return !!element?.closest?.('input, textarea, [contenteditable="true"]');
    }

    // The icon of the section on screen
    function selectIconMenu() {
        const link =
            document.querySelector('.app-rail [aria-current="page"], .app-rail .portal-rail-link.active') ??
            document.querySelector('.app-rail .portal-rail-link');
        link?.focus();
    }

    // The picture has nothing to focus of its own (embedded MPV): make its area selectable.
    // tv.js lets the arrows through while it is selected (see launcher.mjs).
    function selectPicture() {
        const picture = document.querySelector(
            'app-embedded-mpv-player .embedded-mpv-player__viewport, app-web-player-view video'
        );
        if (!picture) return false;
        picture.setAttribute('tabindex', '-1');
        picture.setAttribute('data-g20s-picture', '');
        picture.focus({ preventScroll: true });
        return document.activeElement === picture;
    }

    const isPicture = (element) => !!element?.hasAttribute?.('data-g20s-picture');

    // Left / right on the picture or in fullscreen: count quick presses, then jump
    const { arrowSeconds = [10, 60, 600], multiPressMs = 400, seekSeconds = 60 } = window.__g20sSettings ?? {};
    let pending = null;

    // The embedded player being shown: its session, as the application broadcasts it
    let session = null;
    const bridge = () => window.__g20sTestBridge ?? window.electron;
    window.electron?.onEmbeddedMpvSessionUpdate?.((update) => {
        if (update.status === 'playing' || update.status === 'paused') session = { id: update.id, at: Date.now() };
        else if (update.id === session?.id) session = null;
    });

    // One seek of the whole length, rather than a burst of 5 s steps
    function seek(seconds) {
        const current = window.__g20sTestSession ?? (Date.now() - (session?.at ?? 0) < 5000 ? session : null);
        if (current && bridge()?.seekEmbeddedMpvBy) {
            bridge().seekEmbeddedMpvBy(current.id, seconds);
            return;
        }
        // Another player: IPTVnator seeks 5 s per arrow; Ctrl goes past tv.js
        const key = seconds > 0 ? 'ArrowRight' : 'ArrowLeft';
        for (let step = 0; step < Math.abs(seconds) / 5; step++) {
            document.body.dispatchEvent(
                new KeyboardEvent('keydown', { key, code: key, ctrlKey: true, bubbles: true, cancelable: true })
            );
        }
    }

    function flushArrows() {
        if (!pending) return;
        const { key, count } = pending;
        clearTimeout(pending.timer);
        pending = null;
        seek((key === 'ArrowRight' ? 1 : -1) * arrowSeconds[count - 1]);
    }

    function countArrow(key) {
        if (pending && pending.key !== key) flushArrows();
        const count = (pending?.count ?? 0) + 1;
        clearTimeout(pending?.timer);
        pending = { key, count };
        if (count >= arrowSeconds.length) flushArrows();
        else pending.timer = setTimeout(flushArrows, multiPressMs);
    }

    // Menu sends the "f" shortcut. Where the application does not act on it (seen on films and
    // series), press the player's own fullscreen button. Each attempt is traced for the launcher:
    // element names only.
    const fullscreenLog = (window.__g20sFullscreenLog = []);

    function fullscreenButton() {
        const buttons = document.querySelectorAll(
            'app-embedded-mpv-player button, app-web-player-view button, app-player-controls button'
        );
        return [...buttons].find(
            (b) => !b.disabled && b.querySelector('mat-icon')?.textContent.trim().startsWith('fullscreen')
        );
    }

    let fullscreenChanges = 0;

    function ensureFullscreenToggles(target) {
        const before = fullscreenChanges;
        const players = [...new Set(
            [...document.querySelectorAll('app-embedded-mpv-player, app-web-player-view, app-player-controls, video')]
                .map((e) => e.tagName.toLowerCase())
        )].join('+') || 'none';
        const trace = (result) =>
            fullscreenLog.push(`f on ${target?.tagName?.toLowerCase()}, players ${players}: ${result}`);
        setTimeout(() => {
            if (fullscreenChanges !== before) return trace('done by the application');
            const button = fullscreenButton();
            if (!button) return trace('ignored, no fullscreen button found');
            button.click();
            setTimeout(
                () => trace(fullscreenChanges !== before ? 'done by the button' : 'button had no effect'),
                700
            );
        }, 600);
    }

    // Menu, asked directly by the script: no keyboard involved
    window.__g20sToggleFullscreen = () => {
        if (document.fullscreenElement) return void document.exitFullscreen();
        const button = fullscreenButton();
        fullscreenLog.push(button ? 'menu: fullscreen button pressed' : 'menu: no fullscreen button found');
        button?.click();
    };

    // The button the player shows after a failed or stalled load
    const retryButton = () => document.querySelector('app-embedded-mpv-player .embedded-mpv-player__stalled button');

    // The item selected before going to the picture. Lists recycle their rows, so the
    // element is checked against its text and looked up again if needed (kept in memory only).
    let lastItem = null;

    function rememberItem(element) {
        if (!element || element === document.body || isPicture(element)) return;
        lastItem = { element, tag: element.tagName, text: element.textContent };
    }

    function findLastItem() {
        if (!lastItem) return null;
        const { element, tag, text } = lastItem;
        if (element.isConnected && element.textContent === text) return element;
        return text.trim() ? [...document.getElementsByTagName(tag)].find((e) => e.textContent === text) : null;
    }

    // Remember the list item selected last, however the player was reached
    const LIST_ITEMS = '#live-channels, button.category-item, mat-card, [class*="episode"]';
    document.addEventListener(
        'focusin',
        (event) => {
            if (!document.fullscreenElement && event.target.closest?.(LIST_ITEMS)) rememberItem(event.target);
        },
        true
    );

    // The item left last; otherwise the playing channel, the selected category, any list
    function returnToList() {
        const fallback = [
            '#live-channels .channel-list-item.active button.channel-content',
            'button.category-item[aria-current="true"]',
            '#live-channels button.channel-content',
            'button.category-item',
            '#live-channels',
        ];
        const item =
            findLastItem() ?? fallback.reduce((found, selector) => found ?? document.querySelector(selector), null);
        if (!item) return selectIconMenu();
        item.focus();
        item.scrollIntoView({ block: 'nearest' });
    }

    // After fullscreen, the selection is often lost or left in the player, where the arrows only
    // seek: give it back to the list
    function focusIsLost() {
        const element = document.activeElement;
        return (
            !element ||
            element === document.body ||
            element.tagName === 'MAIN' ||
            isPicture(element) ||
            !!element.closest('app-embedded-mpv-player, app-web-player-view, app-player-controls')
        );
    }

    document.addEventListener('fullscreenchange', () => {
        fullscreenChanges++;
        if (!document.fullscreenElement) setTimeout(() => focusIsLost() && returnToList(), 250);
    });

    // OK on the picture or in fullscreen: twice toggles fullscreen. Once stays what the
    // application does, except that it must not press the fullscreen button.
    const { doublePressMs = 350 } = window.__g20sSettings ?? {};
    let lastOkAt = -Infinity;

    function okWhileWatching(event, target, handled) {
        if (retryButton()) {
            handled(); // OK after "loading failed": try again
            retryButton().click();
            return;
        }
        const now = performance.now();
        const double = now - lastOkAt < doublePressMs;
        lastOkAt = double ? -Infinity : now;
        const button = target?.closest?.('button');
        // Any other button keeps its own single press
        if (double || !button || button === fullscreenButton()) handled();
        if (double) fullscreenButton()?.click();
    }

    // One Home: list <-> picture. Two quick Home: icon menu.
    const { homeDoubleMs = 500 } = window.__g20sSettings ?? {};
    let lastHomeAt = -Infinity;
    let homeCount = 0;

    function goHome() {
        const now = performance.now();
        const double = now - lastHomeAt < homeDoubleMs;
        lastHomeAt = double ? -Infinity : now;
        const press = ++homeCount;
        const act = (fromPicture) => {
            if (double) return selectIconMenu();
            if (fromPicture) return returnToList();
            rememberItem(document.activeElement);
            if (!selectPicture()) selectIconMenu();
        };
        if (!document.fullscreenElement) return act(isPicture(document.activeElement));
        document.exitFullscreen().then(() => press === homeCount && act(true));
    }

    // Window capture runs before tv.js and the application
    window.addEventListener(
        'keydown',
        (event) => {
            if (!event.isTrusted) return;
            window.__g20sKeys = (window.__g20sKeys ?? 0) + 1; // for the launcher's trace
            if (event.altKey || event.shiftKey || event.metaKey) return;
            const target = event.target;
            const handled = () => {
                event.preventDefault();
                event.stopImmediatePropagation();
            };
            // Previous / Next of the remote, sent by the script as F14 / F13
            if (event.key === 'F13' || event.key === 'F14') {
                handled();
                if (!event.repeat) seek(event.key === 'F13' ? seekSeconds : -seekSeconds);
                return;
            }
            if (event.ctrlKey) {
                // Ctrl+Home (the remote's Home button)
                if (event.key !== 'Home' || isTextField(target)) return;
                handled();
                if (!event.repeat) goHome();
                return;
            }
            if ((event.key === 'f' || event.key === 'F') && !event.repeat && !isTextField(target)) {
                ensureFullscreenToggles(target); // the key itself goes on to the application
                return;
            }
            const watching =
                isPicture(target) ||
                (!!document.fullscreenElement && !target?.closest?.('.cdk-overlay-container') && !isTextField(target));
            if (!watching) return;
            if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
                handled();
                if (!event.repeat) countArrow(event.key); // a held key counts once
            } else if (event.key === 'Enter') {
                if (event.repeat) handled();
                else okWhileWatching(event, target, handled);
            } else if (event.key === 'F9' && !document.fullscreenElement) {
                handled(); // Back on the picture: to the channel list
                returnToList();
            }
        },
        true
    );
})();
