#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
; Validates a profiles file without enabling any hotkey. Used by g20s.ps1.
; Argument: file path. Exit code: 0 = valid, 1 = invalid.
#Include json.ahk
#Include input_profiles.ahk

try {
    profiles := LoadInputProfiles(A_Args[1])
    FileAppend(profiles["bindings"].Count " shortcuts`n", "*", "UTF-8")
    ExitApp(0)
} catch as e {
    FileAppend(e.Message "`n", "*", "UTF-8")
    ExitApp(1)
}
