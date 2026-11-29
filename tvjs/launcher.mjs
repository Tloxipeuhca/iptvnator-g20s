// tv.js mode: starts IPTVnator with IPTVnator's own TV remote layer (tv.js) added to it.
//
//   node launcher.mjs <AutoHotkey exe> <script.ahk>      (used by g20s.ps1 mode tvjs)
//   node launcher.mjs --self-test                         (checks the layer, then closes the app)
//
// The app is driven through --remote-debugging-pipe: a private channel to this process only,
// no network port. Closing the channel closes the app, so this process lives as long as it.
// No page text and no URLs are ever read or logged.
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { appendFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { createServer, connect } from 'node:net';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const logFile = join(here, '..', 'g20s_tvjs.log');
const appExe = join(process.env.LOCALAPPDATA, 'Programs', 'iptvnator', 'IPTVnator.exe');

// tv.js is downloaded from the IPTVnator repository, pinned to one version and checked
const TVJS_VERSION = '0.25.0';
const TVJS_SHA256 = '5af59f31f1c252796ae378a01aef07d8331bc549b1e7248953224957e5a46edb';
const TVJS_URL = `https://raw.githubusercontent.com/4gray/iptvnator/v${TVJS_VERSION}/tv-shell/android/app/src/main/assets/tvshell/tv.js`;

const selfTest = process.argv[2] === '--self-test';
const [ahkExe, ahkScript] = selfTest ? [] : process.argv.slice(2);
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function log(message) {
    const line = `${new Date().toTimeString().slice(0, 8)} ${message}`;
    appendFileSync(logFile, line + '\n', 'utf8');
    console.log(line);
}

async function loadTvJs() {
    const cached = join(here, 'cache', `tv-${TVJS_VERSION}.js`);
    const matches = (data) => createHash('sha256').update(data).digest('hex') === TVJS_SHA256;
    if (!existsSync(cached) || !matches(readFileSync(cached))) {
        log(`Downloading tv.js ${TVJS_VERSION}`);
        const response = await fetch(TVJS_URL);
        if (!response.ok) throw new Error(`tv.js download failed: HTTP ${response.status}`);
        const data = Buffer.from(await response.arrayBuffer());
        if (!matches(data)) throw new Error('tv.js does not have the expected content: not used');
        mkdirSync(dirname(cached), { recursive: true });
        writeFileSync(cached, data);
    }
    return readFileSync(cached, 'utf8');
}

// Desktop adaptation of tv.js. Each change must apply exactly once.
function adaptForDesktop(source) {
    const changes = [
        // Android-only features: no wrapping of network requests or of the clipboard
        [/^[ \t]*installNetworkTracking\(\);\r?\n[ \t]*installClipboardHook\(\);\r?\n/m, ''],
        // On the picture and in fullscreen the arrows belong to the player, except in menus
        [
            /(function passThroughArrow\(el, dir\) \{\r?\n)/,
            "$1        if (el?.hasAttribute?.('data-g20s-picture')) return true;\n" +
                "        if (document.fullscreenElement && !el?.closest?.('.cdk-overlay-container')) return true;\n",
        ],
    ];
    for (const [pattern, replacement] of changes) {
        if (!pattern.test(source)) throw new Error(`tv.js no longer matches ${pattern}`);
        source = source.replace(pattern, replacement);
    }
    return source;
}

// What desktop.js needs from the profiles file
function desktopSettings() {
    const profiles = JSON.parse(readFileSync(join(here, '..', 'input-profiles.json'), 'utf8').replace(/^\uFEFF/, ''));
    const homeDoubleMs = profiles.timings?.homeDoubleMs ?? 500;
    // The self-test must not start playing anything
    const resumeLastChannel = !selfTest && profiles.resumeLastChannel === true;
    const doublePressMs = profiles.timings?.doublePressMs ?? 350;
    return {
        arrowSeconds: [10, 60, 600],
        multiPressMs: 400,
        ...renameArrowSeek(profiles.arrowSeek),
        homeDoubleMs,
        doublePressMs,
        seekSeconds: profiles.seekSeconds ?? 60,
        resumeLastChannel,
    };
}

function renameArrowSeek({ seconds, multiPressMs } = {}) {
    return { ...(seconds && { arrowSeconds: seconds }), ...(multiPressMs && { multiPressMs }) };
}

let app;
let nextId = 0;
const pending = new Map();

function startApp() {
    app = spawn(appExe, ['--remote-debugging-pipe'], { stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe'] });
    const fromApp = app.stdio[4];
    app.stdio[3].on('error', () => {});
    fromApp.on('error', () => {});
    // Messages are JSON separated by a NUL byte
    let buffer = Buffer.alloc(0);
    fromApp.on('data', (chunk) => {
        buffer = Buffer.concat([buffer, chunk]);
        for (let end; (end = buffer.indexOf(0)) >= 0; buffer = buffer.subarray(end + 1)) {
            const message = JSON.parse(buffer.subarray(0, end).toString('utf8'));
            pending.get(message.id)?.(message);
        }
    });
}

function call(method, params = {}, sessionId) {
    const id = ++nextId;
    return new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error(`${method}: no answer`)), 20000);
        pending.set(id, (message) => {
            clearTimeout(timer);
            pending.delete(id);
            message.error ? reject(new Error(`${method}: ${message.error.message}`)) : resolve(message.result);
        });
        app.stdio[3].write(JSON.stringify({ id, method, params, sessionId }) + '\0');
    });
}

