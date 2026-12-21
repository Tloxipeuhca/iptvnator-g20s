# Installing the remote-control build on another PC

The remote-control build is IPTVnator built from the upstream pull request
([#2375](https://github.com/4gray/iptvnator/pull/2375)) with its **couch mode**:
the remote works inside the app, with no AutoHotkey script. Until the pull
request is merged, no official release contains it.

Installer: `iptvnator-<version>-telecommande-windows-x64-setup.exe` (built in
`dist\executables` of the IPTVnator clone). Only the `x64` file is needed.

## On the new PC

1. **Install.** Copy the installer to the PC and double-click it. Windows may
   show "Windows protected your PC" because the file is not signed: click
   *More info*, then *Run anyway*. It replaces an IPTVnator already installed
   (same name and version) and keeps its data.
2. **Add the playlist** (provider server, user name and password).
3. **Turn on couch mode:** *Settings → General → Couch mode*, then *Save*. It
   works at once. On the same page keep *Couch mode channel offset* at `-1`
   and *Resume the last channel* on.
4. **Turn Bluetooth on.** *Windows Settings → Bluetooth & devices*: switch
   *Bluetooth* on. If there is no such switch, the PC has no Bluetooth: use
   the remote's USB receiver if it has one, or plug in a USB Bluetooth adapter.
5. **Pair the remote.**
   - With a USB receiver: plug it into the new PC; nothing else to do.
   - Over Bluetooth: *Bluetooth & devices → Add device → Bluetooth*, then put
     the remote in pairing mode (see its manual) and pick it in the list.
   - Check: the remote shows under *Bluetooth & devices* as connected, and its
     arrows move the selection in IPTVnator.
6. **Refuse IPTVnator's update offers.** An official update replaces this
   build, and couch mode disappears until the pull request is released.

Nothing else is needed: no AutoHotkey, no script, no *Remote control* setting.

## Which build is running

Both show version 0.25.0. Only the remote-control build has, under
*Settings → General*, the *Couch mode* setting (*Mode salon* in French), with
*Couch mode channel offset* and *Resume the last channel* below it.

## Stopping the remote on the old PC

- USB receiver: unplug it from the old PC.
- Bluetooth: on the old PC, *Windows Settings → Bluetooth & devices*, the
  remote's `…` menu → *Remove device*. Otherwise it may reconnect to the old PC
  whenever that PC is on.
- The AutoHotkey script does nothing without the remote and can stay. To stop
  it for good, in this folder: `.\g20s.ps1 uninstall`, then `.\g20s.ps1 stop`.

## Keys in couch mode

| Key | In a list or menu | On the picture or in fullscreen |
| --- | --- | --- |
| Arrows | Move the selection | ▲▼ volume, ◀▶ jump 10 s / 1 min / 10 min (1, 2 or 3 quick presses) |
| OK | Select | Twice: fullscreen |
| OK held | Fullscreen | Toggle fullscreen |
| Back | Back | Leave fullscreen, then back to the list |
| Home | Next area: menu → categories → channels → picture → past programmes | Same |
| CH+ / CH- | Next / previous channel | Same |
| Digits | Channel number (OK confirms at once) | Same |
| Voice button | Search with Windows voice typing | Same |

## Building the installer

Use the script `C:\Workspace\tools\installer\build-installer.sh <N>` (Git
Bash; `N` is the build number, 4 after build 3). It sets the version
`0.26.0+telecommande.N`, builds, renames the file and puts the version back. It
**refuses to build if the embedded MPV files are missing**, so an installer
without the experimental embedded MPV player cannot be made by mistake.

Why: the embedded MPV runtime for Windows is not in the repository
(`vendor\embedded-mpv\win32-x64` does not exist). A normal backend build empties
`dist\apps\electron-backend\native` and writes `embedded-mpv-unavailable.txt`
in its place. The files come from the installed IPTVnator and are copied back by
hand, and the final packaging must not rebuild the backend afterwards.

Steps, in the IPTVnator clone (`C:\Workspace\iptvnator`, branch
`feat/desktop-remote-navigation`), in Git Bash with the pinned Node and pnpm first
(the pnpm of the nvm install fails):

```bash
export PATH="/c/Workspace/tools/node-v24.22.1-win-x64:/c/Workspace/tools/pnpm-shims:$PATH" NX_DAEMON=false NX_TUI=false
```

1. **Bring in the latest IPTVnator.**
   `git fetch upstream && git merge upstream/master`. Conflicts usually come
   from the live layouts (Xtream, Stalker, M3U player), `package.json` and
   `pnpm-lock.yaml`. For the lock file, take upstream's
   (`git checkout --theirs pnpm-lock.yaml`), then
   `pnpm install --lockfile-only --ignore-scripts` adds the extra dependency
   (`koffi`) back.
2. **Check that it still works.**
   `pnpm install --frozen-lockfile --ignore-scripts`, then
   `pnpm run typecheck:ci` and `pnpm run typecheck:spec`, then the unit tests
   of the projects you touched, one at a time:
   `pnpm nx run-many -t test -p <projects> --parallel=1`. In parallel, Windows
   gives false failures (`EPERM` on the Jest cache, 5 s timeouts): rerun the
   failing spec alone. The full `pr:check` runs in Docker.
3. **Commit and push.** The pre-commit secret scan flags a fake password in one
   of upstream's test files after a merge; skip it for that merge commit only,
   with `SKIP_SECRET_SCAN=1`. Never `--no-verify`.
4. **Rebuild the app** (only when the code changed since the last build):
   `build-installer.sh <N> --rebuild`. About 3 minutes. It empties the embedded
   MPV folder and stops.
5. **Copy the embedded MPV files back** from the installed IPTVnator, in
   PowerShell:

   ```powershell
   Copy-Item "$env:LOCALAPPDATA\Programs\iptvnator\resources\app.asar.unpacked\electron-backend\native\*" "C:\Workspace\iptvnator\dist\apps\electron-backend\native\" -Recurse -Force
   Remove-Item "C:\Workspace\iptvnator\dist\apps\electron-backend\native\embedded-mpv-unavailable.txt" -ErrorAction SilentlyContinue
   ```

   The installed IPTVnator must be one that has the player: the build before
   the current one (check that `native\libmpv-2.dll` exists there).
6. **Make the installer:** `build-installer.sh <N>`. About 10 minutes. The file
   is `dist\executables\iptvnator-<version>-telecommande.<N>-windows-x64-setup.exe`;
   the other files are not needed.

The script uses `--platform=windows --arch=x64 --npmRebuild=false
--publishPolicy=never --skip-nx-cache`, plus `--excludeTaskDependencies` for the
final step so that nothing rebuilds the backend. Without `--npmRebuild=false` it
fails with *Could not find any Visual Studio installation*: `better-sqlite3`
ships its binaries, nothing needs compiling.

Last build number used: **4**.
