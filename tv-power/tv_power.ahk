#Requires AutoHotkey v2.0
#SingleInstance Force
#Include json.ahk

; TV power: remote buttons that put the PC to sleep, switch the screen off, lock or shut it down.
; Independent of IPTVnator: works whatever window is active, with or without the couch-mode build.
; Keys and gestures are read from tv_power.json (AutoHotkey key names, see README.md).
; Arguments: "dryrun" shows what would happen without doing it, "check" only validates the settings.

global CONFIG_PATH := A_ScriptDir "\tv_power.json"
global LOG_PATH := A_ScriptDir "\tv_power.log"
global KNOWN_ACTIONS := Map("sleep", "Sleep", "screenOff", "Screen off", "lock", "Lock", "shutdown", "Shut down", "restart", "Restart")
global dryRun := (A_Args.Length > 0 && A_Args[1] = "dryrun")
global checkOnly := (A_Args.Length > 0 && A_Args[1] = "check")
global holdMs := 1500
global confirmSeconds := 3
global busy := false

Log(text) {
    FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " text "`n", LOG_PATH, "UTF-8")
}

; Reads tv_power.json, returns a Map: key name -> [gesture, action]
LoadConfig() {
    global holdMs, confirmSeconds
    config := JsonParse(FileRead(CONFIG_PATH, "UTF-8"))
    if !(config is Map)
        throw Error("an object is expected")
    if config.Has("holdMs") {
        holdMs := config["holdMs"]
        if !IsNumber(holdMs) || holdMs < 200
            throw Error("holdMs must be a number of at least 200")
    }
    if config.Has("confirmSeconds") {
        confirmSeconds := config["confirmSeconds"]
        if !IsNumber(confirmSeconds) || confirmSeconds < 0
            throw Error("confirmSeconds must be 0 or more")
    }
    bindings := Map()
    bindings.CaseSense := false
    actions := config.Has("actions") ? config["actions"] : Map()
    if !(actions is Map)
        throw Error("actions must be an object")
    for action, triggers in actions {
        if !KNOWN_ACTIONS.Has(action)
            throw Error("unknown action '" action "'")
        if !(triggers is Array)
            throw Error("'" action "' expects a list of keys")
        for trigger in triggers {
            gesture := "press"
            key := trigger
            if (SubStr(trigger, 1, 5) = "hold:") {
                gesture := "hold"
                key := SubStr(trigger, 6)
            }
            if !GetKeyVK(key)
                throw Error("unknown key '" key "' in '" action "'")
            if bindings.Has(key)
                throw Error("key '" key "' is used twice")
            bindings[key] := [gesture, action]
        }
    }
    return bindings
}

try {
    bindings := LoadConfig()
} catch as err {
    Log("CONFIG ERROR: " err.Message)
    if !checkOnly
        MsgBox("tv_power.json: " err.Message, "TV power", "Iconx")
    ExitApp(1)
}

if checkOnly {
    Log("Config OK: " bindings.Count " keys")
    ExitApp(0)
}

summary := ""
for key, binding in bindings {
    try {
        Hotkey("$" key, OnTrigger.Bind(key, binding[1], binding[2]), "On")
    } catch as err {
        Log("CONFIG ERROR: cannot use key '" key "': " err.Message)
        MsgBox("Cannot use key '" key "': " err.Message, "TV power", "Iconx")
        ExitApp(1)
    }
    summary .= (summary = "" ? "" : ", ") (binding[1] = "hold" ? "hold:" : "") key " = " binding[2]
}
A_IconTip := "TV power" (dryRun ? " (dry run)" : "")
Log("=== Started (" (dryRun ? "dry run" : "live") ") hold " holdMs " ms, confirm " confirmSeconds " s. Keys: " (summary = "" ? "none" : summary))

; A held key is swallowed (a short press is sent again on release, so the app still gets it)
OnTrigger(key, gesture, action, *) {
    global busy
    if busy
        return
    busy := true
    try {
        if (gesture = "hold" && KeyWait(key, "T" (holdMs / 1000))) {
            Send("{" key "}")
            return
        }
        KeyWait(key)
        label := KNOWN_ACTIONS[action]
        Log(label " requested with " key " (" gesture ")")
        if !Confirm(label)
            return
        Execute(action, label)
    } finally {
        busy := false
    }
}

; Countdown with a tooltip, any key cancels. Returns true to go on.
Confirm(label) {
    if (confirmSeconds <= 0)
        return true
    state := {cancelled: false}
    hook := InputHook("V L0")
    hook.KeyOpt("{All}", "N")
    hook.OnKeyDown := (*) => state.cancelled := true
    hook.Start()
    end := A_TickCount + confirmSeconds * 1000
    while (A_TickCount < end && !state.cancelled) {
        ToolTip(label " in " Ceil((end - A_TickCount) / 1000) " s - press any key to cancel", 40, 40)
        Sleep(100)
    }
    hook.Stop()
    ToolTip()
    if state.cancelled
        Log(label " cancelled")
    return !state.cancelled
}

Execute(action, label) {
    if dryRun {
        Log("DRY RUN: " label " not done")
        ToolTip("Dry run: " label " would happen now", 40, 40)
        SetTimer(() => ToolTip(), -3000)
        return
    }
    Log(label " now")
    switch action {
        case "sleep":
            DllCall("PowrProf\SetSuspendState", "Int", 0, "Int", 0, "Int", 0)
        case "screenOff":
            PostMessage(0x0112, 0xF170, 2, , "Program Manager")
        case "lock":
            DllCall("LockWorkStation")
        case "shutdown":
            Run("shutdown /s /t 0", , "Hide")
        case "restart":
            Run("shutdown /r /t 0", , "Hide")
    }
}