async function waitFor(what, check) {
    for (let attempt = 0; attempt < 60; attempt++) {
        const value = await check().catch(() => null);
        if (value) return value;
        await sleep(500);
    }
    throw new Error(`Timed out waiting for ${what}`);
}

// The window starts loading before it can be prepared, so the page is reloaded once, as early
// as possible: before the interface starts, so that the catalogue is loaded only once.
async function inject(source) {
    await call('Browser.getVersion');
    let page;
    for (let attempt = 0; attempt < 600 && !page; attempt++) {
        const { targetInfos } = await call('Target.getTargets');
        page = targetInfos.find((t) => t.type === 'page' && t.url.startsWith('file:'));
        if (!page) await sleep(50);
    }
    if (!page) throw new Error('Timed out waiting for the IPTVnator window');
    const { sessionId } = await call('Target.attachToTarget', { targetId: page.targetId, flatten: true });
    const evaluate = async (expression, userGesture = false) => {
        const reply = await call('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true, userGesture }, sessionId);
        if (reply.exceptionDetails) throw new Error(reply.exceptionDetails.exception?.description ?? 'script error');
        return reply.result.value;
    };
    const rendered = "(document.querySelector('app-root')?.childElementCount ?? 0) > 0";
    await call('Page.enable', {}, sessionId);
    // Runs before the application on every load; the reload applies it now
    await call('Page.addScriptToEvaluateOnNewDocument', { source: `if (window.top === window) {
${source}
}` }, sessionId);
    const started = await evaluate(rendered).catch(() => false);
    await call('Page.reload', {}, sessionId);
    log(`page reloaded ${started ? 'after' : 'before'} the interface started`);
    await sleep(500);
    await waitFor('the TV layer', () => evaluate(`!!window.__tvShell && !!window.__g20sDesktop && ${rendered}`));
    return { sessionId, evaluate };
}

async function runSelfTest({ sessionId, evaluate }) {
    const codes = { ArrowDown: 40, ArrowRight: 39, Home: 36, Escape: 27 };
    const press = async (key, modifiers = 0) => {
        const event = { key, code: key, windowsVirtualKeyCode: codes[key], modifiers };
        await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...event }, sessionId);
        await call('Input.dispatchKeyEvent', { type: 'keyUp', ...event }, sessionId);
        await sleep(600);
    };
    const where = () =>
        evaluate(`(() => { const e = document.activeElement; const r = e.getBoundingClientRect();
            return e.tagName + (e.closest('.app-rail') ? ' [icon menu]' : '') + ' @' + Math.round(r.x) + ',' + Math.round(r.y); })()`);
    const check = (name, ok, detail = '') => {
        log(`${ok ? 'ok    ' : 'FAILED'} ${name} ${detail}`);
        if (!ok) process.exitCode = 1;
    };

    // The checks must not depend on whether another window covers IPTVnator
    await call('Page.bringToFront', {}, sessionId);
    await call('Emulation.setFocusEmulationEnabled', { enabled: true }, sessionId);
    await sleep(2500);
    const cursor = await evaluate("getComputedStyle(document.querySelector('.app-rail') ?? document.body).cursor");
    check('mouse pointer visible', cursor !== 'none', cursor);
    check('network requests not wrapped', await evaluate("!String(XMLHttpRequest.prototype.open).includes('__tvGetUrl')"));
    const start = await where();
    await press('ArrowDown');
    await press('ArrowRight');
    const moved = await where();
    check('arrows move the selection', moved !== start, `${start} -> ${moved}`);
    await runPictureTest({ press, where, check, evaluate, sessionId });

    // Does a key reach the application's own shortcuts (listening after tv.js)?
    await evaluate("window.__reached = 0; document.addEventListener('keydown', () => window.__reached++); 0");
    const reached = async (key, modifiers) => {
        await evaluate('window.__reached = 0');
        await press(key, modifiers);
        return (await evaluate('window.__reached')) > 0;
    };
    check('windowed: plain arrows stay with tv.js', !(await reached('ArrowDown')));
    check('windowed: Ctrl+arrow reaches the application', await reached('ArrowRight', 2));
    await evaluate("document.querySelector('app-root').requestFullscreen().then(() => true)", true);
    await sleep(800);
    check('fullscreen: arrows reach the application', await reached('ArrowDown'));
    await evaluate('document.exitFullscreen().then(() => true)');
}

