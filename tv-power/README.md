# tv-power

Remote buttons that put the PC to **sleep**, switch the **screen off**, **lock** it or **shut it down**.
It is a small [AutoHotkey v2](https://www.autohotkey.com/) script, independent of IPTVnator:
it works whatever window is active, with or without the couch-mode build.

The folder is self-contained (it carries its own copy of `json.ahk`): copy **only this folder** to the PC.

## Install on the TV PC

1. Install AutoHotkey v2, in PowerShell: `winget install AutoHotkey.AutoHotkey`
2. Copy the `tv-power` folder to the PC, for example to `C:\Users\<name>\tv-power`.
   Not in `Program Files` (the script writes its log next to itself), and do not move it afterwards:
   the autostart points to it.
3. In a **normal** (not administrator) PowerShell, in that folder, try it first without risk:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun
   ```

   Hold the remote's Menu button for 1.5 s: a message says what would happen, nothing is done.
4. Install for real:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```

   It checks the files, adds a shortcut to the Windows Startup folder (`shell:startup`), starts the script
   and shows its state. The AutoHotkey icon (green H) appears next to the clock.

Update: copy the folder over the old one and run `install.ps1` again.
Remove: `.\install.ps1 -Uninstall`. State: `.\install.ps1 -Status`. Log: `tv_power.log`.

## Settings: tv_power.json

```json
{
  "holdMs": 1500,
  "confirmSeconds": 3,
  "actions": {
    "sleep": ["hold:AppsKey"],
    "screenOff": [],
    "lock": [],
    "shutdown": [],
    "restart": []
  }
}
```

- **Actions**: `sleep`, `screenOff`, `lock`, `shutdown`, `restart`. Each takes a list of keys.
- **Keys** are AutoHotkey key names: `AppsKey` (Menu), `Browser_Home`, `Browser_Back`, `Media_Next`,
  `Media_Prev`, `Media_Play_Pause`, `PgUp`, `PgDn`, `F1`... `hold:` before the name means the key must be
  held for `holdMs`. Without it, a single press triggers the action.
- **`confirmSeconds`**: before acting, a message counts down and **any key cancels**. `0` removes it.
- A key can be used by one action only. After editing, run `install.ps1` again: it checks the file
  and restarts the script. If the file has a mistake, it says so and leaves the running script alone.
- A held key is **swallowed** (the app does not see it). A short press is sent again on release,
  so a key keeps its normal job.

To find the name of a button, double-click `power_probe.ahk` (in this folder) and press it:
`power_probe_log.txt` shows the key name. A button that shows only as `HID page ...` (no key) is not
supported yet. The probe is not installed anywhere: close it from its tray icon when done.

## Waking the PC: a Windows setting, not this script

A sleeping PC runs no program. Waking it with the remote must be allowed in Windows:

1. *Device Manager* → *Human Interface Devices* (or *Keyboards*) → the remote → *Power Management* →
   tick **Allow this device to wake the computer**. Do the same for the Bluetooth adapter.
2. The BIOS must allow wake-up by USB or Bluetooth.
3. A USB receiver wakes more reliably than Bluetooth.

## Limits

- **Shut down** switches the PC off completely: the remote cannot turn it on again, only the PC's own
  button (or Wake-on-LAN). For couch use, prefer **sleep**.
- **Screen off** is undone by any mouse move, and the G20S air mouse moves easily.
- Run the script as a normal user, like IPTVnator, never as administrator.
