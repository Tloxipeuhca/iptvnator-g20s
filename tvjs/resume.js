// tv.js mode: remember the live category and channel being watched, and play them again
// when IPTVnator starts. Kept in the application's own storage on this PC.
(function () {
    'use strict';

    if (window.__g20sResume) return;

    const KEY = 'g20s:last-live';
    const steps = []; // read by the launcher; never contains names
    const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
    const nameOf = (item) => item.querySelector('.channel-name')?.textContent.trim() ?? '';

    // The category and channel being played, or null when they are not both on screen
    function current(root = document) {
        const category = root.querySelector('button.category-item[aria-current="true"]')?.getAttribute('data-category-id');
        const item = root.querySelector('#live-channels .channel-list-item.active');
        if (!category || !item || !nameOf(item) || !root.querySelector('app-embedded-mpv-player, app-web-player-view')) return null;
        const link = root.querySelector('.app-rail [aria-current="page"]');
        return { url: location.href, link: link?.getAttribute('href') ?? null, category, channel: nameOf(item) };
    }

    async function waitFor(check, timeout, stopped) {
        for (const end = Date.now() + timeout; Date.now() < end && !stopped(); await sleep(300)) {
            const value = check();
            if (value) return value;
        }
        return null;
    }

    // The list only holds the rows on screen: scroll through it until the channel shows up
    async function findChannel(list, name, stopped) {
        list.scrollTop = 0;
        for (let step = 0; step < 2000 && !stopped(); step++) {
            await sleep(120);
            const item = [...list.querySelectorAll('.channel-list-item')].find((e) => nameOf(e) === name);
            if (item) return item;
            if (list.scrollTop + list.clientHeight >= list.scrollHeight - 1) return null;
            list.scrollTop += Math.max(list.clientHeight * 0.8, 40);
        }
        return null;
    }

    async function restore(saved, root = document, stopped = () => false) {
        const fail = (step) => (steps.push(`stopped: ${stopped() ? 'user input' : step}`), false);

        // 1. the live page
        if (!root.querySelector('app-live-stream-layout')) {
            if (!(await waitFor(() => root.querySelector('.app-rail'), 30000, stopped))) return fail('interface not ready');
            await sleep(1000); // the application may still be restoring its last view
            if (!root.querySelector('app-live-stream-layout')) {
                const link = [...root.querySelectorAll('.app-rail a')].find((a) => a.getAttribute('href') === saved.link);
                if (link) link.click();
                else {
                    history.pushState(null, '', saved.url);
                    dispatchEvent(new PopStateEvent('popstate'));
                }
            }
            if (!(await waitFor(() => root.querySelector('app-live-stream-layout'), 30000, stopped))) return fail('live page not found');
        }
        steps.push('live page');

        // 2. the category
        const category = await waitFor(
            () => [...root.querySelectorAll('button.category-item')].find((b) => b.getAttribute('data-category-id') === saved.category),
            60000,
            stopped
        );
        if (!category) return fail('category not found');
        if (category.getAttribute('aria-current') !== 'true') category.click();
        category.scrollIntoView({ block: 'nearest' });
        steps.push('category');

        // 3. the channel
        const list = await waitFor(() => {
            const pane = root.querySelector('#live-channels');
            return pane?.querySelector('.channel-list-item') ? pane : null;
        }, 30000, stopped);
        if (!list) return fail('channel list not shown');
        await sleep(500); // the list of the new category replaces the previous one
        const item = await findChannel(root.querySelector('#live-channels') ?? list, saved.channel, stopped);
        if (!item) return fail('channel not found');
        item.querySelector('button.channel-content')?.click();
        steps.push('channel');

        // 4. playback: some settings start it on a double click only
        if (!(await waitFor(() => root.querySelector('app-embedded-mpv-player, app-web-player-view'), 4000, stopped))) {
            if (stopped()) return fail('no playback');
            item.dispatchEvent(new MouseEvent('dblclick', { bubbles: true }));
        }
        steps.push('done');
        return true;
    }

    window.__g20sResume = { current, restore, steps };

    function save() {
        const state = current();
        if (!state) return;
        try {
            const value = JSON.stringify(state);
            if (localStorage.getItem(KEY) !== value) localStorage.setItem(KEY, value);
        } catch {
            // storage unavailable: nothing is remembered
        }
    }

    function start() {
        if (!window.__g20sSettings?.resumeLastChannel) return;
        let saved = null;
        try {
            saved = JSON.parse(localStorage.getItem(KEY));
        } catch {
            // no usable saved state
        }
        setInterval(save, 3000);
        // Once per application window, and never against the user: any real input stops it
        if (sessionStorage.getItem('g20s:resumed')) return;
        sessionStorage.setItem('g20s:resumed', '1');
        if (!saved?.category || !saved.channel) return void steps.push('stopped: nothing saved yet');
        let touched = false;
        for (const type of ['keydown', 'pointerdown', 'wheel']) {
            window.addEventListener(type, (e) => (touched ||= e.isTrusted), { capture: true, passive: true });
        }
        restore(saved, document, () => touched);
    }

    if (document.body) start();
    else document.addEventListener('DOMContentLoaded', start);
})();