// Picture selection and multiple presses, on a stand-in player when nothing is playing
async function runPictureTest({ press, where, check, evaluate, sessionId }) {
    const standIn = await evaluate(`(() => {
        if (document.querySelector('app-embedded-mpv-player .embedded-mpv-player__viewport')) return false;
        const host = document.createElement('app-embedded-mpv-player');
        host.id = 'g20s-stand-in';
        host.innerHTML = '<div class="embedded-mpv-player__viewport" style="width:200px;height:100px"></div>';
        document.body.appendChild(host);
        return true;
    })()`);
    const onPicture = () => evaluate("!!document.activeElement?.hasAttribute('data-g20s-picture')");
    // Quick presses, closer together than the multiple-press delay
    const taps = async (key, count) => {
        await evaluate('window.__seeks = []');
        for (let i = 0; i < count; i++) {
            const event = { key, code: key, windowsVirtualKeyCode: { ArrowLeft: 37, ArrowRight: 39 }[key] };
            await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...event }, sessionId);
            await call('Input.dispatchKeyEvent', { type: 'keyUp', ...event }, sessionId);
            await sleep(100);
        }
        await sleep(900);
        return evaluate("window.__seeks.join(' ')");
    };
    await evaluate(`window.__seeks = []; document.addEventListener('keydown', (e) => {
        if (!e.isTrusted && e.ctrlKey) window.__seeks.push(e.key); }); 0`);
    // With an embedded player, one seek of the whole length is asked for
    await evaluate(`window.__g20sTestSession = { id: 'test' };
        window.__g20sTestBridge = { seekEmbeddedMpvBy: (id, s) => (window.__bridgeSeeks ??= []).push(s) }; 0`);
    await evaluate("document.querySelector('app-embedded-mpv-player .embedded-mpv-player__viewport').setAttribute('data-g20s-picture', ''); 0");
    await evaluate("(() => { const p = document.querySelector('[data-g20s-picture]'); p.tabIndex = -1; p.focus(); })()");
    await taps('ArrowRight', 3);
    const f14 = { key: 'F14', code: 'F14', windowsVirtualKeyCode: 125 };
    await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...f14 }, sessionId);
    await call('Input.dispatchKeyEvent', { type: 'keyUp', ...f14 }, sessionId);
    await sleep(300);
    const asked = await evaluate("(window.__bridgeSeeks ?? []).join(' ')");
    check('player seek: 3 presses = one jump of 600 s, Previous = -60 s', asked === '600 -60', asked);
    await evaluate("delete window.__g20sTestSession; delete window.__g20sTestBridge; document.activeElement.blur(); 0");

    if (standIn) {
        await evaluate(`(() => {
            const button = document.createElement('button');
            button.innerHTML = '<mat-icon>fullscreen</mat-icon>';
            button.onclick = () => (window.__fullscreenClicked = (window.__fullscreenClicked ?? 0) + 1);
            document.getElementById('g20s-stand-in').appendChild(button);
        })()`);
        const event = { key: 'f', code: 'KeyF', windowsVirtualKeyCode: 70 };
        await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...event }, sessionId);
        await call('Input.dispatchKeyEvent', { type: 'keyUp', ...event }, sessionId);
        await sleep(1600);
        check('Menu falls back to the fullscreen button', await evaluate('window.__fullscreenClicked === 1'));
    }
    await press('Home', 2);
    check(`Ctrl+Home selects the picture${standIn ? ' (stand-in player)' : ''}`, await onPicture());
    for (const [key, count, expected] of [['ArrowRight', 1, 2], ['ArrowRight', 2, 12], ['ArrowRight', 3, 120], ['ArrowLeft', 1, 2]]) {
        const sent = (await taps(key, count)).split(' ').filter((k) => k === key).length;
        check(`picture: ${count} quick ${key} = ${expected * 5} s`, sent === expected, `(${sent * 5} s)`);
    }
    if (standIn) {
        await evaluate(`(() => {
            const failed = document.createElement('div');
            failed.className = 'embedded-mpv-player__stalled';
            failed.innerHTML = '<button type="button">retry</button>';
            failed.firstChild.onclick = () => (window.__retried = true);
            document.querySelector('#g20s-stand-in .embedded-mpv-player__viewport').appendChild(failed);
        })()`);
        const event = { key: 'Enter', code: 'Enter', windowsVirtualKeyCode: 13 };
        await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...event }, sessionId);
        await call('Input.dispatchKeyEvent', { type: 'keyUp', ...event }, sessionId);
        await sleep(300);
        check('OK on a failed picture presses Retry', await evaluate('window.__retried === true'));
    }
    // Home toggles between the picture and the item left in the list; twice = icon menu
    await evaluate(`(() => {
        document.getElementById('g20s-item')?.remove();
        const item = document.createElement('button');
        item.id = 'g20s-item';
        item.className = 'category-item';
        item.textContent = 'stand-in item';
        item.style.cssText = 'position:fixed;left:300px;top:300px;width:100px;height:40px';
        document.body.appendChild(item);
        item.focus();
    })()`);
    const onItem = () => evaluate("document.activeElement?.id === 'g20s-item'");
    await press('Home', 2);
    check('Ctrl+Home from a list goes to the picture', await onPicture());
    await press('Home', 2);
    check('Ctrl+Home on the picture goes back to the same item', await onItem());
    const homeKey = { key: 'Home', code: 'Home', windowsVirtualKeyCode: 36, modifiers: 2 };
    for (let i = 0; i < 2; i++) {
        await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...homeKey }, sessionId);
        await call('Input.dispatchKeyEvent', { type: 'keyUp', ...homeKey }, sessionId);
        await sleep(150);
    }
    await sleep(150);
    const early = await where();
    await sleep(1200);
    const home = await where();
    const page = await evaluate(
        "[...new Set([...document.querySelectorAll('app-portal-detail-shell, app-live-stream-layout, app-embedded-mpv-player, app-web-player-view')].map((e) => e.tagName.toLowerCase()))].join('+')"
    );
    check('two quick Ctrl+Home select the icon menu', home.includes('[icon menu]'), `${early} then ${home}, page ${page}`);
    await evaluate("document.getElementById('g20s-item')?.remove(); 0");
    if (standIn) await runOkTest({ press, check, evaluate, sessionId });
    await runResumeTest({ check, evaluate });
    // The channel used by the script
    await evaluate('window.__g20sKeys = 0');
    for (const line of ['key ArrowDown 0 0', 'key ArrowUp 0 0']) {
        await new Promise((resolve) => connect(PIPE, function () { this.end(line + '\n', resolve); }));
    }
    await sleep(800);
    check('commands from the script reach the page', (await evaluate('window.__g20sKeys')) === 2);
    check('on the icon of the current section', await evaluate(
        "!document.querySelector('.app-rail [aria-current=\\\"page\\\"]') || document.activeElement.getAttribute('aria-current') === 'page'"));
    check('icon menu: arrows stay with tv.js', (await taps('ArrowRight', 1)) === '');
    // Voice search relies on Ctrl+F opening the search with the cursor in its field
    const search = { key: 'f', code: 'KeyF', windowsVirtualKeyCode: 70, modifiers: 2 };
    await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...search }, sessionId);
    await call('Input.dispatchKeyEvent', { type: 'keyUp', ...search }, sessionId);
    await sleep(2500);
    const field = await evaluate("(() => { const e = document.activeElement; return e.tagName + (e.readOnly ? ' read-only' : ''); })()");
    const state = await evaluate(
        "`inputs ${document.querySelectorAll('input').length}, overlays ${document.querySelectorAll('.cdk-overlay-pane').length}, on search page ${location.href.includes('search')}`"
    );
    check('Ctrl+F opens the search, ready to type', field === 'INPUT', `${field}; ${state}`);
    await press('Escape');
    await evaluate("document.getElementById('g20s-stand-in')?.remove(); 0");
}

// Copies the page's traces to the log: resume step names and fullscreen attempts
async function report({ evaluate }) {
    const reported = { resume: 0, fullscreen: 0 };
    let state = '';
    let keys = 0;
    for (;;) {
        // Does the page have the keyboard, and are keys arriving? Logged when it changes.
        const now = await evaluate(
            `({ focus: document.hasFocus(), full: !!document.fullscreenElement, on: document.activeElement?.tagName.toLowerCase(), keys: window.__g20sKeys ?? 0 })`
        ).catch(() => null);
        if (now) {
            const next = `focus ${now.focus}, fullscreen ${now.full}`;
            if (next !== state) log(`page: ${(state = next)}, on ${now.on}, keys received ${now.keys - keys} since last change`);
            if (next !== state || now.keys !== keys) keys = now.keys;
        }
        // A slow or busy page must not stop the traces for good
        const traces = await evaluate(
            '({ resume: window.__g20sResume?.steps ?? [], fullscreen: window.__g20sFullscreenLog ?? [] })'
        ).catch(() => ({}));
        for (const [name, lines] of Object.entries(traces)) {
            if (lines.length < reported[name]) reported[name] = 0; // the page was reloaded
            for (; reported[name] < lines.length; reported[name]++) log(`${name}: ${lines[reported[name]]}`);
        }
        await sleep(2000);
    }
}

// OK on the picture, and the selection after fullscreen
async function runOkTest({ press, check, evaluate, sessionId }) {
    const enter = async (times) => {
        const event = { key: 'Enter', code: 'Enter', windowsVirtualKeyCode: 13 };
        for (let i = 0; i < times; i++) {
            await call('Input.dispatchKeyEvent', { type: 'rawKeyDown', ...event }, sessionId);
            await call('Input.dispatchKeyEvent', { type: 'keyUp', ...event }, sessionId);
            await sleep(100);
        }
        await sleep(600);
        return evaluate('window.__fullscreenClicked ?? 0');
    };
    await evaluate("document.querySelector('.embedded-mpv-player__stalled')?.remove(); 0");
    await evaluate(`(() => {
        const item = document.createElement('button');
        item.id = 'g20s-item';
        item.className = 'category-item';
        item.textContent = 'stand-in item';
        item.style.cssText = 'position:fixed;left:300px;top:300px;width:100px;height:40px';
        document.body.appendChild(item);
        item.focus();
        window.__fullscreenClicked = 0;
    })()`);
    await press('Home', 2); // to the picture
    check('picture: one OK leaves fullscreen alone', (await enter(1)) === 0);
    check('picture: two quick OK press the fullscreen button', (await enter(2)) === 1);
    await evaluate("document.querySelector('app-root').requestFullscreen().then(() => true)", true);
    await sleep(800);
    await evaluate('document.activeElement.blur(); 0');
    await evaluate('document.exitFullscreen().then(() => true)');
    await sleep(900);
    check('after fullscreen the selection is back in the list', await evaluate("document.activeElement?.id === 'g20s-item'"));
    await evaluate("document.getElementById('g20s-item')?.remove(); 0");
}

// The return to the last channel, on a stand-in live page holding a long channel list
async function runResumeTest({ check, evaluate }) {
    await evaluate(`window.__resumeTest = null; (async () => {
        const root = document.createElement('div');
        root.id = 'g20s-resume-test';
        root.innerHTML = '<app-live-stream-layout></app-live-stream-layout>' +
            '<button class="category-item" data-category-id="7">c</button>' +
            '<div id="live-channels" style="height:100px;overflow:auto"><div id="rows" style="position:relative;height:4000px"></div></div>';
        document.body.appendChild(root);
        const list = root.querySelector('#live-channels');
        const rows = root.querySelector('#rows');
        let played = '';
        // Like a virtual list: only the rows in view exist
        const render = () => {
            const first = Math.floor(list.scrollTop / 40);
            rows.innerHTML = '';
            for (let i = first; i < Math.min(first + 4, 100); i++) {
                const row = document.createElement('div');
                row.className = 'channel-list-item';
                row.style.cssText = 'position:absolute;height:40px;top:' + i * 40 + 'px';
                row.innerHTML = '<button class="channel-content"><span class="channel-name">Test ' + i + '</span></button>';
                row.querySelector('button').onclick = () => {
                    played = 'Test ' + i;
                    root.appendChild(document.createElement('app-embedded-mpv-player'));
                };
                rows.appendChild(row);
            }
        };
        list.addEventListener('scroll', render);
        render();
        const done = await window.__g20sResume.restore({ category: '7', channel: 'Test 62' }, root);
        root.remove();
        window.__resumeTest = done + ' ' + played;
    })(); 0`);
    const result = await waitFor('the resume test', () => evaluate('window.__resumeTest')).catch(() => 'timed out');
    check('resume: finds and plays the saved channel far down the list', result === 'true Test 62', result);
}

// The AutoHotkey script sends the remote's commands through this local pipe. Only these
// commands are accepted: "fullscreen", or "key <name> <ctrl 0|1> <repeat 0|1>".
const PIPE = '\\\\.\\pipe\\iptvnator-g20s';
const KEY_CODES = { ArrowLeft: 37, ArrowUp: 38, ArrowRight: 39, ArrowDown: 40, Enter: 13, Home: 36, F9: 120, F13: 124, F14: 125, k: 75 };

async function runCommand(command, { sessionId, evaluate }) {
    const [kind, key, ctrl, repeat] = command.split(' ');
    if (kind === 'fullscreen') {
        await evaluate('window.__g20sToggleFullscreen?.()', true);
    } else if (kind === 'key' && Object.hasOwn(KEY_CODES, key)) {
        const event = {
            key,
            code: key === 'k' ? 'KeyK' : key,
            windowsVirtualKeyCode: KEY_CODES[key],
            modifiers: ctrl === '1' ? 2 : 0,
            autoRepeat: repeat === '1',
        };
        const text = key === 'Enter' ? '\r' : key === 'k' ? 'k' : undefined;
        await call('Input.dispatchKeyEvent', { type: text ? 'keyDown' : 'rawKeyDown', text, ...event }, sessionId);
        await call('Input.dispatchKeyEvent', { type: 'keyUp', ...event }, sessionId);
    }
}

function serveCommands(page) {
    let queue = Promise.resolve(); // one command after the other
    const server = createServer((client) => {
        let received = '';
        client.setEncoding('utf8');
        client.on('data', (data) => (received += data));
        client.on('error', () => {});
        client.on('end', () => {
            for (const line of received.split('\n').filter(Boolean)) {
                queue = queue.then(() => runCommand(line.trim(), page)).catch((error) => log(`command: ${error.message}`));
            }
        });
    });
    return new Promise((resolve, reject) => {
        server.once('error', reject);
        server.listen(PIPE, resolve);
    });
}

function startScript(mode) {
    if (!ahkExe) return;
    spawn(ahkExe, mode ? [ahkScript, mode] : [ahkScript], { detached: true, stdio: 'ignore' }).unref();
}

let finished = false;
function finish(code) {
    if (finished) return;
    finished = true;
    startScript(); // back to the cursor mode
    process.exit(code);
}

try {
    if (!selfTest && !(ahkExe && ahkScript)) throw new Error('Usage: node launcher.mjs <AutoHotkey exe> <script.ahk>');
    const desktop = ['desktop.js', 'resume.js'].map((name) => readFileSync(join(here, name), 'utf8')).join('\n;');
    const settings = `window.__g20sSettings = ${JSON.stringify(desktopSettings())};`;
    const source = `${adaptForDesktop(await loadTvJs())}\n;${settings}\n${desktop}`;
    startApp();
    app.on('exit', () => {
        log('IPTVnator closed: back to cursor mode');
        finish(process.exitCode ?? 0);
    });
    const page = await inject(source);
    await serveCommands(page);
    log('ready: tv.js loaded');
    if (selfTest) {
        await runSelfTest(page);
        await call('Browser.close').catch(() => {});
    } else {
        startScript('tvjs');
        report(page).catch(() => {}); // ends when the application closes
    }
} catch (error) {
    log(`ERROR ${error.message}`);
    process.exitCode = 1;
    app?.stdio[3].destroy(); // closes the application
    app?.stdio[4].destroy();
    setTimeout(() => finish(1), 3000);
}
